# Kadenza

A native KDE Plasma client for Apple Music, written in Rust with Kirigami.

It needs an Apple Music subscription and, for now, your own MusicKit key from a
paid Apple Developer account.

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
the app. Kadenza uses the copy from an installed Google Chrome or Firefox. Set
`KADENZA_WIDEVINE` to the path of `libwidevinecdm.so` to choose one yourself.

## Building

Fedora packages:

    cargo rust gcc-c++ mold qt6-qtwebengine-devel qt6-qtwebchannel-devel
    kf6-ki18n-devel kf6-kirigami kf6-kirigami-addons kf6-qqc2-desktop-style

On an immutable system such as Bazzite, build in a container whose Qt is **no newer
than the host's**, or the binary won't start on the host:

    distrobox enter applemusic-dev -- cargo build
    ./target/debug/kadenza

## Installing

    ./install.sh            # for the current user; run it again to update
    ./install.sh --remove

This builds an optimised version, in the container above when there is no `cargo`, and puts it
in `~/.local/bin` with an icon and an entry in the application menu. It uses the system's Qt, so run it
again if Kadenza stops starting after a system update.

## Development

    cargo test
    cargo clippy --all-targets

Run the interface with made-up data, without a key or an account:

    KADENZA_FAKE_MUSICKIT=$PWD/tests/fake-musickit.js ./target/debug/kadenza

## To do

### Verify with a real account

Only tested with made-up data so far, apart from DRM with a public test stream.

- [ ] Import a real `.p8` key and find it again in KWallet after a restart.
- [ ] Sign in through Apple's window, and still be signed in after a restart.
- [ ] Load a real library.
- [ ] Play a full-length song.
- [ ] Start the app a second time: the running window should come forward.

### Known gaps

- [ ] Playing from a long list only queues the songs loaded so far (100 at a time).
- [ ] The developer token lasts 14 days and is only renewed at startup. Renew it while
      running, without interrupting the music.
- [ ] Narrow windows have no seek bar, volume or repeat.
- [ ] Songs, and lists of more than 500 items, cannot be sorted: Apple does not sort, and loading them whole is too slow.
- [ ] Shuffling a list picks at most 300 songs, from at most 1,000 of the list.
- [ ] Volume, window size, shuffle and repeat are not remembered.

### Features

- [ ] Biographies on artist pages, and all top songs instead of the first ten.
- [ ] Queue: reorder, remove, "Play Next" and "Add to Queue".
- [ ] Add whole albums to the library and to playlists.
- [ ] Remove, move and rename in playlists, if Apple ever opens its API for that.
- [ ] Charts, and browsing radio stations.
- [ ] Lyrics, if Apple's public API allows it.
- [ ] Keep playing in the background with the window closed, with a tray icon.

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
  - Widevine: allow reading the browser's copy from the sandbox, or download it from
    Google on first run. Check the licence for either.
  - Check that the Flatpak's QtWebEngine can play AAC.
  - Check that storing the key works from inside the sandbox.
- [ ] Settle the name ("Kadenza" is a placeholder) and app ID. Neither it nor the icon may
      look like an official Apple product.
- [ ] Confirm the licence (`Cargo.toml` says GPL-3.0-or-later) and add a `LICENSE` file.
- [ ] Add AppStream metadata and screenshots, which Flathub requires.

### Project

- [ ] Put the code in git, with CI for the build, tests and clippy.
- [ ] Extract the interface texts so they can be translated.
- [ ] Automate the interface test that uses the made-up data.
- [ ] Check keyboard navigation and screen reader support.
