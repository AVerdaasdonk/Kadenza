import QtQuick

// Opens the menu of an album or playlist with the right mouse button.
TapHandler {
    id: trigger

    required property var item // a delegate, with the properties of Format.item()
    readonly property bool hasMenu: /(albums|playlists)$/.test(item.type)

    function open(x, y) {
        if (hasMenu) {
            applicationWindow().showSongMenu({
                itemId: item.itemId, type: item.type, href: item.href, name: item.name,
                subtitle: item.subtitle, album: ""
            }, item, x, y);
        }
    }

    acceptedButtons: Qt.RightButton
    onTapped: eventPoint => open(eventPoint.position.x, eventPoint.position.y)
}
