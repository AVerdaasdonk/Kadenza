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

    // Loads a whole list at once.
    function getAll(path: string, params: var, callback: var) {
        send("all", { path: path, params: params }, (data, error) => callback(data.items ?? [], error));
    }

    // Answers are kept for a while; see cache.js. This makes the next requests ask Apple again.
    function refresh() {
        Player.command("refresh", {});
    }

    function post(path: string, body: var, callback: var) {
        send("post", { path: path, body: body }, callback);
    }

    // Plays a whole list in random order, including songs that are not loaded yet.
    function shuffle(path: string, source: var, callback: var) {
        send("shuffleList", { path: path, source: source }, callback);
    }

    // Puts a song, album or playlist after the current song. The item is as made by Format.item().
    function playNext(item: var, callback: var) {
        enqueue("playNext", item, callback);
    }

    function addToQueue(item: var, callback: var) {
        enqueue("addToQueue", item, callback);
    }

    function enqueue(request: string, item: var, callback: var) {
        const path = item.href + "/tracks";
        send(request, item.type.endsWith("songs") ? { ids: [item.itemId] }
            : { path: path, source: { title: item.name, path: path } }, callback);
    }

    function send(name: string, args: var, callback: var) {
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
