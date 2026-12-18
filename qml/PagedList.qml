import QtQuick
import org.kadenza.app

// A list from Apple Music. Normally it loads in batches, in Apple's order. Apple can't sort, so
// for another order the whole list is loaded and sorted here. That is only offered for albums,
// playlists and the songs in a playlist, and only when the list is short enough to load quickly.
// The main lists of the library can be searched. Albums and playlists remember their order.
QtObject {
    id: list

    required property string path
    property int limit: 25
    readonly property ListModel items: ListModel {}
    property string term
    property string nextPath
    property bool loading: false
    property string error
    property int generation: 0

    property string sortRole // a role of the items, or nothing for Apple's order
    property bool descending: false
    readonly property var newestFirst: ["added", "modified"]
    readonly property int sortLimit: 500
    property int total: 0 // the length of the whole list, once known
    readonly property bool canSort: /^\/v1\/me\/library\/(albums|playlists)$|\/playlists\/[^\/]+\/tracks$/.test(path)
    readonly property bool sortable: canSort && (sortRole !== "" || (total > 0 && total <= sortLimit))
    property var complete: null // all items, once they were needed for sorting

    // The resource type to search for, or nothing when Apple can't search in this list.
    readonly property string searchType: {
        const match = /^\/v1\/me\/library\/(albums|artists|playlists|songs)$/.exec(path);
        return match ? "library-" + match[1] : "";
    }
    readonly property bool isChart: path.endsWith("/charts") // of songs
    readonly property bool listsPlaylists: searchType === "library-playlists"
    readonly property string settingsKey: searchType && canSort ? path.split("/").pop() + "Sort" : ""

    signal loaded

    function search(text: string) {
        if (text !== term) {
            term = text;
            restart();
        }
    }

    function sortBy(role: string, descending: bool) {
        sortRole = role;
        list.descending = role !== "" && descending;
        if (settingsKey) {
            ViewSettings.setValue(settingsKey, role + (list.descending ? " descending" : ""));
        }
        restart();
    }

    // For a column title: a second click turns the order around.
    function toggleSort(role: string) {
        sortBy(role, role === sortRole ? !descending : newestFirst.includes(role));
    }

    function refresh() {
        complete = null;
        restart();
    }

    function restart() {
        ++generation;
        loading = false;
        error = "";
        nextPath = "";
        if (sortRole && complete) {
            show();
            return;
        }
        items.clear();
        if (sortRole) {
            loadAll();
            return;
        }
        nextPath = term ? "/v1/me/library/search" : path;
        if (listsPlaylists && !term) {
            items.append(Api.newPlaylists);
        }
        more();
    }

    function more() {
        if (loading || !nextPath) {
            return;
        }
        const params = term ? { limit: 25, term: term, types: searchType } : baseParams(); // a search allows no more than 25
        const current = generation; // to ignore answers to superseded requests
        loading = true;
        Api.get(nextPath, params, (data, error) => {
            if (!list || current !== list.generation) {
                return; // closed or restarted in the meantime
            }
            const batch = list.term ? data.results?.[list.searchType] ?? {}
                : list.isChart ? data.results?.songs?.[0] ?? {} : data;
            list.loading = false;
            list.error = error;
            list.nextPath = error ? "" : batch.next ?? "";
            const found = (batch.data ?? []).map(Format.item);
            list.items.append(list.listsPlaylists && !list.term ? Api.withoutNewPlaylists(found) : found);
            if (!list.term && !error) {
                list.total = batch.meta?.total ?? (list.nextPath ? 0 : list.items.count);
            }
            list.loaded();
        });
    }

    function baseParams() {
        if (isChart) {
            return { types: "songs", limit: limit };
        }
        // Only in the catalogue do artists have a picture.
        return searchType === "library-artists" ? { limit: limit, include: "catalog" } : { limit: limit };
    }

    function loadAll() {
        const current = generation;
        loading = true;
        Api.getAll(path, baseParams(), (found, error) => {
            if (!list || current !== list.generation) {
                return;
            }
            list.loading = false;
            list.error = error;
            if (!error) {
                const all = found.map(Format.item);
                list.complete = list.listsPlaylists ? Api.newPlaylists.concat(Api.withoutNewPlaylists(all)) : all;
                list.show();
            }
        });
    }

    function add(item, atStart) {
        if (complete) {
            complete = atStart ? [item].concat(complete) : complete.concat([item]);
        }
        if (sortRole) {
            if (complete) {
                show();
            }
        } else if (atStart ? !term : !nextPath && !loading) {
            // With more still to load, an item at the end will turn up by itself.
            items.insert(atStart ? 0 : items.count, item);
        }
    }

    function show() {
        const words = term.toLowerCase();
        const found = complete.filter(item =>
            !words || [item.name, item.subtitle, item.album].some(text => text.toLowerCase().includes(words)));
        items.clear();
        items.append(sorted(found));
        loaded();
    }

    function sortValue(item) {
        switch (sortRole) {
        case "year": return item.releaseDate;
        case "added": return item.addedAt;
        case "modified": return item.modifiedAt;
        case "trackCount":
        case "trackNumber":
        case "discNumber": return Number(item[sortRole]);
        default: return item[sortRole];
        }
    }

    function sorted(found) {
        const direction = descending ? -1 : 1;
        const compare = (a, b) => typeof a === "string" ? a.localeCompare(b) : a - b;
        // Songs that are otherwise equal stay together per album, in the order of the album.
        const byName = sortRole === "name";
        return found.map(item => ({ item: item, value: sortValue(item) })).sort((a, b) => {
            if (!a.value || !b.value) {
                return (a.value ? 0 : 1) - (b.value ? 0 : 1); // what is unknown goes last, in either direction
            }
            return direction * compare(a.value, b.value)
                || (byName ? 0 : compare(a.item.album, b.item.album) || a.item.track - b.item.track)
                || compare(a.item.name, b.item.name);
        }).map(entry => entry.item);
    }

    Component.onCompleted: {
        if (settingsKey) {
            const [role, order] = String(ViewSettings.value(settingsKey, "")).split(" ");
            // An order saved by an earlier version may no longer exist.
            sortRole = ["name", "subtitle", "year", "trackCount", "added", "modified",
                "genre", "releaseDate", "description", "editable"].includes(role) ? role : "";
            descending = sortRole !== "" && order === "descending";
        }
        restart();
    }
}
