import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// An artist: top songs, albums and similar artists. Artists of the library lead to their
// page in the catalogue, with the albums from the library on top.
// The parts come from several requests, but are shown together so that nothing moves.
Kirigami.ScrollablePage {
    id: page

    required property string path
    property var libraryShelves: []
    property var catalogShelves: []
    property string picture
    property string genres
    property string catalogPath
    property int pending: 0
    readonly property bool ready: pending === 0
    property string error
    readonly property bool empty: topSongs.count + libraryShelves.length + catalogShelves.length === 0
    readonly property alias topSongs: topSongs
    readonly property int shownSongs: 10

    readonly property var views: [
        ["latest-release", qsTr("Latest Release")],
        ["full-albums", qsTr("Albums")],
        ["singles", qsTr("Singles & EPs")],
        ["live-albums", qsTr("Live Albums")],
        ["compilation-albums", qsTr("Compilations")],
        ["appears-on-albums", qsTr("Appears On")],
        ["featured-playlists", qsTr("Playlists")],
        ["similar-artists", qsTr("Similar Artists")]
    ]

    function request(path, params, callback) {
        ++pending;
        Api.get(path, params, (data, error) => {
            if (!page) {
                return; // closed in the meantime
            }
            page.error = page.error || error;
            if (!error) {
                callback(data); // can start another request, so only count this one as done afterwards
            }
            --page.pending;
        });
    }

    function shelf(title, resources) {
        const items = (resources ?? []).filter(item => item.attributes).map(Format.item);
        return items.length ? [{ title: title, items: items }] : [];
    }

    function refresh() {
        libraryShelves = [];
        catalogShelves = [];
        topSongs.clear();
        error = "";
        load();
    }

    function load() {
        if (!path.startsWith("/v1/me/library/")) {
            loadCatalog(path);
            return;
        }
        request(path + "/albums", { limit: 100 }, data => {
            page.libraryShelves = shelf(qsTr("In Your Library"), data.data);
        });
        request(path, { include: "catalog" }, data => {
            const artist = data.data?.[0]?.relationships?.catalog?.data?.[0];
            if (artist?.href) {
                loadCatalog(artist.href);
            }
        });
    }

    function loadCatalog(path) {
        catalogPath = path;
        request(path, { views: ["top-songs"].concat(views.map(view => view[0])).join() }, data => {
            const artist = data.data?.[0];
            const found = artist?.views ?? {};
            page.picture = Format.artwork(artist?.attributes?.artwork, 320);
            page.genres = (artist?.attributes?.genreNames ?? []).join(", ");
            topSongs.append((found["top-songs"]?.data ?? []).map(Format.item));
            page.catalogShelves = [].concat(...views.map(([name, title]) =>
                shelf(found[name]?.attributes?.title || title, found[name]?.data)));
        });
    }

    function play(index) {
        const songs = [];
        for (let i = 0; i < topSongs.count; ++i) {
            songs.push(topSongs.get(i));
        }
        const id = songs[index].itemId;
        const ids = songs.filter(song => song.playable).map(song => song.itemId);
        Player.command("playSongs", {
            ids: ids,
            startWith: Math.max(0, ids.indexOf(id)),
            source: { title: title, path: path, page: "ArtistPage.qml" }
        });
    }

    actions: [
        Kirigami.Action {
            text: qsTr("Play")
            icon.name: "media-playback-start"
            enabled: topSongs.count > 0
            onTriggered: page.play(0)
        },
        Kirigami.Action {
            text: qsTr("Shuffle")
            icon.name: "media-playlist-shuffle"
            enabled: topSongs.count > 0
            onTriggered: {
                Player.command("shuffle", { on: true });
                page.play(Math.floor(Math.random() * topSongs.count));
            }
        }
    ]

    Component.onCompleted: load()

    ListModel { id: topSongs }

    ListView {
        id: list
        spacing: Kirigami.Units.largeSpacing
        model: page.ready ? page.libraryShelves.concat(page.catalogShelves) : []
        delegate: CoverShelf {}

        header: ColumnLayout {
            width: ListView.view.width
            visible: page.ready && !page.empty
            spacing: 0
            // The header can get its height after the shelves; without this it would end up out of sight.
            onHeightChanged: Qt.callLater(list.positionViewAtBeginning)

            RowLayout {
                visible: page.picture || page.genres
                spacing: Kirigami.Units.largeSpacing
                Layout.margins: Kirigami.Units.largeSpacing
                Image {
                    visible: page.picture
                    source: page.picture
                    sourceSize: Qt.size(320, 320)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 8
                }
                ColumnLayout {
                    Kirigami.Heading {
                        text: page.title
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    QQC2.Label {
                        text: page.genres
                        opacity: 0.7
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }
            SongsHeading {
                visible: topSongs.count > 0
                canShowAll: topSongs.count >= page.shownSongs
                onAllRequested: applicationWindow().openOnTop("TracksPage.qml", {
                    title: qsTr("Top Songs by %1").arg(page.title),
                    path: page.catalogPath + "/view/top-songs"
                })
            }
            Repeater {
                model: topSongs
                TrackDelegate {
                    visible: index < page.shownSongs
                    Layout.fillWidth: true
                    onClicked: page.play(index)
                }
            }
        }

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: page.empty && page.ready
            icon.name: page.error ? "dialog-error" : "view-media-artist"
            text: page.error ? qsTr("Could not load this artist") : qsTr("Nothing here yet")
            explanation: page.error
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            visible: !page.ready
        }
    }
}
