import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The title above the first few of the top songs.
RowLayout {
    id: root

    property bool canShowAll: false
    signal allRequested

    Layout.leftMargin: Kirigami.Units.largeSpacing
    Layout.rightMargin: Kirigami.Units.largeSpacing

    Kirigami.Heading {
        level: 2
        text: qsTr("Top Songs")
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
    QQC2.ToolButton {
        visible: root.canShowAll
        text: qsTr("Show All")
        icon.name: "go-next"
        onClicked: root.allRequested()
    }
}
