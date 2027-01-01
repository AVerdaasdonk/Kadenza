# Kadenza

A native KDE Plasma client for Apple Music, written in Rust with Kirigami.

It needs an Apple Music subscription and, for now, your own MusicKit key from a
paid Apple Developer account.

## Features

- **Your library**: recently added, artists, albums, playlists and songs, each with its own search.
- **Views**: covers, a list, or details with columns you can choose and resize. Albums, playlists and
  the songs in a playlist can be sorted.
- **Home**: Apple's recommendations for you.
- **Charts** and **radio**: your own station, live radio, and stations per genre.
- **Search** all of Apple Music for songs, artists, albums, playlists and radio stations.
- **Artist pages** with top songs, releases and similar artists.
- **Playback**: shuffle, repeat, gapless playback and your history.
- **Queue**: drag the next songs into another order or remove them. Right-click a song, album or
  playlist to play it next or to add it to the end.
- **Playlists**: create them, and add songs or whole albums.
- **Adding to your library**: songs, albums and playlists.
- **Playing in the background** with the window closed, with an icon in the system tray.
- **Mini player** that can stay above other windows on Plasma.
- **Desktop integration**: media keys and Plasma's media controls (MPRIS), keyboard shortcuts, and
  a hamburger menu or a menu bar (Ctrl+M).
- **Caching** of covers and Apple's answers, for speed and fewer requests.

## How it works

Apple has no native Linux SDK and no OAuth for Apple Music. The supported route is
MusicKit JS, so:

- **Interface**: Kirigami/QML (`qml/`).
- **Core**: Rust with cxx-qt (`src/`): key storage, token signing, MPRIS.
- **Sound and API**: a hidden QtWebEngine page (`web/`) runs Apple's MusicKit JS. It
  is the only thing that talks to Apple, over a web channel to the Rust `Player`.
- **Sign-in**: Apple's own page in a separate window. MusicKit keeps the resulting
  user token in the web profile, in `~/.local/share/kadenza`.
- **Key**: the `.p8` key is stored through the Secret Service (KWallet). Only
  short-lived tokens signed with it reach the page.

Full-length songs are DRM-protected and need Widevine, which can't be shipped with
the app. Kadenza uses the copy from an installed Google Chrome or Firefox; as a Flatpak only
Chrome's. Set `KADENZA_WIDEVINE` to the path of `libwidevinecdm.so` to choose one yourself.

## Building

Fedora packages:

    cargo rust gcc-c++ mold qt6-qtwebengine-devel qt6-qtwebchannel-devel
    kf6-ki18n-devel kf6-kirigami kf6-kirigami-addons kf6-qqc2-desktop-style

On an immutable system such as Bazzite, build in a container whose Qt is **no newer
than the host's**, or the binary won't start on the host:

    distrobox enter applemusic-dev -- cargo build
    ./target/debug/kadenza

## Installing

### As a Flatpak

    ./install.sh --flatpak      # for the current user; run it again to update
    flatpak uninstall --user org.kadenza.Kadenza

This keeps its own Qt, so system updates cannot break it. It replaces a copy installed the other
way. It does not share that copy's key and sign-in, so add the key and sign in once more.

To move to a newer Qt, raise `runtime-version` and `base-version` in `org.kadenza.Kadenza.yml`
together, and install again.

### From your own Flatpak repository

For several PCs: GitHub Actions builds each release, a machine at home keeps a signed Flatpak
repository of them, and the PCs install and update from it with `flatpak update`.

**Releasing.** Raise `version` in `Cargo.toml`, commit, then tag and push:

    git tag v0.2.0 && git push origin v0.2.0

`.github/workflows/flatpak.yml` builds the Flatpak and attaches `kadenza-x86_64.flatpak` to a
GitHub release. It refuses a tag that does not match `Cargo.toml`.

**The server** (any always-on machine with Docker or Podman, such as a NAS, TrueNAS or Unraid)
keeps one repository that can hold several apps. Copy the `server` folder to it, then:

    cp env.example .env         # fill in REPO_URL, SOURCES and GITHUB_TOKEN
    docker compose up -d

`SOURCES` lists the apps as `owner/repo:file`, separated by spaces, for example
`AVerdaasdonk/Kadenza:kadenza-x86_64.flatpak`. Another app only needs a workflow like this one and
an entry there. The token is a fine-grained GitHub token with read-only *Contents* access to just
those repositories. The updater checks for new releases every hour, signs them and adds them to
`data/repo`, which nginx serves. On first start it makes the signing key in `data/gnupg`: **back
that folder up**; with a new key every PC has to add the repository again. To add a bundle by
hand: `docker compose run --rm updater --import /data/kadenza-x86_64.flatpak` (put it in `data/`
first). nginx does not run as root, so the updater makes `data/repo` readable for everyone. If the
log says it could not, give *everyone* read access to that folder in the NAS's permission settings.

