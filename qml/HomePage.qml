import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kadenza.app

// Apple's personal recommendations, in rows of covers.
Kirigami.ScrollablePage {
    id: page

    property var shelves: [] // { title, items }
    property bool loading: false
    property string error

    title: qsTr("Home")

    readonly property var refresh: load

    function load() {
        loading = true;
        Api.get("/v1/me/recommendations", { limit: 20 }, (data, error) => {
            if (!page) {
                return; // closed in the meantime
            }
            page.loading = false;
            page.error = error;
            page.shelves = toShelves(data.data ?? []);
        });
    }

    // A recommendation holds either covers or a group of further recommendations.
    function toShelves(recommendations) {
        return [].concat(...recommendations.map(recommendation => {
            const nested = recommendation.relationships?.recommendations?.data ?? [];
            return nested.length ? toShelves(nested) : toShelf(recommendation);
        }));
    }

    function toShelf(recommendation) {
        const supported = ["albums", "playlists", "stations", "library-albums", "library-playlists"];
        const items = (recommendation.relationships?.contents?.data ?? [])
            .filter(item => supported.includes(item.type) && item.attributes)
            .map(Format.item);
        const a = recommendation.attributes ?? {};
        const title = a.title?.stringForDisplay || a.reason?.stringForDisplay || qsTr("Recommended");
        return items.length ? [{ title: title, items: items }] : [];
    }

    Component.onCompleted: load()

    ListView {
        id: list
        spacing: Kirigami.Units.largeSpacing
        model: page.shelves

        delegate: CoverShelf {}

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: !page.loading && list.count === 0
            icon.name: page.error ? "dialog-error" : "go-home"
            text: page.error ? qsTr("Could not load your recommendations") : qsTr("No recommendations yet")
            explanation: page.error
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            visible: page.loading && list.count === 0
        }
    }
}
