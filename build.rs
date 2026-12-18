use cxx_qt_build::{CxxQtBuilder, QmlFile, QmlModule};

fn main() {
    println!("cargo::rustc-link-lib=KF6I18nQml");
    println!("cargo::rerun-if-changed=src/imagecache.h");
    let pages = [
        "qml/AppMenuBar.qml",
        "qml/ArtistPage.qml",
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
        "qml/MiniPlayer.qml",
        "qml/PagedList.qml",
        "qml/PlayerBar.qml",
        "qml/PlaylistDialog.qml",
        "qml/QueuePage.qml",
        "qml/RowDelegate.qml",
        "qml/SearchPage.qml",
        "qml/SettingsPage.qml",
        "qml/SignInWindow.qml",
        "qml/SongMenu.qml",
        "qml/SortAction.qml",
        "qml/TrackDelegate.qml",
        "qml/TracksPage.qml",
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
    .qt_module("WebEngineQuick")
    .files(["src/credentials.rs", "src/player.rs", "src/qt.rs"]);

    // SAFETY: only adds include paths, for klocalizedqmlcontext.h and imagecache.h.
    unsafe {
        builder.cc_builder(|cc| {
            cc.include("src");
            cc.include("/usr/include/KF6/KI18n");
            cc.include("/usr/include/qt6/QtQmlIntegration");
        })
    }
    .build();
}
