import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

QQC2.ToolBar {
    id: root

    readonly property bool wide: width > Kirigami.Units.gridUnit * 40

    property bool queueOpen: false
    signal queueRequested
    signal miniPlayerRequested
    signal songMenuRequested(var song, Item button)
    signal pageRequested(string page, var properties)

    function openSource() {
        if (Queue.source) {
            pageRequested(Queue.source.page ?? "TracksPage.qml", { title: Queue.source.title, path: Queue.source.path });
        } else {
            openRelated("albums");
        }
    }

    // Opens the album or artist ("albums" or "artists") of the current song.
    function openRelated(kind) {
        applicationWindow().openRelated({
            itemId: Player.trackId, type: "songs", subtitle: Player.artist, album: Player.album
        }, kind);
    }

    position: QQC2.ToolBar.Footer

    component Button: QQC2.ToolButton {
        display: QQC2.AbstractButton.IconOnly
        QQC2.ToolTip.text: text
        QQC2.ToolTip.visible: hovered
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: Player.previewOnly
            type: Kirigami.MessageType.Warning
            text: Player.authorized ? qsTr("Apple is only providing a preview of this song.") : qsTr("This is a preview. Sign in to play full songs.")
        }

        RowLayout {
            spacing: Kirigami.Units.largeSpacing

            Image {
                source: Player.artwork
                sourceSize: Qt.size(128, 128)
                asynchronous: true
                visible: root.width > Kirigami.Units.gridUnit * 25 // the title matters more
                Layout.preferredWidth: Kirigami.Units.gridUnit * 3
                Layout.preferredHeight: Kirigami.Units.gridUnit * 3
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.openSource() } // the title does the same for the keyboard
            }
            Item {
                implicitWidth: songRow.implicitWidth
                implicitHeight: songRow.implicitHeight
                Layout.fillWidth: true
                Layout.minimumWidth: Math.min(implicitWidth, Kirigami.Units.gridUnit * (root.wide ? 7 : 5))
                Layout.maximumWidth: root.wide ? Math.min(Math.ceil(implicitWidth), Kirigami.Units.gridUnit * 18) : -1

                // Only as wide as needed, so that the button stays next to the title.
                RowLayout {
                    id: songRow
                    width: Math.min(parent.width, Math.ceil(implicitWidth))
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Kirigami.Units.smallSpacing

                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        Layout.maximumWidth: Math.ceil(implicitWidth)
                        LinkLabel {
                            text: Player.title
                            font.bold: true
                            toolTip: qsTr("Go to “%1”").arg(Queue.source?.title ?? Player.album)
                            onClicked: root.openSource()
                        }
                        RowLayout {
                            spacing: Kirigami.Units.smallSpacing
                            opacity: 0.7
                            Layout.fillWidth: true
                            Layout.maximumWidth: Math.ceil(implicitWidth)
                            LinkLabel {
                                text: Player.artist
                                toolTip: qsTr("Go to artist")
                                onClicked: root.openRelated("artists")
                            }
                            QQC2.Label {
                                visible: albumLink.visible
                                text: "·"
                            }
                            LinkLabel {
                                id: albumLink
                                visible: root.wide && text
                                text: Player.album
                                toolTip: qsTr("Go to album")
                                onClicked: root.openRelated("albums")
                            }
                        }
                    }
                    Button {
                        id: addButton
                        visible: Player.authorized
                        text: qsTr("Add…")
                        icon.name: "list-add"
                        onClicked: root.songMenuRequested({
                            itemId: Player.trackId, type: Player.trackId.startsWith("i.") ? "library-songs" : "songs",
                            href: "", name: Player.title, subtitle: Player.artist, album: Player.album,
                            artwork: Player.artwork, duration: Player.duration, playable: true
                        }, addButton)
                    }
                }
            }
            Button {
                text: qsTr("Previous")
                icon.name: "media-skip-backward"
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
                onClicked: Player.command("next", {})
            }

            QQC2.Label {
                visible: root.wide
                text: Format.time(seekBar.pressed ? seekBar.value : Player.position)
                font.features: { "tnum": 1 }
            }
            QQC2.Slider {
                id: seekBar
                visible: root.wide
                Layout.fillWidth: true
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
                visible: root.wide
                text: Format.time(Player.duration)
                font.features: { "tnum": 1 }
            }

            Button {
                text: qsTr("Shuffle")
                icon.name: "media-playlist-shuffle"
                checked: Player.shuffle
                onClicked: Player.command("shuffle", { on: !Player.shuffle })
            }
            Button {
                visible: root.wide
                text: qsTr("Repeat")
                icon.name: Player.repeat === 1 ? "media-repeat-single" : "media-repeat-all"
                checked: Player.repeat !== 0
                // off -> all -> one -> off
                onClicked: Player.command("repeat", { mode: (Player.repeat + 2) % 3 })
            }
            Kirigami.Icon {
                visible: root.wide
                source: "audio-volume-high"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            QQC2.Slider {
                visible: root.wide
                Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                value: Player.volume
                Accessible.name: qsTr("Volume")
                onMoved: Player.command("volume", { volume: value })
            }
            Button {
                text: qsTr("Next Songs")
                icon.name: "view-media-playlist"
                checked: root.queueOpen
                onClicked: root.queueRequested()
            }
            Button {
                visible: root.wide
                text: qsTr("Mini Player")
                icon.name: "window-minimize-pip"
                onClicked: root.miniPlayerRequested()
            }
        }
    }
}
