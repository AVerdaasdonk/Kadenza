import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kadenza.app

// Albums, playlists, artists or radio stations, as covers or as rows.
Kirigami.ScrollablePage {
    id: page

    required property string path
    readonly property alias list: list

    // Tall windows can show more than one batch.
    function fill() {
        if (grid.contentHeight < grid.height) {
            list.more();
        }
    }

    PagedList {
        id: list
        path: page.path
        onLoaded: Qt.callLater(page.fill)
    }

    readonly property string mode: viewAction.mode
    readonly property alias viewAction: viewAction
    readonly property var refresh: list.refresh
    readonly property alias sortAction: sortAction
    readonly property ColumnSet columns: ColumnSet {
        settingsKey: page.path.split("/").pop()
        active: page.mode === "details"
        narrow: page.width <= Kirigami.Units.gridUnit * 35
        all: page.listsPlaylists ? [
            { title: qsTr("Description"), role: "description", share: 0.25, extra: true },
            { title: qsTr("Added"), role: "added", share: 0.16 },
            { title: qsTr("Changed"), role: "modified", share: 0.16 },
            { title: qsTr("Can Be Changed"), role: "editable", share: 0.14, extra: true }
        ] : [
            { title: qsTr("Artist"), role: "subtitle", share: 0.22, link: "artists" },
            { title: qsTr("Genre"), role: "genre", share: 0.13, extra: true },
            { title: qsTr("Year"), role: "year", share: 0.08 },
            { title: qsTr("Release Date"), role: "released", sortRole: "releaseDate", share: 0.13, extra: true },
            { title: qsTr("Songs"), role: "trackCount", share: 0.08 },
            { title: qsTr("Added"), role: "added", share: 0.13 }
        ]
    }

    header: Column {
        readonly property alias searchBar: searchBar
        readonly property alias details: details

        LibrarySearchBar {
            id: searchBar
            width: parent.width
            list: list
            placeholderText: page.listsPlaylists ? qsTr("Search your playlists") : page.path.endsWith("artists") ? qsTr("Search your artists") : qsTr("Search your albums")
        }
        DetailsHeader {
            id: details
            width: parent.width
            columns: page.columns
            view: grid
            list: page.list.sortable ? page.list : null
        }
    }

    readonly property bool listsPlaylists: path === "/v1/me/library/playlists"

    actions: [
        Kirigami.Action {
            visible: page.listsPlaylists
            text: qsTr("New Playlist…")
            icon.name: "list-add"
            onTriggered: applicationWindow().editPlaylists(null)
        },
        SortAction {
            id: sortAction
            list: page.list
            roles: page.listsPlaylists ? ["name", "added", "modified"]
                : ["name", "subtitle", "year", "trackCount", "added"]
        },
        ViewAction {
            id: viewAction
            onColumnsRequested: page.header.details.openMenu()
            settingsKey: page.path.split("/").pop()
            hasDetails: !/\/(artists|stations)$/.test(page.path)
        }
    ]

    Connections {
        target: Api
        enabled: page.listsPlaylists
        function onPlaylistCreated(playlist) {
            list.add(playlist, true);
        }
    }

    GridView {
        id: grid
        readonly property int coversPerRow: Math.max(2, Math.floor(width / (Kirigami.Units.gridUnit * 11)))
        cellWidth: page.mode === "grid" ? Math.floor(width / coversPerRow) : width
        cellHeight: page.mode === "grid" ? cellWidth + Kirigami.Units.gridUnit * 3
            : (page.mode === "list" ? Kirigami.Units.iconSizes.large : Kirigami.Units.iconSizes.medium) + Kirigami.Units.largeSpacing * 2
        onCellHeightChanged: Qt.callLater(page.fill)
        reuseItems: true
        model: list.items
        onAtYEndChanged: if (atYEnd && count > 0) list.more()

        delegate: page.mode === "grid" ? coverDelegate : rowDelegate

        Component {
            id: coverDelegate
            CoverDelegate {
                width: GridView.view.cellWidth
                height: GridView.view.cellHeight
                highlighted: activeFocus && GridView.isCurrentItem
            }
        }
        Component {
            id: rowDelegate
            RowDelegate {
                width: GridView.view.cellWidth
                height: GridView.view.cellHeight
                highlighted: activeFocus && GridView.isCurrentItem
                columns: page.columns
            }
        }

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: !list.loading && grid.count === 0
            icon.name: list.error ? "dialog-error" : list.term ? "search" : "media-album-cover"
            text: list.error ? qsTr("Could not load this list") : list.term ? qsTr("Nothing found") : qsTr("Nothing here yet")
            explanation: list.error
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            visible: list.loading && grid.count === 0
        }
    }
}
