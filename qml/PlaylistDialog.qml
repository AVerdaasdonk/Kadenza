import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kadenza.app

// Creates a playlist or, when there is a song or album, adds that to a new or existing one.
// Apple has no public way to remove, move or rename, so that can't be offered.
Kirigami.Dialog {
    id: dialog

    property var song: null // as made by Format.item()
    property bool loading: false
    property bool saving: false
    property string error
    readonly property alias nameField: nameField
    readonly property alias list: list

    signal done(string message)

    title: song ? qsTr("Add “%1” to Playlist").arg(song.name) : qsTr("New Playlist")
    preferredWidth: Kirigami.Units.gridUnit * 24
    padding: Kirigami.Units.largeSpacing
    standardButtons: Kirigami.Dialog.NoButton

    function load(path) {
        loading = true;
        Api.get(path, { limit: 100 }, (data, error) => {
            if (!dialog) {
                return; // closed in the meantime
            }
            dialog.error = error;
            playlists.append(Api.withoutNewPlaylists(
                (data.data ?? []).filter(playlist => playlist.attributes?.canEdit).map(Format.item)));
            if (data.next && !error) {
                load(data.next);
            } else {
                loading = false;
            }
        });
    }

    // Apple only takes songs, so an album has to be looked up. Does not call back on failure.
    function withSongs(callback) {
        if (!song || song.type.endsWith("songs")) {
            callback(song ? [song] : []);
            return;
        }
        saving = true;
        error = "";
        Api.getAll(song.href + "/tracks", {}, (found, error) => {
            if (!dialog) {
                return;
            }
            const songs = found.filter(item => item.type.endsWith("songs") && item.attributes?.playParams).map(Format.item);
            dialog.saving = false;
            dialog.error = error || (songs.length ? "" : qsTr("There are no playable songs in “%1”.").arg(song.name));
            if (!dialog.error) {
                callback(songs);
            }
        });
    }

    function reference(songs) {
        return { data: songs.map(song => ({ id: song.itemId, type: song.type })) };
    }

    function create() {
        const name = nameField.text.trim();
        if (!name || saving) {
            return;
        }
        withSongs(songs => {
            const body = { attributes: { name: name } };
            if (songs.length) {
                body.relationships = { tracks: reference(songs) };
            }
            save("/v1/me/library/playlists", body, qsTr("Created the playlist “%1”.").arg(name), data => {
                if (data.data?.[0]) {
                    Api.playlistCreated(Format.item(data.data[0]));
                }
            });
        });
    }

    function add(href, name) {
        withSongs(songs => save(href + "/tracks", reference(songs), qsTr("Added to “%1”.").arg(name),
            () => songs.forEach(song => Api.songAdded(href, song))));
    }

    function save(path, body, message, succeeded) {
        saving = true;
        error = "";
        Api.post(path, body, (data, error) => {
            if (!error) {
                succeeded(data);
            }
            if (!dialog) {
                return;
            }
            dialog.saving = false;
            dialog.error = error;
            if (!error) {
                dialog.done(message);
                dialog.close();
            }
        });
    }

    onOpened: nameField.forceActiveFocus()
    Component.onCompleted: {
        if (song) {
            playlists.append(Api.newPlaylists);
            load("/v1/me/library/playlists");
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: dialog.error
            type: Kirigami.MessageType.Error
            text: dialog.error
        }
        RowLayout {
            enabled: !dialog.saving
            QQC2.TextField {
                id: nameField
                placeholderText: qsTr("Name of the new playlist")
                Accessible.name: placeholderText
                onAccepted: dialog.create()
                Layout.fillWidth: true
            }
            QQC2.Button {
                text: qsTr("Create")
                icon.name: "list-add"
                enabled: nameField.text.trim()
                onClicked: dialog.create()
            }
        }
        QQC2.ScrollView {
            visible: dialog.song
            enabled: !dialog.saving
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 16

            ListView {
                id: list
                clip: true
                model: ListModel { id: playlists }
                delegate: QQC2.ItemDelegate {
                    required property string name
                    required property string href
                    width: ListView.view.width
                    text: name
                    icon.name: "view-media-playlist"
                    onClicked: dialog.add(href, name)
                }

                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.gridUnit * 4
                    visible: list.count === 0 && !dialog.loading && !dialog.error
                    text: qsTr("You have no playlists that can be changed")
                }
                QQC2.BusyIndicator {
                    anchors.centerIn: parent
                    visible: list.count === 0 && dialog.loading
                }
            }
        }
    }
}
