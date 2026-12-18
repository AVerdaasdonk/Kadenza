pragma Singleton

import QtQuick
import org.kadenza.app

// Apple Music API requests, made by MusicKit so that it adds the tokens.
QtObject {
    property var callbacks: ({})
    property int lastId: 0

    // Changes to the library, which Apple's own lists can take a while to show.
    signal playlistCreated(var playlist)
    signal songAdded(string playlistHref, var song)

    // Playlists made in this session, newest first. Apple leaves them out of its own list for
    // a while, so they are shown ahead of it.
    property var newPlaylists: []

    onPlaylistCreated: playlist => newPlaylists = [playlist].concat(newPlaylists)

    readonly property Connections account: Connections {
        target: Player
        function onAuthorizedChanged() {
            if (!Player.authorized) {
                newPlaylists = [];
                wholeLists = {};
            }
        }
    }

    function withoutNewPlaylists(playlists: var): var {
        return playlists.filter(playlist => !newPlaylists.some(made => made.itemId === playlist.itemId));
    }

    // callback(data, error), where error is an empty string on success.
    function get(path: string, params: var, callback: var) {
        send("api", { path: path, params: params }, callback);
    }

    // Loads a whole list at once. Kept for a few minutes, as it takes a while in a large library.
    property var wholeLists: ({})

    function getAll(path: string, params: var, callback: var) {
        const kept = wholeLists[path];
        if (kept && Date.now() - kept.time < 5 * 60 * 1000) {
            callback(kept.items, "");
            return;
        }
        send("all", { path: path, params: params }, (data, error) => {
            if (!error) {
                wholeLists[path] = { time: Date.now(), items: data.items ?? [] };
            }
            callback(data.items ?? [], error);
        });
    }

    function post(path: string, body: var, callback: var) {
        send("post", { path: path, body: body }, callback);
    }

    // Plays a whole list in random order, including songs that are not loaded yet.
    function shuffle(path: string, source: var, callback: var) {
        send("shuffleList", { path: path, source: source }, callback);
    }

    function send(name: string, args: var, callback: var) {
        if (name === "post") {
            wholeLists = {}; // something is about to change
        }
        callbacks[++lastId] = callback;
        Player.command(name, Object.assign({ id: lastId }, args));
    }

    function respond(response: var) {
        const callback = callbacks[response.id];
        delete callbacks[response.id];
        callback?.(response.data, response.error ?? "");
    }

    function reset() {
        const abandoned = Object.values(callbacks);
        callbacks = {};
        abandoned.forEach(callback => callback({}, qsTr("The connection to Apple Music was reset.")));
    }
}
