import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// Radio stations: the personal one, the live ones, and all others per genre.
// As on the page of an artist, the parts are shown together so that nothing moves.
Kirigami.ScrollablePage {
    id: page

    readonly property string catalog: "/v1/catalog/{{storefrontId}}"
    property string path: "radio" // only to recognise this page
    property var personal: []
    property var live: []
    property var genres: []
    property int pending: 0
    property string error
    readonly property bool ready: pending === 0
    readonly property var shelves: [
        { title: qsTr("Your Station"), items: personal },
        { title: qsTr("Live Radio"), items: live }
    ].filter(shelf => shelf.items.length)
    readonly property var refresh: load

    title: qsTr("Radio")

    function request(path, params, callback) {
        ++pending;
        Api.get(path, params, (data, error) => {
            if (!page) {
                return; // closed in the meantime
            }
            page.error = page.error || error;
            callback((data.data ?? []).filter(item => item.attributes).map(Format.item));
            --page.pending;
        });
    }

    function load() {
        error = "";
        request(catalog + "/stations", { "filter[identity]": "personal" }, items => page.personal = items);
        request(catalog + "/stations", { "filter[featured]": "apple-music-live-radio" }, items => page.live = items);
        request(catalog + "/station-genres", {}, items => page.genres = items);
    }

    Component.onCompleted: load()

    ListView {
        id: list
        spacing: Kirigami.Units.largeSpacing
        model: page.ready ? page.shelves : []
        delegate: CoverShelf {}

        footer: ColumnLayout {
            width: ListView.view.width
            visible: page.ready && page.genres.length > 0
            spacing: Kirigami.Units.largeSpacing

            Kirigami.Heading {
                level: 2
                text: qsTr("Genres")
                Layout.leftMargin: Kirigami.Units.largeSpacing
            }
            Flow {
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.largeSpacing
                Layout.topMargin: 0
                Repeater {
                    model: page.genres
                    QQC2.Button {
                        required property var modelData
                        text: modelData.name
                        onClicked: applicationWindow().openOnTop("GridPage.qml", { title: modelData.name, path: modelData.href + "/stations" })
                    }
                }
            }
        }

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: page.ready && page.shelves.length + page.genres.length === 0
            icon.name: page.error ? "dialog-error" : "radio"
            text: page.error ? qsTr("Could not load the radio stations") : qsTr("There are no radio stations for your country")
            explanation: page.error
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            visible: !page.ready
        }
    }
}
