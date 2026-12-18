pragma Singleton

import QtQuick
import org.kadenza.app

// The songs around the current one, as reported by web/bridge.js.
QtObject {
    property var played: [] // this session, newest first
    property var source: null // what is being played: { title, path }, and a page if that is not TracksPage.qml
    readonly property ListModel next: ListModel {}

    function update(payload: var) {
        played = payload.played.map(Format.item);
        source = payload.source ?? null;

        // Usually only the first songs have gone; removing just those keeps the list in place.
        const items = payload.next.map(Format.item);
        const gone = next.count - items.length;
        if (gone >= 0 && items.every((item, i) => item.itemId === next.get(gone + i).itemId)) {
            if (gone > 0) {
                next.remove(0, gone);
            }
            return;
        }
        next.clear();
        next.append(items);
    }

    function reset() {
        played = [];
        source = null;
        next.clear();
    }
}
