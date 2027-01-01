//! Keeps a window above others. Wayland has no request for that, but KWin runs scripts that can.
//! On other desktops this does nothing.

use crate::APP_ID;
use std::path::PathBuf;
use zbus::{Connection, Proxy};

const NAME: &str = "kadenza-keep-above";

/// Finds our window by its title, now or as soon as it appears.
pub fn keep_above(title: String, on: bool) {
    std::thread::spawn(move || {
        if let Err(error) = run_script(&script(&title, on)) {
            eprintln!("Could not keep the window above others: {error}");
        }
    });
}

/// Goes by our app ID: in a Flatpak, KWin knows us by another process ID than we do.
fn script(title: &str, on: bool) -> String {
    let title = serde_json::Value::from(title);
    format!(
        "const apply = w => {{ if (w.desktopFileName === \"{APP_ID}\" && w.caption === {title}) w.keepAbove = {on}; }};\n\
         workspace.windowList().forEach(apply);\n\
         workspace.windowAdded.connect(apply);\n"
    )
}

fn run_script(script: &str) -> Result<(), Box<dyn std::error::Error>> {
    let directory = std::env::var_os("XDG_RUNTIME_DIR").ok_or("XDG_RUNTIME_DIR is not set")?;
    let mut path = PathBuf::from(directory);
    if let Some(id) = std::env::var_os("FLATPAK_ID") {
        // The part that a Flatpak shares with the rest of the system.
        path.extend(["app".as_ref(), id.as_os_str()]);
    }
    path.push(format!("{NAME}.js"));
    std::fs::write(&path, script)?;
    let path = path.to_str().ok_or("the path is not UTF-8")?;

    let runtime = tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()?;
    runtime.block_on(async {
        const KWIN: &str = "org.kde.KWin";
        let bus = Connection::session().await?;
        let scripting = Proxy::new(&bus, KWIN, "/Scripting", "org.kde.kwin.Scripting").await?;
        // An earlier script would undo this one.
        let _: bool = scripting.call("unloadScript", &(NAME,)).await?;
        let _: i32 = scripting.call("loadScript", &(path, NAME)).await?;
        // Starts what is not running yet. Scripts can be started by number too, but KWin
        // reuses numbers, so that could be another script.
        scripting.call::<_, _, ()>("start", &()).await
    })?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quotes_the_title() {
        assert!(script("a \"b\"", true).contains(r#" && w.caption === "a \"b\"""#));
    }

    /// Run inside a KWin session, with the title of one of our windows.
    #[test]
    #[ignore = "needs KWin"]
    fn keeps_a_window_above() {
        let variable = |name| std::env::var(name).unwrap();
        let on = variable("KADENZA_TEST_ABOVE") == "true";
        run_script(&script(&variable("KADENZA_TEST_TITLE"), on)).unwrap();
    }
}
