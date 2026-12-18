import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// An album, playlist or artist as a row: with a second line, or with columns for the details view.
QQC2.ItemDelegate {
    id: root

    required property var model
    required property string itemId
    required property string type
    required property string name
    required property string subtitle
    required property string artwork
    required property string href
    property ColumnSet columns: null
    readonly property bool detailed: columns?.active ?? false

    text: name
    leftPadding: Kirigami.Units.largeSpacing
    rightPadding: Kirigami.Units.largeSpacing
    onClicked: applicationWindow().openItem(root)
    Keys.onMenuPressed: menuTrigger.open(0, height)

    MenuTrigger {
        id: menuTrigger
        item: root
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing
        Kirigami.Icon {
            source: root.artwork || (root.type.endsWith("artists") ? "view-media-artist" : "media-album-cover")
            fallback: "media-album-cover"
            // Never higher than the row, whatever the font size.
            Layout.preferredWidth: Math.min(root.availableHeight, root.detailed ? Kirigami.Units.iconSizes.medium : Kirigami.Units.iconSizes.large)
            Layout.preferredHeight: Layout.preferredWidth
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
                visible: !root.detailed && text
                text: root.subtitle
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
    }
}
