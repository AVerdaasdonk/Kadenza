import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The cover of an album, playlist or radio station, or the picture of an artist.
QQC2.ItemDelegate {
    id: cell

    required property string itemId
    required property string type
    required property string name
    required property string subtitle
    required property string artwork
    required property string href

    text: name
    onClicked: applicationWindow().openItem(cell)
    Keys.onMenuPressed: menuTrigger.open(0, height)

    MenuTrigger {
        id: menuTrigger
        item: cell
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        Image {
            source: cell.artwork
            sourceSize: Qt.size(320, 320)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            Layout.fillWidth: true
            Layout.fillHeight: true
            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.huge
                height: width
                visible: parent.status !== Image.Ready
                source: cell.type === "stations" ? "radio" : cell.type.endsWith("artists") ? "view-media-artist" : "media-album-cover"
                opacity: 0.4
            }
        }
        QQC2.Label {
            text: cell.name
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        QQC2.Label {
            text: cell.subtitle
            elide: Text.ElideRight
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            Layout.fillWidth: true
        }
    }
}
