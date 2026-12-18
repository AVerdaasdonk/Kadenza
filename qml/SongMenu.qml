import QtQuick.Controls as QQC2
import org.kadenza.app

// What can be done with a song: add it somewhere, or go to its artist or album.
QQC2.Menu {
    id: menu

    property var song: null // as made by Format.item()
    readonly property bool inLibrary: song?.type === "library-songs"

    signal playlistRequested(var song)
    signal libraryRequested(var song)

    margins: 0 // stay inside the window

    QQC2.MenuItem {
        text: qsTr("Add to Playlist…")
        icon.name: "view-media-playlist"
        onTriggered: menu.playlistRequested(menu.song)
    }
    QQC2.MenuItem {
        text: menu.inLibrary ? qsTr("Already in Your Library") : qsTr("Add to Library")
        icon.name: "list-add"
        enabled: !menu.inLibrary
        onTriggered: menu.libraryRequested(menu.song)
    }
    QQC2.MenuSeparator {}
    QQC2.MenuItem {
        text: qsTr("Go to Artist")
        icon.name: "view-media-artist"
        enabled: menu.song?.subtitle ?? false
        onTriggered: applicationWindow().openRelated(menu.song, "artists")
    }
    QQC2.MenuItem {
        text: qsTr("Go to Album")
        icon.name: "media-album-cover"
        enabled: menu.song?.album ?? false
        onTriggered: applicationWindow().openRelated(menu.song, "albums")
    }
}
