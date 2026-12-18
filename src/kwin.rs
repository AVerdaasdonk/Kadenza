//! Keeps a window above others. Wayland has no request for that, but KWin runs scripts that can.
//! On other desktops this does nothing.

use std::path::PathBuf;
use zbus::{Connection, Proxy};

const NAME: &str = "kadenza-keep-above";

/// Finds our window by its title, now or as soon as it appears.
pub fn keep_above(title: String, on: bool) {
    std::thread::spawn(move || {
        if let Err(error) = run_script(&script(std::process::id(), &title, on)) {
            eprintln!("Could not keep the window above others: {error}");
        }
    });
}

fn script(pid: u32, title: &str, on: bool) -> String {
    let title = serde_json::Value::from(title);
    format!(
        "const apply = w => {{ if (w.pid === {pid} && w.caption === {title}) w.keepAbove = {on}; }};\n\
         workspace.windowList().forEach(apply);\n\
         workspace.windowAdded.connect(apply);\n"
    )
}

fn run_script(script: &str) -> Result<(), Box<dyn std::error::Error>> {
    let directory = std::env::var_os("XDG_RUNTIME_DIR").ok_or("XDG_RUNTIME_DIR is not set")?;
    let path = PathBuf::from(directory).join(format!("{NAME}.js"));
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
        assert!(script(7, "a \"b\"", true).contains(r#"w.pid === 7 && w.caption === "a \"b\"""#));
    }

    /// Run inside a KWin session, with the process ID and title of a window.
    #[test]
    #[ignore = "needs KWin"]
    fn keeps_a_window_above() {
        let variable = |name| std::env::var(name).unwrap();
        let pid = variable("KADENZA_TEST_PID").parse().unwrap();
        let on = variable("KADENZA_TEST_ABOVE") == "true";
        run_script(&script(pid, &variable("KADENZA_TEST_TITLE"), on)).unwrap();
    }
}
