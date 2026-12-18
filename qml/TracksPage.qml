import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kadenza.app

// A list of songs: an album, a playlist, top songs or the whole library.
Kirigami.ScrollablePage {
    id: page

    required property string path
    readonly property alias list: list
    property bool shuffling: false
    // What the player bar leads back to; not for the list of all songs, where the album says more.
    readonly property var source: /\/(tracks|top-songs|charts)$/.test(path) ? { title: title, path: path } : null

    PagedList {
        id: list
        path: page.path
        limit: page.path.includes("/view/") ? 25 : 100 // Apple does not say how many are allowed there
    }

    readonly property alias viewAction: viewAction
    readonly property var refresh: list.refresh
    readonly property alias sortAction: sortAction
    readonly property ColumnSet columns: ColumnSet {
        settingsKey: "tracks"
        active: viewAction.mode === "details"
        narrow: page.width <= Kirigami.Units.gridUnit * 35
        all: [
            { title: qsTr("Artist"), role: "subtitle", share: 0.18, link: "artists" },
            { title: qsTr("Album"), role: "album", share: 0.18, link: "albums" },
            { title: qsTr("Disc"), role: "discNumber", share: 0.06, extra: true },
            { title: qsTr("Track"), role: "trackNumber", share: 0.07, extra: true },
            { title: qsTr("Year"), role: "year", share: 0.08 },
            { title: qsTr("Release Date"), role: "released", sortRole: "releaseDate", share: 0.13, extra: true },
            { title: qsTr("Genre"), role: "genre", share: 0.13 },
            { title: qsTr("Lyrics"), role: "lyrics", share: 0.07, extra: true },
            { title: qsTr("Explicit"), role: "explicit", share: 0.09, extra: true },
            { title: qsTr("Time"), role: "length", sortRole: "duration", share: 0.07, right: true }
        ]
    }

    header: Column {
        readonly property alias searchBar: searchBar
        readonly property alias details: details

        LibrarySearchBar {
            id: searchBar
            width: parent.width
            list: list
            placeholderText: qsTr("Search your songs")
        }
        DetailsHeader {
            id: details
            width: parent.width
            columns: page.columns
            view: view
            list: page.list.sortable ? page.list : null
            forSongs: true
        }
    }

    function play(index, before = 50) {
        const songs = list.items;
        const ids = [];
        let start = 0;
        // Not everything, to keep the queue manageable in a large library; a few earlier songs allow going back.
        for (let i = Math.max(0, index - before); i < Math.min(songs.count, index + 250); ++i) {
            const song = songs.get(i);
            if (i === index) {
                start = ids.length;
            }
            if (song.playable) {
                ids.push(song.itemId);
            }
        }
        Player.command("playSongs", { ids: ids, startWith: start, source: source });
    }

    function shuffle() {
        if (list.term || list.isChart) {
            // Only what was found, beginning with a random song.
            Player.command("shuffle", { on: true });
            play(Math.floor(Math.random() * list.items.count), 250);
            return;
        }
        shuffling = true;
        Api.shuffle(path, source, (data, error) => {
            if (page) {
                page.shuffling = false;
            }
            if (error) {
                Player.failed(error);
            }
        });
    }

    actions: [
        Kirigami.Action {
            text: qsTr("Play")
            icon.name: "media-playback-start"
            enabled: list.items.count > 0
            onTriggered: page.play(0)
        },
        Kirigami.Action {
            text: qsTr("Shuffle")
            icon.name: "media-playlist-shuffle"
            enabled: list.items.count > 0 && !page.shuffling
            onTriggered: page.shuffle()
        },
        SortAction {
            id: sortAction
            list: page.list
            roles: ["name", "subtitle", "album", "year", "duration"]
        },
        ViewAction {
            id: viewAction
            onColumnsRequested: page.header.details.openMenu()
            settingsKey: "tracks"
            hasGrid: false
        }
    ]

    Connections {
        target: Api
        function onSongAdded(playlistHref, song) {
            if (page.path === playlistHref + "/tracks") {
                list.add(song, false);
            }
        }
    }

    ListView {
        id: view
        reuseItems: true
        model: list.items
        delegate: TrackDelegate {
            columns: page.columns
            onClicked: page.play(index)
        }
        onAtYEndChanged: if (atYEnd && count > 0) list.more()

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: !list.loading && view.count === 0
            icon.name: list.error ? "dialog-error" : list.term ? "search" : "view-media-track"
            text: list.error ? qsTr("Could not load songs") : list.term ? qsTr("Nothing found") : qsTr("No songs")
            explanation: list.error
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            visible: page.shuffling || (list.loading && view.count === 0)
        }
    }
}
