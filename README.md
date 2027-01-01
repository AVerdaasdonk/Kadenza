# Kadenza

A native KDE Plasma client for Apple Music, written in Rust with Kirigami.

![Kadenza showing a playlist, with the player bar at the bottom](docs/screenshot.png)

Kadenza is an independent project. It is not made, endorsed or supported by Apple. Apple Music
is a trademark of Apple Inc.

It is early software: it works well for daily use, but expect rough edges (see
[Known limitations](#known-limitations)).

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

  ![The mini player](docs/mini-player.png)

- **Desktop integration**: media keys and Plasma's media controls (MPRIS), keyboard shortcuts, and
  a hamburger menu or a menu bar (Ctrl+M).
- **Caching** of covers and Apple's answers, for speed and fewer requests.

## What you need

- An **Apple Music subscription**.
- A **MusicKit key** from a paid [Apple Developer](https://developer.apple.com/programs/)
  account. Apple offers no other way for an app like this to reach Apple Music, and Kadenza does
  not ship a key of its own.
- **Google Chrome** (the Flatpak `com.google.Chrome`, or installed natively) for full-length songs.
  They are DRM-protected and need Widevine, which cannot be shipped with Kadenza, so it uses
  Chrome's copy. Natively it can also use Firefox's. Without it, you only hear previews.

### Creating the MusicKit key

On [developer.apple.com](https://developer.apple.com/account/resources/), under *Certificates,
Identifiers & Profiles*:

1. **Identifiers** → **+** → *Media IDs*. Give it a description and an identifier, such as
   `media.com.example.kadenza`.
2. **Keys** → **+**. Name the key, tick *Media Services (MusicKit, ShazamKit, Apple Music Feed)*,
   click *Configure* and choose the Media ID from step 1. Register it.
3. **Download** the `AuthKey_XXXXXXXXXX.p8` file. Apple lets you download it only once.
4. Your **Team ID** is shown under *Membership details* on the account page.

In Kadenza, open **Settings**, choose the `.p8` file (the Key ID is filled in from its name),
enter the Team ID and click **Save key**. Then sign in with your Apple Account.

## Installing

### From a release

Download `kadenza-x86_64.flatpak` from the [latest release](../../releases/latest), then:

    flatpak install --user kadenza-x86_64.flatpak

The KDE runtime comes from [Flathub](https://flathub.org/setup), which needs to be set up. To
update, install a newer release the same way.

### From source, as a Flatpak

    git clone https://github.com/AVerdaasdonk/Kadenza.git
    cd Kadenza
    ./install.sh --flatpak      # for the current user; run it again to update

This needs `flatpak`; the script installs the rest from Flathub. The first build downloads the
KDE SDK and takes a while. To uninstall: `flatpak uninstall --user software.dutch.Kadenza`.

### From source, with the system's Qt

    ./install.sh                # for the current user; run it again to update
    ./install.sh --remove

This builds an optimised version and puts it in `~/.local/bin` with an icon and an entry in the
application menu. It uses the system's Qt, so it can stop starting after a system update that
brings a newer Qt; then build it again. The Flatpak does not have this problem.

## Privacy

Kadenza talks only to Apple. It has no telemetry, and there is no server of its own.

- **Your key** is stored in the system's keyring (the Secret Service, such as KWallet). It never
  leaves your computer: Kadenza signs short-lived tokens with it, and only those reach Apple.
- **Your sign-in** is kept by Apple's MusicKit in Kadenza's web profile, in
  `~/.local/share/kadenza` (in a Flatpak: `~/.var/app/software.dutch.Kadenza`).
- **Covers and Apple's answers** are cached on disk, for speed.

## How it works

Apple has no native Linux SDK and no OAuth for Apple Music. The supported route is
MusicKit JS, so:

- **Interface**: Kirigami/QML (`qml/`).
- **Core**: Rust with cxx-qt (`src/`): key storage, token signing, MPRIS.
- **Sound and API**: a hidden QtWebEngine page (`web/`) runs Apple's MusicKit JS. It
  is the only thing that talks to Apple, over a web channel to the Rust `Player`.
- **Sign-in**: Apple's own page in a separate window.

Set `KADENZA_WIDEVINE` to the path of `libwidevinecdm.so` to choose a Widevine copy yourself.

## Building

Packages on Fedora:

    cargo rust gcc-c++ mold qt6-qtwebengine-devel qt6-qtwebchannel-devel
    kf6-ki18n-devel kf6-kirigami kf6-kirigami-addons kf6-qqc2-desktop-style

Then:

    cargo build
    ./target/debug/kadenza

On an immutable system such as Fedora Atomic or Bazzite, build in a container (for example with
distrobox) whose Qt is **no newer than the host's**, or the binary won't start on the host.
`./install.sh` uses the distrobox container named in `KADENZA_CONTAINER` when there is no `cargo`.

## Contributing

Issues and pull requests are welcome. Before sending a change:

    cargo test
    cargo clippy --all-targets
    cargo fmt

You can run the interface with made-up data, without a key or an Apple account:

    KADENZA_FAKE_MUSICKIT=$PWD/tests/fake-musickit.js ./target/debug/kadenza

Releases are described in [docs/releasing.md](docs/releasing.md).

## Known limitations

- Playing from a long list only queues the songs loaded so far (100 at a time), and at most 300.
  Play Next and Add to Queue take at most the first 300 songs of a playlist.
- The developer token lasts 14 days and is only renewed at startup, so restart Kadenza at least
  every two weeks.
- Narrow windows have no seek bar. Volume and repeat are only in the menu there.
- Songs, and lists of more than 500 items, cannot be sorted: Apple does not sort, and loading
  them whole is too slow.
- Shuffling a list picks at most 300 songs, from at most 1,000 of the list.
- Volume, window size, shuffle and repeat are not remembered.
- Only x86_64 builds are published.

## Ideas

- Remove, move and rename in playlists, if Apple ever opens its API for that.
- Lyrics, if Apple's public API allows it.
- Translations: the interface texts still need to be extracted.
- CI for the build, tests and clippy on every change.
- Better keyboard navigation and screen reader support.
- Publishing on Flathub.

## Licence

Kadenza is free software under the [GNU General Public License v3.0 or later](LICENSE).
