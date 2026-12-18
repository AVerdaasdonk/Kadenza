import QtQuick.Controls as QQC2
import org.kadenza.app

// What can be done with a song, or with an album or playlist.
QQC2.Menu {
    id: menu

    property var song: null // as made by Format.item()
    readonly property bool isSong: song?.type.endsWith("songs") ?? false
    readonly property bool isAlbum: song?.type.endsWith("albums") ?? false
    readonly property bool inLibrary: song?.type.startsWith("library-") ?? false

    signal playNextRequested(var item)
    signal queueRequested(var item)
    signal playlistRequested(var item)
    signal libraryRequested(var item)

    margins: 0 // stay inside the window

    component Entry: QQC2.MenuItem {
        property bool shown: true
        visible: shown
        height: shown ? implicitHeight : 0
    }

    Entry {
        shown: menu.song?.itemId !== Player.trackId
        text: qsTr("Play Next")
        icon.name: "media-playlist-append-next"
        onTriggered: menu.playNextRequested(menu.song)
    }
    Entry {
        shown: menu.song?.itemId !== Player.trackId
        text: qsTr("Add to Queue")
        icon.name: "media-playlist-append"
        onTriggered: menu.queueRequested(menu.song)
    }
    Entry {
        shown: menu.isSong || menu.isAlbum
        text: qsTr("Add to Playlist…")
        icon.name: "view-media-playlist"
        onTriggered: menu.playlistRequested(menu.song)
    }
    Entry {
        text: menu.inLibrary ? qsTr("Already in Your Library") : qsTr("Add to Library")
        icon.name: "list-add"
        enabled: !menu.inLibrary
        onTriggered: menu.libraryRequested(menu.song)
    }
    QQC2.MenuSeparator {
        visible: menu.isSong || menu.isAlbum
        height: visible ? implicitHeight : 0
    }
    Entry {
        shown: menu.isSong || menu.isAlbum
        text: qsTr("Go to Artist")
        icon.name: "view-media-artist"
        enabled: menu.song?.subtitle ?? false
        onTriggered: applicationWindow().openRelated(menu.song, "artists")
    }
    Entry {
        shown: menu.isSong
        text: qsTr("Go to Album")
        icon.name: "media-album-cover"
        enabled: menu.song?.album ?? false
        onTriggered: applicationWindow().openRelated(menu.song, "albums")
    }
}
