#!/bin/bash
# Builds Kadenza and installs it for the current user. Run it again to update.
# "./install.sh --remove" uninstalls; settings and the sign-in are kept.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"

program=$HOME/.local/bin/kadenza
data=${XDG_DATA_HOME:-$HOME/.local/share}
entry=$data/applications/org.kadenza.Kadenza.desktop
icons=$data/icons/hicolor
icon=$icons/scalable/apps/org.kadenza.Kadenza.svg

if [[ ${1:-} == --remove ]]; then
    rm -f "$program" "$entry" "$icon"
    echo "Removed Kadenza."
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
mkdir -p "$(dirname "$entry")"
sed "s|^Exec=.*|Exec=\"$program\"|" org.kadenza.Kadenza.desktop >"$entry"
chmod 755 "$entry"
install -Dm644 org.kadenza.Kadenza.svg "$icon"
touch "$icons"
if [[ -e $icons/icon-theme.cache ]] && command -v gtk-update-icon-cache >/dev/null; then
    gtk-update-icon-cache --force --ignore-theme-index --quiet "$icons" || true
fi
if command -v kbuildsycoca6 >/dev/null; then
    kbuildsycoca6 >/dev/null 2>&1 || true # lets the menu notice it now
fi
echo "Installed $program. Restart Kadenza if it is running."
