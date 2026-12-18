import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kadenza.app

Kirigami.ScrollablePage {
    id: page

    readonly property var types: ["songs", "artists", "albums", "playlists", "stations"]
    property string type: "songs"
    property var found: ({}) // per type: { items, next }
    property int generation: 0
    property bool loading: false
    property string error

    title: qsTr("Search")

    property string term

    function refresh() {
        search(term);
    }

    function search(term) {
        page.term = term;
        ++generation;
        error = "";
        found = {};
        loading = false;
        show();
        if (term) {
            request("/v1/catalog/{{storefrontId}}/search", { term: term, types: types.join(), limit: 25 }, types);
        }
    }

    function loadMore() {
        const next = found[type]?.next;
        if (!loading && next) {
            request(next, { limit: 25 }, [type]);
        }
    }

    function request(path, params, types) {
        const current = generation; // to ignore answers to superseded searches
        loading = true;
        Api.get(path, params, (data, error) => {
            if (!page || current !== page.generation) {
                return;
            }
            page.loading = false;
            page.error = error;
            if (error) {
                return;
            }
            for (const type of types) {
                const result = data.results?.[type];
                const items = (result?.data ?? []).map(Format.item);
                const earlier = page.found[type]?.items ?? [];
                page.found = Object.assign({}, page.found, { [type]: { items: earlier.concat(items), next: result?.next ?? "" } });
                if (type === page.type) {
                    results.append(items);
                }
            }
        });
    }

    function show() {
        results.clear();
        results.append(found[type]?.items ?? []);
    }

    function openItem(item) {
        if (item.type === "songs") {
            Player.command("playSongs", { ids: [item.itemId], startWith: 0 });
        } else {
            applicationWindow().openItem(item);
        }
    }

    onTypeChanged: show()

    header: QQC2.TabBar {
        currentIndex: page.types.indexOf(page.type)
        Repeater {
            model: [qsTr("Songs"), qsTr("Artists"), qsTr("Albums"), qsTr("Playlists"), qsTr("Stations")]
            QQC2.TabButton {
                required property string modelData
                required property int index
                text: modelData
                onClicked: page.type = page.types[index]
            }
        }
    }

    titleDelegate: DelayedSearchField {
        placeholderText: qsTr("Search Apple Music")
        focus: true
        onSearched: term => page.search(term)
        Component.onCompleted: forceActiveFocus()
    }

    ListView {
        id: list
        reuseItems: true
        model: ListModel { id: results }
        delegate: TrackDelegate {
            enabled: type !== "songs" || playable
            placeholderIcon: ({
                artists: "view-media-artist",
                albums: "media-album-cover",
                playlists: "view-media-playlist",
                stations: "radio"
            })[type] ?? "view-media-track"
            onClicked: page.openItem(this)
        }
        onAtYEndChanged: if (atYEnd && count > 0) page.loadMore()

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: !page.loading && list.count === 0
            icon.name: page.error ? "dialog-error" : "search"
            text: page.error ? qsTr("Search failed") : page.found[page.type] ? qsTr("Nothing found") : qsTr("Search Apple Music")
            explanation: page.error
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            visible: page.loading && list.count === 0
        }
    }
}
