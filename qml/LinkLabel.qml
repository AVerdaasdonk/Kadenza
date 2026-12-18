import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Text that leads to a page. Looks like a plain label until it is pointed at or focused.
QQC2.AbstractButton {
    id: root

    property string toolTip

    padding: 0
    hoverEnabled: true
    Layout.fillWidth: true
    Layout.maximumWidth: Math.ceil(implicitWidth)
    Accessible.description: toolTip

    QQC2.ToolTip.text: toolTip
    QQC2.ToolTip.visible: hovered && toolTip
    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

    HoverHandler { cursorShape: Qt.PointingHandCursor }

    contentItem: QQC2.Label {
        text: root.text
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.bold: root.font.bold
        font.underline: root.hovered || root.visualFocus
    }
}
