import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// What is popular now: songs, and rows with albums and playlists.
Kirigami.ScrollablePage {
    id: page

    readonly property string chartsPath: "/v1/catalog/{{storefrontId}}/charts"
    property string path: "charts" // only to recognise this page
    property var shelves: []
    property bool loading: false
    property string error
    readonly property alias songs: songs
    readonly property int shownSongs: 10
    readonly property var refresh: load

    title: qsTr("Charts")

    function load() {
        loading = true;
        const params = { types: "songs,albums,playlists", with: "dailyGlobalTopCharts,cityCharts", limit: 25 };
        Api.get(chartsPath, params, (data, error) => {
            if (!page) {
                return; // closed in the meantime
            }
            page.loading = false;
            page.error = error;
            const results = data.results ?? {};
            songs.clear();
            songs.append((results.songs?.[0]?.data ?? []).map(Format.item));
            const charts = [].concat(...["albums", "playlists", "dailyGlobalTopCharts", "cityCharts"].map(name => results[name] ?? []));
            const shelves = charts.map(chart => ({
                title: chart.name || qsTr("Charts"),
                items: (chart.data ?? []).filter(item => item.attributes).map(Format.item)
            })).filter(shelf => shelf.items.length);
            // After the songs have taken their place, or the rows are made twice.
            Qt.callLater(() => {
                if (page) {
                    page.shelves = shelves;
                }
            });
        });
    }

    function play(index) {
        const found = [];
        for (let i = 0; i < songs.count; ++i) {
            if (songs.get(i).playable) {
                found.push(songs.get(i).itemId);
            }
        }
        Player.command("playSongs", {
            ids: found,
            startWith: Math.max(0, found.indexOf(songs.get(index).itemId)),
            source: { title: title, path: path, page: "ChartsPage.qml" }
        });
    }

    Component.onCompleted: load()

    ListModel { id: songs }

    ListView {
        id: list
        spacing: Kirigami.Units.largeSpacing
        model: page.shelves
        delegate: CoverShelf {}

        header: ColumnLayout {
            width: ListView.view.width
            visible: songs.count > 0
            spacing: 0
            onHeightChanged: Qt.callLater(list.positionViewAtBeginning) // as in ArtistPage.qml

            SongsHeading {
                canShowAll: songs.count > page.shownSongs
                onAllRequested: applicationWindow().openOnTop("TracksPage.qml", { title: qsTr("Top Songs"), path: page.chartsPath })
            }
            Repeater {
                model: songs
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
            visible: !page.loading && list.count === 0 && songs.count === 0
            icon.name: page.error ? "dialog-error" : "view-statistics"
            text: page.error ? qsTr("Could not load the charts") : qsTr("There are no charts for your country")
            explanation: page.error
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            visible: page.loading && list.count === 0
        }
    }
}
