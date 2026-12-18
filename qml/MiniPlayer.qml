import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// A small window that replaces the main one. Drag it anywhere to move it.
Window {
    id: mini

    property bool pinned: String(ViewSettings.value("miniPlayerAbove", true)) !== "false"
    property string message

    signal restoreRequested

    function keepAbove() {
        Player.keepAbove(title, pinned);
    }

    function changeVolume(step) {
        Player.command("volume", { volume: Math.max(0, Math.min(1, Player.volume + step)) });
    }

    title: qsTr("Kadenza Mini Player")
    transientParent: null // or it would disappear together with the main window
    flags: Qt.Window | Qt.FramelessWindowHint
    width: Kirigami.Units.gridUnit * 21
    height: Kirigami.Units.gridUnit * 7
    minimumWidth: width
    maximumWidth: width
    minimumHeight: height
    maximumHeight: height
    color: Kirigami.Theme.backgroundColor

    onClosing: restoreRequested()
    Component.onCompleted: keepAbove()

    component Button: QQC2.ToolButton {
        display: QQC2.AbstractButton.IconOnly
        focusPolicy: Qt.TabFocus
        QQC2.ToolTip.text: text
        QQC2.ToolTip.visible: hovered
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    Connections {
        target: Player
        function onFailed(message) {
            mini.message = message;
            messageTimer.restart();
        }
    }
    Timer {
        id: messageTimer
        interval: 6000
        onTriggered: mini.message = ""
    }

    // The same keys as in the menu bar.
    Shortcut { sequence: "Ctrl+Shift+M"; onActivated: mini.restoreRequested() }
    Shortcut { sequence: "Ctrl+Space"; onActivated: Player.playPause() }
    Shortcut { sequence: "Ctrl+Left"; enabled: !Player.live; onActivated: Player.command("previous", {}) }
    Shortcut { sequence: "Ctrl+Right"; enabled: !Player.live; onActivated: Player.command("next", {}) }
    Shortcut { sequence: "Ctrl+Up"; onActivated: mini.changeVolume(0.05) }
    Shortcut { sequence: "Ctrl+Down"; onActivated: mini.changeVolume(-0.05) }
    Shortcut { sequences: [StandardKey.Quit]; onActivated: Qt.quit() }

    Item {
        anchors.fill: parent

        DragHandler {
            target: null
            onActiveChanged: if (active) mini.startSystemMove()
        }
        TapHandler { onDoubleTapped: mini.restoreRequested() }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                color: Kirigami.Theme.alternateBackgroundColor
                Layout.fillHeight: true
                Layout.preferredWidth: height
                Kirigami.Icon {
                    anchors.centerIn: parent
                    visible: cover.status !== Image.Ready
                    source: "media-album-cover"
                    width: Kirigami.Units.iconSizes.large
                    height: width
                }
                Image {
                    id: cover
                    anchors.fill: parent
                    source: Player.artwork
                    sourceSize: Qt.size(256, 256)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            ColumnLayout {
                spacing: 0
                Layout.margins: Kirigami.Units.smallSpacing
                Layout.leftMargin: Kirigami.Units.largeSpacing

                RowLayout {
                    spacing: 0
                    Marquee {
                        Layout.fillWidth: true
                        QQC2.Label {
                            text: Player.title || qsTr("Nothing is playing")
                            textFormat: Text.PlainText
                            font.bold: true
                        }
                    }
                    Button {
                        text: qsTr("Keep Above Other Windows")
                        icon.name: "window-pin"
                        checkable: true
                        checked: mini.pinned
                        onToggled: {
                            mini.pinned = checked;
                            ViewSettings.setValue("miniPlayerAbove", checked);
                            mini.keepAbove();
                        }
                    }
                    Button {
                        text: qsTr("Back to the Full Window")
                        icon.name: "window-restore-pip"
                        onClicked: mini.restoreRequested()
                    }
                }
                Marquee {
                    Layout.fillWidth: true
                    QQC2.Label {
                        text: mini.message || [Player.artist, Player.album].filter(Boolean).join(" · ")
                        textFormat: Text.PlainText
                        color: mini.message ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                        opacity: mini.message ? 1 : 0.7
                    }
                }
                Item { Layout.fillHeight: true }
                RowLayout {
                    spacing: 0
                    enabled: Player.trackId.length > 0
                    Button {
                        text: qsTr("Previous")
                        icon.name: "media-skip-backward"
                        enabled: !Player.live
                        onClicked: Player.command("previous", {})
                    }
                    Button {
                        text: Player.playing ? qsTr("Pause") : qsTr("Play")
                        icon.name: Player.playing ? "media-playback-pause" : "media-playback-start"
                        onClicked: Player.playPause()
                    }
                    Button {
                        text: qsTr("Next")
                        icon.name: "media-skip-forward"
                        enabled: !Player.live
                        onClicked: Player.command("next", {})
                    }
                    QQC2.Slider {
                        id: seekBar
                        Layout.fillWidth: true
                        focusPolicy: Qt.TabFocus
                        to: Math.max(1, Player.duration)
                        enabled: Player.duration > 0
                        Accessible.name: qsTr("Position")
                        onPressedChanged: if (!pressed) Player.seek(value)
                        onMoved: if (!pressed) Player.seek(value)
                        Binding on value {
                            value: Player.position
                            when: !seekBar.pressed
                            restoreMode: Binding.RestoreNone
                        }
                    }
                    QQC2.Label {
                        text: Player.live ? qsTr("Live") : Format.time(seekBar.pressed ? seekBar.value : Player.position)
                        font.features: { "tnum": 1 }
                        Layout.leftMargin: Kirigami.Units.smallSpacing
                    }
                }
            }
        }
    }

    Rectangle { // there is no window frame
        anchors.fill: parent
        color: "transparent"
        border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.25)
    }
}
