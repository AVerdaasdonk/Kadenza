import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kadenza.app

// The extra columns of a row in the details view.
Repeater {
    id: root

    property ColumnSet columns: null
    property var item: null // the row's model
    property real rowWidth

    model: columns?.shown ?? []

    Loader {
        id: cell

        required property var modelData // see ColumnSet.all
        readonly property string text: root.item?.[modelData.role] ?? ""
        readonly property bool isLink: Boolean(modelData.link && text) && /(songs|albums)$/.test(root.item.type)

        sourceComponent: isLink ? link : label
        opacity: 0.7
        Layout.preferredWidth: root.columns.widthOf(modelData, root.rowWidth)
        Layout.maximumWidth: Layout.preferredWidth

        Component {
            id: label
            QQC2.Label {
                text: cell.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                horizontalAlignment: cell.modelData.right ? Text.AlignRight : Text.AlignLeft
                font.features: { "tnum": 1 }
            }
        }
        Component {
            id: link
            RowLayout {
                LinkLabel {
                    text: cell.text
                    toolTip: cell.modelData.link === "albums" ? qsTr("Go to album") : qsTr("Go to artist")
                    focusPolicy: Qt.NoFocus // for the keyboard, the menu has the same
                    onClicked: applicationWindow().openRelated(root.item, cell.modelData.link)
                }
                Item {
                    Layout.fillWidth: true // a click next to the text is for the row
                }
            }
        }
    }
}
