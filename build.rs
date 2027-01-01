use cxx_qt_build::{CxxQtBuilder, QmlFile, QmlModule};

fn main() {
    println!("cargo::rustc-link-lib=KF6I18nQml");
    // Not with qt_module: that only looks next to the rest of Qt, and a Flatpak has it in /app.
    println!("cargo::rustc-link-lib=Qt6WebEngineQuick");
    println!("cargo::rerun-if-changed=src/imagecache.h");
    println!("cargo::rerun-if-changed=src/application.h");
    let pages = [
        "qml/AppMenuBar.qml",
        "qml/ArtistPage.qml",
        "qml/ChartsPage.qml",
        "qml/ColumnSet.qml",
        "qml/CoverDelegate.qml",
        "qml/CoverShelf.qml",
        "qml/DelayedSearchField.qml",
        "qml/DetailColumns.qml",
        "qml/DetailsHeader.qml",
        "qml/Main.qml",
        "qml/GridPage.qml",
        "qml/HomePage.qml",
        "qml/LibrarySearchBar.qml",
        "qml/LinkLabel.qml",
        "qml/Marquee.qml",
        "qml/MenuTrigger.qml",
        "qml/MiniPlayer.qml",
        "qml/PagedList.qml",
        "qml/PlayerBar.qml",
        "qml/PlaylistDialog.qml",
        "qml/QueueDelegate.qml",
        "qml/QueuePage.qml",
        "qml/RadioPage.qml",
        "qml/RowDelegate.qml",
        "qml/SearchPage.qml",
        "qml/SettingsPage.qml",
        "qml/SignInWindow.qml",
        "qml/SongMenu.qml",
        "qml/SongsHeading.qml",
        "qml/SortAction.qml",
        "qml/TrackDelegate.qml",
        "qml/TracksPage.qml",
        "qml/TrayIcon.qml",
        "qml/ViewAction.qml",
        "qml/WebPlayer.qml",
    ]
    .map(QmlFile::from);
    let singletons = [
        "qml/Api.qml",
        "qml/Format.qml",
        "qml/Queue.qml",
        "qml/ViewSettings.qml",
    ]
    .map(|file| QmlFile::from(file).singleton(true));

    let builder = CxxQtBuilder::new_qml_module(
        QmlModule::new("org.kadenza.app").qml_files(pages.into_iter().chain(singletons)),
    )
    .qt_module("Network")
    .files(["src/credentials.rs", "src/player.rs", "src/qt.rs"]);

    // SAFETY: only adds include paths, for klocalizedqmlcontext.h and our own headers.
    unsafe {
        builder.cc_builder(|cc| {
            cc.include("src");
            cc.include("/usr/include/KF6/KI18n");
            // Newer KDE Frameworks (seen in 6.33) keep klocalizedqmlcontext.h here.
            cc.include("/usr/include/KF6/KI18nQml");
            cc.include("/usr/include/qt6/QtQmlIntegration");
            // The same in the KDE SDK for Flatpak.
            cc.include("/usr/include/QtQmlIntegration");
        })
    }
    .build();
}
