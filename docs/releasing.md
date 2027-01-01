# Releasing

## A new version

Raise `version` in `Cargo.toml`, commit, then tag and push:

    git tag v0.2.0 && git push origin main v0.2.0

`.github/workflows/flatpak.yml` builds the Flatpak and attaches `kadenza-x86_64.flatpak` to a
GitHub release. It refuses a tag that does not match `Cargo.toml`. Starting the workflow by hand
from the Actions tab builds it too, but only keeps the file as a workflow artifact.

## A newer Qt

The Flatpak brings its own Qt from the KDE runtime. To move to a newer one, raise
`runtime-version` and `base-version` in `software.dutch.Kadenza.yml` together (they must match),
and check that it still builds with `./install.sh --flatpak`.

## A Flatpak repository at home

For updates through `flatpak update` on several PCs, a machine at home can keep a signed Flatpak
repository of the releases: see
[nas-flatpak-repo](https://github.com/AVerdaasdonk/nas-flatpak-repo). Its `SOURCES` lists
Kadenza as `AVerdaasdonk/Kadenza:kadenza-x86_64.flatpak`. Each PC then installs it with:

    flatpak install --user http://nas.local:8080/software.dutch.Kadenza.flatpakref

This adds the repository as `home`, with Flathub for the KDE runtime. A PC that had Kadenza from
`./install.sh --flatpak` switches over with
`flatpak install --user --reinstall home software.dutch.Kadenza`; the key and sign-in are kept.
