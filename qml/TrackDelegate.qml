import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// A song, or an artist, album or playlist among search results.
QQC2.ItemDelegate {
    id: root

    required property var model
    required property int index
    required property string itemId
    required property string type
    required property string href
    required property string name
    required property string subtitle
    required property string album
    required property string artwork
    required property double duration
    required property bool playable

    property ColumnSet columns: null // for the details view
    readonly property bool detailed: columns?.active ?? false
    property Component handle: null // to drag it by
    property bool removable: false
    signal removeRequested
    property string placeholderIcon: "view-media-track"
    readonly property bool current: Player.trackId === itemId

    readonly property bool hasMenu: Player.authorized && /(songs|albums|playlists)$/.test(type)

    function openMenu(item, x, y) {
        if (hasMenu) {
            applicationWindow().showSongMenu({
                itemId: itemId, type: type, href: href, name: name, subtitle: subtitle,
                album: album, artwork: artwork, duration: duration, playable: playable
            }, item, x, y);
        }
    }

    Keys.onMenuPressed: openMenu(root, 0, height)
    Keys.onDeletePressed: if (removable) removeRequested()

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: eventPoint => root.openMenu(root, eventPoint.position.x, eventPoint.position.y)
    }

    width: ListView.view?.width ?? implicitWidth
    enabled: playable
    leftPadding: Kirigami.Units.largeSpacing
    rightPadding: Kirigami.Units.largeSpacing
    highlighted: current

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing
        Loader {
            visible: active
            active: root.handle !== null
            sourceComponent: root.handle
        }
        Kirigami.Icon {
            source: root.current ? "media-playback-playing" : root.artwork || root.placeholderIcon
            fallback: "media-playback-start"
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
        }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            QQC2.Label {
                text: root.name
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            QQC2.Label {
                visible: !root.detailed
                text: [root.subtitle, root.album].filter(Boolean).join(" · ")
                elide: Text.ElideRight
                opacity: 0.7
                font: Kirigami.Theme.smallFont
                Layout.fillWidth: true
            }
        }
        DetailColumns {
            columns: root.columns
            item: root.model
            rowWidth: root.width
        }
        QQC2.Label {
            visible: root.duration > 0 && !root.detailed
            text: Format.time(root.duration)
            opacity: 0.7
            font.features: { "tnum": 1 }
        }
        QQC2.ToolButton {
            id: addButton
            visible: root.hasMenu && root.type.endsWith("songs")
            text: qsTr("Add…")
            display: QQC2.AbstractButton.IconOnly
            icon.name: "list-add"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: root.openMenu(addButton, 0, height)
        }
        QQC2.ToolButton {
            visible: root.removable
            text: qsTr("Remove from Queue")
            display: QQC2.AbstractButton.IconOnly
            icon.name: "list-remove"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
            QQC2.ToolTip.text: text
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: root.removeRequested()
        }
    }
}
