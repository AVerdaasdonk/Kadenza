import QtQuick
import org.kde.kirigami as Kirigami
import org.kadenza.app

// The columns of a details view: which ones are shown and how wide they are. Remembered per page.
QtObject {
    id: set

    required property string settingsKey
    property bool active: false // whether the details view is on
    property bool narrow: false // no room for more than the most important ones

    // Every possible column: { title, role, share, extra, sortRole, link, right }
    //   share: part of the width, until it is changed; extra: not shown until it is chosen
    //   link: "artists" or "albums", to go to the one of this song or album; right: alignment
    required property var all
    readonly property var defaults: all.filter(column => !column.extra).map(column => column.role)
    property var chosen: defaults // roles
    property var shares: ({}) // the changed ones, by role

    readonly property var shown: {
        const found = active ? all.filter(column => chosen.includes(column.role)) : [];
        return narrow ? found.filter((column, i) => i === 0 || column.role === "length") : found;
    }

    readonly property real maxTotal: 0.65 // leaves room for the name
    readonly property real scale: Math.min(1, maxTotal / Math.max(0.01, shown.reduce((sum, column) => sum + ownShare(column), 0)))

    function ownShare(column) {
        return shares[column.role] ?? column.share;
    }

    function share(column) {
        return ownShare(column) * scale;
    }

    function widthOf(column, rowWidth) {
        const width = Math.floor(rowWidth * share(column));
        return narrow && column.role === "length" ? Math.max(width, Kirigami.Units.gridUnit * 3) : width;
    }

    function toggle(role: string) {
        chosen = chosen.includes(role) ? chosen.filter(other => other !== role) : chosen.concat([role]);
        save();
    }

    function reset() {
        chosen = defaults;
        shares = {};
        save();
    }

    // Moves the divider on the left of a column by a part of the width, from where it was when the
    // shown columns had the shares in start. Only the columns on both sides of it change.
    function moveDivider(index: int, distance: real, start: var, minimum: real) {
        const own = start[index];
        const room = index > 0 ? start[index - 1] - minimum : maxTotal - start.reduce((sum, share) => sum + share, 0);
        const moved = Math.max(-Math.max(0, room), Math.min(Math.max(0, own - minimum), distance));
        const changed = Object.assign({}, shares);
        shown.forEach((column, i) => changed[column.role] = start[i]);
        changed[shown[index].role] = own - moved;
        if (index > 0) {
            changed[shown[index - 1].role] = start[index - 1] + moved;
        }
        shares = changed;
    }

    function save() {
        ViewSettings.setValue(settingsKey + "Columns", JSON.stringify({ chosen: chosen, shares: shares }));
    }

    Component.onCompleted: {
        try {
            const saved = JSON.parse(ViewSettings.value(settingsKey + "Columns", "{}"));
            chosen = saved.chosen ?? defaults;
            shares = saved.shares ?? {};
        } catch (e) {
            console.warn("The saved columns could not be read:", e);
        }
    }
}