**Each PC:**

    flatpak install --user http://nas.local:8080/org.kadenza.Kadenza.flatpakref

This adds the repository as `home` (`REPO_NAME`), with Flathub for the KDE runtime. Other apps
from it: `flatpak install --user home <app-id>`. After that, `flatpak update` (or Discover) brings
new versions. A PC that had Kadenza from `./install.sh --flatpak` switches over with
`flatpak install --user --reinstall home org.kadenza.Kadenza`; the key and sign-in are kept.

### With the system's Qt

    ./install.sh            # for the current user; run it again to update
    ./install.sh --remove

This builds an optimised version, in the container above when there is no `cargo`, and puts it
in `~/.local/bin` with an icon and an entry in the application menu.

It uses the system's Qt, so Kadenza can stop starting after a system update. If so, build it again. When
building in a container, first upgrade the container, to a Qt no newer than `rpm -q qt6-qtbase` shows on
the host:

    distrobox enter applemusic-dev -- sudo dnf upgrade 'qt6-*' 'kf6-*'
    ./install.sh

## Development

    cargo test
    cargo clippy --all-targets

Run the interface with made-up data, without a key or an account:

    KADENZA_FAKE_MUSICKIT=$PWD/tests/fake-musickit.js ./target/debug/kadenza

## To do

### Known gaps

- [ ] Playing from a long list only queues the songs loaded so far (100 at a time), and at most 300.
      Play Next and Add to Queue take at most the first 300 songs of a playlist.
- [ ] The developer token lasts 14 days and is only renewed at startup. Renew it while
      running, without interrupting the music.
- [ ] Narrow windows have no seek bar. Volume and repeat are only in the menu there.
- [ ] Songs, and lists of more than 500 items, cannot be sorted: Apple does not sort, and loading them whole is too slow.
- [ ] Shuffling a list picks at most 300 songs, from at most 1,000 of the list.
- [ ] Volume, window size, shuffle and repeat are not remembered.

### Ideas

None of these exist yet.

- [ ] Remove, move and rename in playlists, if Apple ever opens its API for that.
- [ ] Lyrics, if Apple's public API allows it.

### Distribution

**Never ship the `.p8` key.** Anyone could extract it and sign tokens as us, and
revoking it would break every installed copy. The app only needs a developer token.

- [ ] Decide whether to offer our own token at all. Apple limits the requests per developer token, so
      all users would probably share one limit. With their own key, everyone has their own.
- [ ] If so, choose where the token comes from:
  - a small token server that holds the key and hands out short-lived tokens, with
    caching and rate limits (preferred); or
  - a token built into each release. Apple caps tokens at 6 months, so copies that
    are not updated stop working.
- [ ] Keep "use your own key" as an advanced option.
- [ ] Read the MusicKit terms in the Apple Developer agreement: is this kind of client
      allowed, and what are the rules on charging and on sharing credentials? Ask Apple if needed:
  - 3.3.6(D) forbids downloading "MusicKit Content", which includes graphics. Do the covers
    that we keep on disk (`src/imagecache.h`) count?
  - 3.3.3(D) forbids caching Apple's data, "except the data that Apple expressly provides".
    Does that cover the answers we keep (`web/cache.js`)?
  - 2.8 forbids "a substitute or similar service".
  - 3.3.6(D) forbids charging for access to Apple Music, also indirectly, such as with ads.
- [ ] Package as a Flatpak and publish on Flathub:
  - Widevine: it now reads Chrome's copy, which needs access to Chrome's files. Or download it
    from Google on first run. Check the licence for either.
  - List the crates as sources, because Flathub builds without a network.
  - Keeping the mini player above other windows needs access to KWin, which Flathub may refuse.
- [ ] Settle the name ("Kadenza" is a placeholder) and app ID. Neither it nor the icon may
      look like an official Apple product.
- [ ] Confirm the licence (`Cargo.toml` says GPL-3.0-or-later) and add a `LICENSE` file.
- [ ] Add AppStream metadata and screenshots, which Flathub requires.

### Project

- [ ] Publish the code, with CI for the build, tests and clippy.
- [ ] Extract the interface texts so they can be translated.
- [ ] Automate the interface test that uses the made-up data.
- [ ] Check keyboard navigation and screen reader support.
