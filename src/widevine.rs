//! Finds a Widevine CDM installed by the system or another browser.

use std::path::{Path, PathBuf};

const LIBRARY: &str = "libwidevinecdm.so";

/// With links resolved: in a Flatpak, QtWebEngine's inner sandbox gets to see only the file itself.
pub fn find() -> Option<PathBuf> {
    let path = search()?;
    Some(path.canonicalize().unwrap_or(path))
}

fn search() -> Option<PathBuf> {
    if let Some(path) = std::env::var_os("KADENZA_WIDEVINE") {
        return Some(path.into());
    }

    let home = PathBuf::from(std::env::var_os("HOME")?);
    let chrome_flatpak = "flatpak/app/com.google.Chrome/current/active/files/extra";
    let chromes = [
        "/usr/lib64/chromium-browser".into(),
        "/usr/lib/chromium".into(),
        "/opt/google/chrome".into(),
        Path::new("/var/lib").join(chrome_flatpak),
        home.join(".local/share").join(chrome_flatpak),
    ];
    let firefoxes = [
        ".mozilla/firefox",
        ".config/mozilla/firefox",
        ".var/app/org.mozilla.firefox/.mozilla/firefox",
        ".var/app/org.mozilla.firefox/config/mozilla/firefox",
    ];

    chromes
        .iter()
        .map(|dir| {
            dir.join("WidevineCdm/_platform_specific/linux_x64")
                .join(LIBRARY)
        })
        .find(|path| path.is_file())
        .or_else(|| {
            firefoxes
                .iter()
                .find_map(|dir| newest_in_profiles(&home.join(dir)))
        })
}

/// Firefox keeps it in `<profile>/gmp-widevinecdm/<version>/`.
fn newest_in_profiles(profiles: &Path) -> Option<PathBuf> {
    std::fs::read_dir(profiles)
        .ok()?
        .flatten()
        .filter_map(|profile| std::fs::read_dir(profile.path().join("gmp-widevinecdm")).ok())
        .flat_map(|versions| versions.flatten())
        .filter(|version| version.path().join(LIBRARY).is_file())
        .max_by_key(|version| version_key(&version.file_name().to_string_lossy()))
        .map(|version| version.path().join(LIBRARY))
}

fn version_key(version: &str) -> Vec<u32> {
    version
        .split('.')
        .map(|part| part.parse().unwrap_or(0))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn versions_sort_numerically() {
        assert!(version_key("4.10.3112.0") > version_key("4.9.9999.0"));
    }
}
