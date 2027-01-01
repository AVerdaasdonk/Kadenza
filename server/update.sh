#!/bin/bash
# Keeps a signed Flatpak repository of Kadenza up to date with the latest GitHub release.
#   update.sh                 checks now and then every $INTERVAL seconds
#   update.sh --once          checks once
#   update.sh --import FILE   adds a .flatpak bundle from disk instead
# Everything is kept in $DATA: the repository (served by the web server) in $DATA/repo,
# the signing key in $DATA/gnupg. Back up the key: without it, every PC has to add the
# repository again.
set -euo pipefail

DATA=${DATA:-/data}
GITHUB_REPO=${GITHUB_REPO:-AVerdaasdonk/Kadenza}
ASSET=${ASSET:-kadenza-x86_64.flatpak}
INTERVAL=${INTERVAL:-3600}
: "${REPO_URL:?Set REPO_URL to the address the other PCs use, such as http://nas.local:8080/}"
REPO_URL=${REPO_URL%/}/

repo=$DATA/repo
export GNUPGHOME=$DATA/gnupg

log() { echo "$(date '+%F %T') $*"; }

github() {
    curl -fsSL -H "Authorization: Bearer ${GITHUB_TOKEN:?Set GITHUB_TOKEN}" \
        -H "X-GitHub-Api-Version: 2022-11-28" "$@"
}

setup() {
    if [[ ! -e $GNUPGHOME/key-id ]]; then
        log "Making the signing key"
        mkdir -p "$GNUPGHOME"
        chmod 700 "$GNUPGHOME"
        gpg --batch --passphrase '' --quick-gen-key "Kadenza Flatpak repository" ed25519 sign never
        gpg --list-keys --with-colons | awk -F: '/^fpr/ { print $10; exit }' >"$GNUPGHOME/key-id"
    fi
    key=$(cat "$GNUPGHOME/key-id")
    if [[ ! -e $repo/config ]]; then
        log "Making the repository"
        ostree init --mode=archive-z2 --repo="$repo"
    fi
    # Written every time, so that a changed REPO_URL is picked up.
    local public
    public=$(gpg --export "$key" | base64 -w0)
    cat >"$repo/kadenza.flatpakrepo" <<EOF
[Flatpak Repo]
Title=Kadenza
Url=$REPO_URL
Homepage=https://github.com/$GITHUB_REPO
Comment=Kadenza, an Apple Music client for KDE
GPGKey=$public
EOF
    cat >"$repo/kadenza.flatpakref" <<EOF
[Flatpak Ref]
Title=Kadenza
Name=org.kadenza.Kadenza
Branch=master
Url=$REPO_URL
IsRuntime=false
SuggestRemoteName=kadenza
RuntimeRepo=https://dl.flathub.org/repo/flathub.flatpakrepo
GPGKey=$public
EOF
}

import() {
    flatpak build-import-bundle --no-update-summary --gpg-sign="$key" "$repo" "$1"
    flatpak build-update-repo --title=Kadenza --gpg-sign="$key" \
        --generate-static-deltas --prune --prune-depth=3 "$repo"
}

check() {
    local release tag id file
    release=$(github "https://api.github.com/repos/$GITHUB_REPO/releases/latest")
    tag=$(jq -r .tag_name <<<"$release")
    if [[ $tag == "$(cat "$DATA/tag" 2>/dev/null)" ]]; then
        return
    fi
    id=$(jq -r --arg name "$ASSET" '.assets[] | select(.name == $name) | .id' <<<"$release")
    if [[ -z $id ]]; then
        log "Release $tag has no $ASSET (yet)"
        return
    fi
    log "Adding $tag"
    file=$(mktemp -p "$DATA" bundle.XXXXXX)
    github -H "Accept: application/octet-stream" -o "$file" \
        "https://api.github.com/repos/$GITHUB_REPO/releases/assets/$id"
    import "$file"
    rm -f "$file"
    echo "$tag" >"$DATA/tag"
    log "Published $tag"
}

setup
case ${1:-} in
--import)
    import "${2:?Give the .flatpak file}"
    log "Published $2"
    ;;
--once) check ;;
*)
    while true; do
        check || log "Checking failed; trying again later"
        sleep "$INTERVAL"
    done
    ;;
esac
