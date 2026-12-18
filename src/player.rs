//! Mirrors the MusicKit JS instance for QML and MPRIS.
//!
//! The page reports through [`handle`](qobject::Player::handle), and everything that
//! should happen in the page goes out through the `command` signal.

use crate::{
    kwin,
    mpris::{self, Mpris},
};
use cxx_qt::{CxxQtType, Initialize, Threading};
use cxx_qt_lib::{QJsonObject, QJsonValue, QString};
use std::pin::Pin;

#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("cxx-qt-lib/qjsonobject.h");
        type QJsonObject = cxx_qt_lib::QJsonObject;
    }

    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qml_singleton]
        #[qproperty(bool, ready)]
        #[qproperty(bool, authorized)]
        #[qproperty(QString, connection_error)]
        #[qproperty(QString, track_id)]
        #[qproperty(QString, title)]
        #[qproperty(QString, artist)]
        #[qproperty(QString, album)]
        #[qproperty(QString, artwork)]
        #[qproperty(bool, playing)]
        #[qproperty(bool, loading)]
        #[qproperty(bool, live)]
        #[qproperty(bool, preview_only)]
        #[qproperty(bool, shuffle)]
        #[qproperty(i32, repeat)]
        #[qproperty(f64, volume)]
        #[qproperty(f64, duration)]
        #[qproperty(f64, position)]
        type Player = super::PlayerRust;

        /// Runs one of the commands in web/bridge.js.
        #[qsignal]
        fn command(self: Pin<&mut Player>, name: QString, args: QJsonObject);
        #[qsignal]
        fn failed(self: Pin<&mut Player>, message: QString);
        #[qsignal]
        fn raise_requested(self: Pin<&mut Player>);
        #[qsignal]
        fn quit_requested(self: Pin<&mut Player>);

        /// Takes an event from web/bridge.js.
        #[qinvokable]
        fn handle(self: Pin<&mut Player>, name: &QString, payload: &QJsonObject);
        /// The page is gone, and its session with it.
        #[qinvokable]
        fn reset(self: Pin<&mut Player>);
        #[qinvokable]
        fn play_pause(self: Pin<&mut Player>);
        #[qinvokable]
        fn seek(self: Pin<&mut Player>, seconds: f64);
        /// Keeps our window with this title above others, or stops doing so.
        #[qinvokable]
        fn keep_above(self: &Player, title: &QString, on: bool);
    }

    impl cxx_qt::Threading for Player {}
    impl cxx_qt::Initialize for Player {}
}

#[derive(Default)]
pub struct PlayerRust {
    ready: bool,
    authorized: bool,
    connection_error: QString,
    track_id: QString,
    title: QString,
    artist: QString,
    album: QString,
    artwork: QString,
    playing: bool,
    loading: bool,
    live: bool,
    preview_only: bool,
    shuffle: bool,
    repeat: i32,
    volume: f64,
    duration: f64,
    position: f64,
    mpris: Option<Mpris>,
}

impl Initialize for qobject::Player {
    fn initialize(mut self: Pin<&mut Self>) {
        let qt = self.qt_thread();
        self.as_mut().rust_mut().mpris = Some(Mpris::start(qt));
        self.set_volume(1.0);
    }
}

impl qobject::Player {
    pub fn handle(mut self: Pin<&mut Self>, name: &QString, payload: &QJsonObject) {
        let get = |key: &str| payload.value(&QString::from(key));
        match name.to_string().as_str() {
            "session" => {
                self.as_mut().set_connection_error(QString::default());
                self.as_mut().set_ready(true);
                self.set_authorized(get("authorized").to_bool());
            }
            "connectionFailed" => self.set_connection_error(get("message").to_string()),
            "state" => self.set_state(payload),
            "time" => {
                let position = get("position").to_double();
                self.as_mut().set_position(position);
                if let Some(mpris) = &self.rust().mpris {
                    mpris.set_position(position, get("seeked").to_bool());
                }
            }
            "error" => self.failed(get("message").to_string()),
            other => eprintln!("Unknown event from the web player: {other}"),
        }
    }

    pub fn reset(mut self: Pin<&mut Self>) {
        self.as_mut().set_connection_error(QString::default());
        self.as_mut().set_ready(false);
        self.as_mut().set_authorized(false);
        let mut idle = QJsonObject::default();
        idle.insert(
            &QString::from("volume"),
            &QJsonValue::from(self.rust().volume),
        );
        self.as_mut().set_state(&idle);
        self.set_position(0.0);
    }

    fn set_state(mut self: Pin<&mut Self>, state: &QJsonObject) {
        let get = |key: &str| state.value(&QString::from(key));
        // The setters only signal when the value really changed.
        self.as_mut().set_title(get("title").to_string());
        self.as_mut().set_artist(get("artist").to_string());
        self.as_mut().set_album(get("album").to_string());
        self.as_mut().set_artwork(get("artwork").to_string());
        self.as_mut().set_duration(get("duration").to_double());
        self.as_mut().set_playing(get("playing").to_bool());
        self.as_mut().set_loading(get("loading").to_bool());
        self.as_mut().set_live(get("live").to_bool());
        self.as_mut().set_preview_only(get("previewOnly").to_bool());
        self.as_mut().set_shuffle(get("shuffle").to_bool());
        self.as_mut().set_repeat(get("repeat").to_int());
        self.as_mut().set_volume(get("volume").to_double());
        self.as_mut().set_track_id(get("id").to_string());

        let player = self.rust();
        if let Some(mpris) = &player.mpris {
            mpris.set_state(mpris::State {
                track_id: player.track_id.to_string(),
                title: player.title.to_string(),
                artist: player.artist.to_string(),
                album: player.album.to_string(),
                artwork: player.artwork.to_string(),
                duration: player.duration,
                live: player.live,
                playing: player.playing,
                shuffle: player.shuffle,
                repeat: player.repeat,
                volume: player.volume,
            });
        }
    }

    pub fn play_pause(self: Pin<&mut Self>) {
        let name = if self.rust().playing { "pause" } else { "play" };
        self.send(name, &[]);
    }

    pub fn seek(self: Pin<&mut Self>, seconds: f64) {
        let position = seconds.min(self.rust().duration).max(0.0);
        self.send("seek", &[("position", position.into())]);
    }

    pub fn keep_above(&self, title: &QString, on: bool) {
        kwin::keep_above(title.to_string(), on);
    }

    pub fn send(self: Pin<&mut Self>, name: &str, args: &[(&str, QJsonValue)]) {
        let mut object = QJsonObject::default();
        for (key, value) in args {
            object.insert(&QString::from(*key), value);
        }
        self.command(QString::from(name), object);
    }
}
