//! The MusicKit key. It lives in the Secret Service, which is KWallet on Plasma.

use crate::{token, webhost};
use cxx_qt::{CxxQtType, Threading};
use cxx_qt_lib::{QString, QUrl};
use serde::{Deserialize, Serialize};
use std::path::PathBuf;
use std::pin::Pin;
use std::sync::LazyLock;

#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("cxx-qt-lib/qurl.h");
        type QUrl = cxx_qt_lib::QUrl;
    }

    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qml_singleton]
        #[qproperty(QString, token)]
        #[qproperty(QString, team_id)]
        #[qproperty(QString, key_id)]
        #[qproperty(QString, error)]
        #[qproperty(bool, busy)]
        type Credentials = super::CredentialsRust;

        #[qinvokable]
        fn load(self: Pin<&mut Credentials>);
        #[qinvokable]
        fn import_key(
            self: Pin<&mut Credentials>,
            file: &QUrl,
            team_id: &QString,
            key_id: &QString,
        );
        #[qinvokable]
        fn clear(self: Pin<&mut Credentials>);
        #[qinvokable]
        fn key_id_from_file(self: &Credentials, file: &QUrl) -> QString;
    }

    impl cxx_qt::Threading for Credentials {}
}

#[derive(Default)]
pub struct CredentialsRust {
    token: QString,
    team_id: QString,
    key_id: QString,
    error: QString,
    busy: bool,
}

#[derive(Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct StoredKey {
    team_id: String,
    key_id: String,
    private_key: String,
}

impl StoredKey {
    fn token(&self) -> Result<String, String> {
        token::create(&self.private_key, &self.team_id, &self.key_id)
    }
}

/// What to show after a background job: the key with its token, or nothing stored.
type Outcome = Result<Option<(StoredKey, String)>, String>;

impl qobject::Credentials {
    pub fn load(self: Pin<&mut Self>) {
        if std::env::var_os(webhost::FAKE_MUSICKIT).is_some() {
            let key = StoredKey {
                team_id: "FAKETEAM00".into(),
                key_id: "FAKEKEY000".into(),
                ..Default::default()
            };
            self.finish(Ok(Some((key, "fake".into()))));
            return;
        }
        self.run(|| {
            let Some(key) = block_on(store::read())? else {
                return Ok(None);
            };
            let token = key.token()?;
            Ok(Some((key, token)))
        });
    }

    pub fn import_key(self: Pin<&mut Self>, file: &QUrl, team_id: &QString, key_id: &QString) {
        let path = local_path(file);
        let (team_id, key_id) = (team_id.to_string(), key_id.to_string());
        self.run(move || {
            if !is_apple_id(&team_id) || !is_apple_id(&key_id) {
                return Err("The Team ID and Key ID are both 10 letters and digits.".into());
            }
            let private_key = path
                .ok_or_else(|| "Choose a file on this computer.".to_owned())
                .and_then(|path| {
                    std::fs::read_to_string(path)
                        .map_err(|e| format!("Could not read the key file: {e}"))
                })?;
            let key = StoredKey {
                team_id,
                key_id,
                private_key,
            };
            let token = key.token()?;
            block_on(store::write(&key))?;
            Ok(Some((key, token)))
        });
    }

    pub fn clear(self: Pin<&mut Self>) {
        self.run(|| block_on(store::delete()).map(|()| None));
    }

    pub fn key_id_from_file(&self, file: &QUrl) -> QString {
        let id = local_path(file)
            .and_then(|path| key_id_from_name(path.file_name()?.to_str()?).map(QString::from));
        id.unwrap_or_default()
    }

    /// Unlocking the wallet can prompt, so never do it on the GUI thread.
    fn run(mut self: Pin<&mut Self>, job: impl FnOnce() -> Outcome + Send + 'static) {
        if self.rust().busy {
            return;
        }
        self.as_mut().set_busy(true);
        let qt = self.qt_thread();
        std::thread::spawn(move || {
            let outcome = job();
            // Only fails when the app is already quitting.
            let _ = qt.queue(move |credentials| credentials.finish(outcome));
        });
    }

    fn finish(mut self: Pin<&mut Self>, outcome: Outcome) {
        self.as_mut().set_busy(false);
        match outcome {
            Ok(stored) => {
                let (key, token) = stored.unwrap_or_default();
                self.as_mut().set_error(QString::default());
                self.as_mut().set_team_id(QString::from(&key.team_id));
                self.as_mut().set_key_id(QString::from(&key.key_id));
                self.set_token(QString::from(&token));
            }
            Err(error) => self.set_error(QString::from(&error)),
        }
    }
}

fn local_path(url: &QUrl) -> Option<PathBuf> {
    url.to_local_file()
        .map(|path| PathBuf::from(path.to_string()))
}

fn is_apple_id(id: &str) -> bool {
    id.len() == 10
        && id
            .bytes()
            .all(|b| b.is_ascii_uppercase() || b.is_ascii_digit())
}

/// Apple names the download `AuthKey_<KEYID>.p8`.
fn key_id_from_name(name: &str) -> Option<&str> {
    name.strip_prefix("AuthKey_")?
        .get(..10)
        .filter(|id| is_apple_id(id))
}

fn block_on<T>(job: impl Future<Output = oo7::Result<T>>) -> Result<T, String> {
    // One for all jobs, with a thread of its own: in a Flatpak, oo7 keeps using the D-Bus
    // connection of the first job, which stops answering when that job's runtime is gone.
    static RUNTIME: LazyLock<std::io::Result<tokio::runtime::Runtime>> = LazyLock::new(|| {
        tokio::runtime::Builder::new_multi_thread()
            .worker_threads(1)
            .enable_all()
            .build()
    });
    RUNTIME
        .as_ref()
        .map_err(|e| e.to_string())?
        .block_on(job)
        .map_err(|e| format!("Could not access the system wallet: {e}"))
}

mod store {
    use super::StoredKey;
    use oo7::{Keyring, Result};

    const ATTRIBUTES: [(&str, &str); 2] = [
        ("application", "software.dutch.Kadenza"),
        ("type", "musickit-key"),
    ];

    pub async fn read() -> Result<Option<StoredKey>> {
        let keyring = Keyring::new().await?;
        let items = keyring.search_items(&ATTRIBUTES.to_vec()).await?;
        let Some(item) = items.first() else {
            return Ok(None);
        };
        if item.is_locked().await? {
            item.unlock().await?;
        }
        Ok(serde_json::from_slice(item.secret().await?.as_bytes()).ok())
    }

    pub async fn write(key: &StoredKey) -> Result<()> {
        let keyring = Keyring::new().await?;
        keyring.unlock().await?;
        let secret = serde_json::to_string(key).expect("plain strings always serialize");
        keyring
            .create_item("Kadenza MusicKit key", &ATTRIBUTES.to_vec(), secret, true)
            .await
    }

    pub async fn delete() -> Result<()> {
        let keyring = Keyring::new().await?;
        keyring.unlock().await?;
        keyring.delete(&ATTRIBUTES.to_vec()).await
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_key_id_from_file_name() {
        assert_eq!(
            key_id_from_name("AuthKey_ABC1234567.p8"),
            Some("ABC1234567")
        );
        assert_eq!(
            key_id_from_name("AuthKey_ABC1234567 (1).p8"),
            Some("ABC1234567")
        );
        assert_eq!(key_id_from_name("AuthKey_short.p8"), None);
        assert_eq!(key_id_from_name("key.p8"), None);
    }
}
