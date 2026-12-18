import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kadenza.app

// The next songs, and the ones played before.
Kirigami.ScrollablePage {
    id: page

    property bool showHistory: false
    property var recent: [] // from Apple, so also from other devices and earlier sessions
    property bool loading: false
    property string error

    title: showHistory ? qsTr("History") : qsTr("Next Songs")

    readonly property var refresh: load

    function load() {
        if (!Player.authorized) {
            return;
        }
        loading = true;
        Api.get("/v1/me/recent/played/tracks", { types: "songs,library-songs", limit: 30 }, (data, error) => {
            if (!page) {
                return; // closed in the meantime
            }
            page.loading = false;
            page.error = error;
            page.recent = (data.data ?? []).map(Format.item);
            page.fillHistory();
        });
    }

    // Apple takes a while to report a song, so this session's own songs go first. A song can
    // have a different ID in the library and in the catalogue, hence the comparison by name.
    function fillHistory() {
        const seen = new Set();
        const songs = Queue.played.concat(recent).filter(song => {
            const key = JSON.stringify([song.name, song.subtitle]);
            return !seen.has(key) && seen.add(key);
        });
        history.clear();
        history.append(songs);
    }

    Component.onDestruction: Queue.cancelDrag()
    Component.onCompleted: {
        fillHistory();
        load();
    }

    Connections {
        target: Queue
        function onPlayedChanged() {
            page.fillHistory();
        }
    }

    header: QQC2.TabBar {
        currentIndex: page.showHistory ? 1 : 0
        QQC2.TabButton {
            text: qsTr("Next Songs")
            onClicked: page.showHistory = false
        }
        QQC2.TabButton {
            text: qsTr("History")
            onClicked: page.showHistory = true
        }
    }

    ListModel { id: history }

    ListView {
        id: list
        model: page.showHistory ? history : Queue.next
        delegate: page.showHistory ? playedSong : nextSong
        moveDisplaced: Transition {
            YAnimator {
                duration: Kirigami.Units.longDuration
                easing.type: Easing.InOutQuad
            }
        }

        Component {
            id: playedSong
            TrackDelegate {
                onClicked: Player.command("playNow", { id: itemId })
            }
        }
        Component {
            id: nextSong
            QueueDelegate {
                onClicked: Player.command("playNextAt", { index: index })
            }
        }

        Kirigami.PlaceholderMessage {
            readonly property bool failed: page.showHistory && page.error

            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: list.count === 0 && !(page.showHistory && page.loading)
            icon.name: failed ? "dialog-error" : page.showHistory ? "view-history" : "view-media-playlist"
            text: failed ? qsTr("Could not load your history") : page.showHistory ? qsTr("Nothing played yet") : qsTr("No next songs")
            explanation: failed ? page.error : ""
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            visible: page.showHistory && page.loading && list.count === 0
        }
    }
}
