import QtQuick
import org.kde.kirigami as Kirigami
import org.kadenza.app

// One of the next songs, which can be dragged to another place or removed.
Item {
    id: root

    required property var model
    required property int index
    required property string itemId
    required property string type
    required property string href
    required property string name
    required property string subtitle
    required property string album
    required property string artwork
    required property double duration
    required property bool playable

    signal clicked

    width: ListView.view.width
    height: track.implicitHeight

    // The handle moves this around, so it can't be the delegate itself.
    TrackDelegate {
        id: track
        width: root.width
        model: root.model
        index: root.index
        itemId: root.itemId
        type: root.type
        href: root.href
        name: root.name
        subtitle: root.subtitle
        album: root.album
        artwork: root.artwork
        duration: root.duration
        playable: root.playable
        removable: Queue.editable
        onClicked: root.clicked()
        onRemoveRequested: Queue.remove(root.itemId)
        handle: Queue.editable ? dragHandle : null
    }

    Component {
        id: dragHandle
        Kirigami.ListItemDragHandle {
            listItem: track
            listView: root.ListView.view
            onMoveRequested: (from, to) => Queue.drag(from, to)
            onDropped: Queue.drop(root.index)
        }
    }
}
