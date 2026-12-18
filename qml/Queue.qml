pragma Singleton

import QtQuick
import org.kadenza.app

// The songs around the current one, as reported by web/bridge.js.
QtObject {
    property var played: [] // this session, newest first
    property var source: null // what is being played: { title, path }, and a page if that is not TracksPage.qml
    readonly property ListModel next: ListModel {}
    property bool editable: true // not for a radio station
    property bool dragging: false // then the list is ahead of the web player

    function update(payload: var) {
        played = payload.played.map(Format.item);
        source = payload.source ?? null;

        editable = payload.editable ?? true;
        if (dragging) {
            return; // dropping the song brings another update
        }

        // Only replace what differs, which keeps the list in place.
        const items = payload.next.map(Format.item);
        const same = (i, j) => items[i].itemId === next.get(j).itemId;
        const shortest = Math.min(items.length, next.count);
        let start = 0;
        while (start < shortest && same(start, start)) {
            ++start;
        }
        let end = 0;
        while (end < shortest - start && same(items.length - 1 - end, next.count - 1 - end)) {
            ++end;
        }
        if (next.count > start + end) {
            next.remove(start, next.count - start - end);
        }
        if (items.length > start + end) {
            next.insert(start, items.slice(start, items.length - end));
        }
    }

    function remove(id: string) {
        Player.command("removeNext", { id: id });
    }

    function drag(from: int, to: int) {
        dragging = true;
        next.move(from, to, 1);
    }

    function drop(index: int) {
        if (dragging) {
            dragging = false;
            Player.command("moveNext", {
                id: next.get(index).itemId,
                before: index + 1 < next.count ? next.get(index + 1).itemId : ""
            });
        }
    }

    function cancelDrag() {
        if (dragging) {
            dragging = false;
            Player.command("sendQueue", {});
        }
    }

    function reset() {
        played = [];
        source = null;
        dragging = false;
        next.clear();
    }
}
