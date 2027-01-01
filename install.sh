#!/bin/bash
# Builds Kadenza and installs it for the current user. Run it again to update.
# "./install.sh --remove" uninstalls; settings and the sign-in are kept.
# "./install.sh --flatpak" installs it as a Flatpak instead, which keeps its own Qt.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"

program=$HOME/.local/bin/kadenza
data=${XDG_DATA_HOME:-$HOME/.local/share}
entry=$data/applications/software.dutch.Kadenza.desktop
icons=$data/icons/hicolor
icon=$icons/scalable/apps/software.dutch.Kadenza.svg
# From before the app ID changed.
old=("$data/applications/org.kadenza.Kadenza.desktop" "$icons/scalable/apps/org.kadenza.Kadenza.svg")

if [[ ${1:-} == --remove ]]; then
    rm -f "$program" "$entry" "$icon" "${old[@]}"
    echo "Removed Kadenza."
    exit
fi

if [[ ${1:-} == --flatpak ]]; then
    # Not in target/: cargo hangs when it finds this there.
    work=${XDG_CACHE_HOME:-$HOME/.cache}/kadenza-flatpak
    flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    flatpak info org.flatpak.Builder >/dev/null 2>&1 ||
        flatpak install --user --noninteractive flathub org.flatpak.Builder
    flatpak run org.flatpak.Builder --user --install --force-clean --install-deps-from=flathub \
        --state-dir="$work/state" "$work/build" software.dutch.Kadenza.yml
    # The menu would go on opening the other copy.
    rm -f "$program" "$entry" "$icon" "${old[@]}"
    echo "Installed the Flatpak. Restart Kadenza if it is running."
    exit
fi

if command -v cargo >/dev/null; then
    cargo build --release
else
    # On an immutable system, build in a container; see the README.
    distrobox enter "${KADENZA_CONTAINER:-applemusic-dev}" -- \
        bash -c 'cd "$1" && cargo build --release' _ "$PWD"
fi

install -Dm755 target/release/kadenza "$program"
rm -f "${old[@]}"
mkdir -p "$(dirname "$entry")"
sed "s|^Exec=.*|Exec=\"$program\"|" software.dutch.Kadenza.desktop >"$entry"
chmod 755 "$entry"
install -Dm644 software.dutch.Kadenza.svg "$icon"
touch "$icons"
if [[ -e $icons/icon-theme.cache ]] && command -v gtk-update-icon-cache >/dev/null; then
    gtk-update-icon-cache --force --ignore-theme-index --quiet "$icons" || true
fi
if command -v kbuildsycoca6 >/dev/null; then
    kbuildsycoca6 >/dev/null 2>&1 || true # lets the menu notice it now
fi
echo "Installed $program. Restart Kadenza if it is running."
