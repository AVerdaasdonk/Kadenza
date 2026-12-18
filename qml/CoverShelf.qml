import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// A titled row of covers.
ColumnLayout {
    id: shelf

    required property var modelData // { title, items }, with items as made by Format.item()
    readonly property alias covers: covers

    width: ListView.view.width
    spacing: 0

    RowLayout {
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Kirigami.Heading {
            level: 2
            text: shelf.modelData.title
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        QQC2.ToolButton {
            visible: covers.contentWidth > covers.width
            enabled: !covers.atXBeginning
            text: qsTr("Scroll back")
            display: QQC2.AbstractButton.IconOnly
            icon.name: "go-previous"
            onClicked: covers.scroll(-1)
        }
        QQC2.ToolButton {
            visible: covers.contentWidth > covers.width
            enabled: !covers.atXEnd
            text: qsTr("Scroll forward")
            display: QQC2.AbstractButton.IconOnly
            icon.name: "go-next"
            onClicked: covers.scroll(1)
        }
    }

    ListView {
        id: covers

        function scroll(direction) {
            const step = Math.max(1, Math.floor(width / cellWidth)) * cellWidth;
            const end = Math.max(0, contentWidth - width);
            animation.to = Math.max(0, Math.min(end, contentX + direction * step));
            animation.restart();
        }

        readonly property int cellWidth: Kirigami.Units.gridUnit * 10

        orientation: ListView.Horizontal
        clip: true
        model: shelf.modelData.items
        Layout.fillWidth: true
        Layout.preferredHeight: cellWidth + Kirigami.Units.gridUnit * 3

        NumberAnimation on contentX {
            id: animation
            running: false
            duration: Kirigami.Units.longDuration
            easing.type: Easing.InOutQuad
        }

        delegate: CoverDelegate {
            required property var modelData

            itemId: modelData.itemId
            type: modelData.type
            name: modelData.name
            subtitle: modelData.subtitle
            artwork: modelData.artwork
            href: modelData.href
            width: covers.cellWidth
            height: covers.height
        }
    }
}
