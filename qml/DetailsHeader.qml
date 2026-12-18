import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// Column titles, lined up with the rows of RowDelegate and TrackDelegate. A click sorts, dragging a
// divider changes the widths, and a right click offers other columns.
QQC2.ToolBar {
    id: root

    required property ColumnSet columns
    readonly property alias menu: menu
    property PagedList list: null // to be sorted by a click, if any
    property Item view // the list below, which can be narrower because of its scroll bar
    property bool forSongs: false

    implicitWidth: 0 // the page decides; the padding below depends on the width
    // Only as high as the text: a toolbar is normally high enough for buttons.
    implicitHeight: contentHeight + topPadding + bottomPadding
    visible: columns.active
    height: visible ? implicitHeight : 0
    leftPadding: Kirigami.Units.largeSpacing
    rightPadding: Math.max(0, width - (view?.width ?? width)) + Kirigami.Units.largeSpacing

    function openMenu() {
        menu.popup(root, Kirigami.Units.largeSpacing, height);
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: eventPoint => menu.popup(root, eventPoint.position.x, eventPoint.position.y)
    }

    QQC2.Menu {
        id: menu

        Instantiator {
            model: root.columns.all
            delegate: QQC2.MenuItem {
                required property var modelData
                text: modelData.title
                checkable: true
                checked: root.columns.chosen.includes(modelData.role)
                onTriggered: {
                    root.columns.toggle(modelData.role);
                    checked = Qt.binding(() => root.columns.chosen.includes(modelData.role)); // a click replaces the binding
                }
            }
            onObjectAdded: (index, object) => menu.insertItem(index, object)
            onObjectRemoved: (index, object) => menu.removeItem(object)
        }
        QQC2.MenuSeparator {}
        QQC2.MenuItem {
            text: qsTr("Reset Columns")
            icon.name: "edit-undo"
            onTriggered: root.columns.reset()
        }
    }

    component Title: QQC2.Label {
        property string role
        property string title

        text: title + (root.list?.sortRole === role ? (root.list.descending ? " ▼" : " ▲") : "")
        textFormat: Text.PlainText
        opacity: 0.7
        elide: Text.ElideRight
        Accessible.role: Accessible.ColumnHeader
        TapHandler {
            enabled: root.list
            onTapped: root.list.toggleSort(role)
        }
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing
        Item {
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
        }
        Title {
            role: "name"
            title: root.forSongs ? qsTr("Title") : qsTr("Name")
            Layout.fillWidth: true
        }
        Repeater {
            model: root.columns.shown
            Title {
                id: column
                required property var modelData
                required property int index
                role: modelData.sortRole ?? modelData.role
                title: modelData.title
                horizontalAlignment: modelData.right ? Text.AlignRight : Text.AlignLeft
                Layout.preferredWidth: root.columns.widthOf(modelData, root.view?.width ?? 0) // as in DetailColumns
                Layout.maximumWidth: Layout.preferredWidth

                MouseArea {
                    id: divider

                    property real pressX
                    property var start: []

                    objectName: "divider"
                    enabled: !root.columns.narrow
                    visible: enabled
                    x: -width / 2 - Kirigami.Units.largeSpacing / 2
                    width: Kirigami.Units.largeSpacing * 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    height: root.height
                    cursorShape: Qt.SplitHCursor
                    preventStealing: true
                    onPressed: mouse => {
                        pressX = mapToItem(root, mouse.x, 0).x;
                        start = root.columns.shown.map(column => root.columns.share(column));
                    }
                    onPositionChanged: mouse => root.columns.moveDivider(column.index,
                        (mapToItem(root, mouse.x, 0).x - pressX) / root.view.width, start,
                        Kirigami.Units.gridUnit * 2 / root.view.width)
                    onReleased: root.columns.save()

                    Kirigami.Separator {
                        anchors.centerIn: parent
                        height: Kirigami.Units.gridUnit
                    }
                }
            }
        }
        Item {
            visible: root.forSongs
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
        }
    }
}
