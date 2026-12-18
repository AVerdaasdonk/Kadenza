'use strict';
// Connects the MusicKit JS instance to the Rust Player through a web channel.

let bridge;
let music;
let duration = 0;

let current;            // the item that counts as playing for the history
let played = [];        // this session's earlier songs, newest first
const MAX_PLAYED = 100;
let source = null;      // the album or playlist that the queue came from: {title, path}
let insertedId;         // a song from elsewhere that was put into that queue

// Limits for shuffling a whole list, so that a huge library still starts quickly.
const MAX_SHUFFLE_PAGES = 10;
const MAX_SHUFFLE_SONGS = 300;
const PARALLEL_REQUESTS = 5;

let latestPlay = 0;     // tells an overtaken playSongs to leave the shuffle mode alone
let reshuffle;          // while playSongs has shuffling suspended: what to restore it to

const emit = (name, payload = {}) => bridge.event(name, payload);
const describe = e => {
    const text = String(e?.description || e?.message || e?.errorCode || e);
    // This is how MusicKit reports that Apple refused a request, usually for being one too many.
    return statusOf(e) === 429 || text.startsWith('Unable to read body as JSON')
        ? 'Apple Music refused a request. Please try again in a minute.' : text;
};
const fail = e => emit('error', {message: describe(e)});

const artworkUrl = art =>
    (art?.url ?? '').replace('{w}', 512).replace('{h}', 512).replace('{f}', 'jpg').replace('{c}', 'bb');

const isShuffled = () => reshuffle ?? music.shuffleMode === MusicKit.PlayerShuffleMode.songs;
const setShuffled = on => {
    music.shuffleMode = on ? MusicKit.PlayerShuffleMode.songs : MusicKit.PlayerShuffleMode.off;
};

function sendSession() {
    if (!music.isAuthorized) {
        played = [];
        queueChanged();
    }
    emit('session', {authorized: music.isAuthorized});
}

function sendState() {
    const S = MusicKit.PlaybackStates;
    const item = music.nowPlayingItem;
    const a = item?.attributes ?? {};
    const full = (a.durationInMillis ?? 0) / 1000;
    duration = music.currentPlaybackDuration || full;
    emit('state', {
        id: item?.id ?? '',
        title: a.name ?? '',
        artist: a.artistName ?? '',
        album: a.albumName ?? '',
        artwork: artworkUrl(a.artwork),
        playing: music.isPlaying,
        loading: [S.loading, S.waiting, S.stalled].includes(music.playbackState),
        duration,
        // Without a subscription or working DRM, MusicKit silently plays 30 s clips.
        previewOnly: music.currentPlaybackDuration > 0 && music.currentPlaybackDuration <= 31 && full > 35,
        shuffle: isShuffled(),
        repeat: music.repeatMode,
        volume: music.volume,
    });
}

function sendTime(seeked = false) {
    emit('time', {position: music.currentPlaybackTime || 0, seeked});
    if (music.currentPlaybackDuration && music.currentPlaybackDuration !== duration) {
        sendState();
    }
}

// The parts of a MusicKit item that Format.item() needs.
function resource({id, attributes: a = {}}) {
    return {id, type: id.startsWith('i.') ? 'library-songs' : 'songs', attributes: {
        name: a.name, artistName: a.artistName, albumName: a.albumName,
        durationInMillis: a.durationInMillis, artwork: a.artwork, playParams: a.playParams,
    }};
}

// MusicKit announces one change through several events, some before it is complete.
let queueTimer;
function queueChanged() {
    queueTimer ??= setTimeout(() => {
        queueTimer = undefined;
        const queue = music.queue;
        emit('queue', {
            next: (queue?.items ?? []).slice((queue?.position ?? -1) + 1).map(resource),
            played,
            source: music.nowPlayingItem?.id === insertedId ? null : source,
        });
    }, 0);
}

function trackChanged() {
    const item = music.nowPlayingItem;
    if (current && current.id !== item?.id) {
        played = [resource(current), ...played].slice(0, MAX_PLAYED);
    }
    current = item;
    queueChanged();
    sendState();
}

const commands = {
    async configure({developerToken, version}) {
        if (!window.MusicKit) {
            throw new Error('Could not load MusicKit from Apple. Check your internet connection.');
        }
        music = await MusicKit.configure({developerToken, app: {name: 'Kadenza', build: version}});
        music.addEventListener('authorizationStatusDidChange', sendSession);
        for (const name of ['playbackStateDidChange', 'playbackDurationDidChange',
                            'shuffleModeDidChange', 'repeatModeDidChange', 'playbackVolumeDidChange']) {
            music.addEventListener(name, sendState);
        }
        for (const name of ['queueItemsDidChange', 'queuePositionDidChange', 'shuffleModeDidChange']) {
            music.addEventListener(name, queueChanged);
        }
        music.addEventListener('nowPlayingItemDidChange', trackChanged);
        music.addEventListener('playbackTimeDidChange', () => sendTime());
        music.addEventListener('mediaPlaybackError', fail);
        sendSession();
        sendState();
    },
    refresh: refreshCache,
    async signIn() {
        await clearCache(); // can be another account
        await music.authorize();
        sendSession();
    },
    async signOut() {
        await music.stop();
        await music.unauthorize();
        await clearCache();
        sendSession();
    },
    async playSongs({ids, startWith, source: from = null}) {
        // With shuffling on, MusicKit shuffles a new queue without keeping track of where the
        // chosen song went, and starts another one. So shuffle once the right song is playing.
        const turn = ++latestPlay;
        reshuffle = isShuffled();
        setShuffled(false);
        source = from;
        insertedId = undefined;
        try {
            // MusicKit loses count when a song is in the list twice.
            const unique = [...new Set(ids)];
            await music.setQueue({
                items: queueItems(unique), startWith: unique.indexOf(ids[startWith]), startPlaying: true,
            });
        } finally {
            if (turn === latestPlay) {
                const on = reshuffle;
                reshuffle = undefined;
                setShuffled(on);
                sendState();
            }
        }
    },
    // A station chooses its own songs and cannot be shuffled. Shuffling has to be off before
    // the switch, or MusicKit would still apply it to the next ordinary queue.
    async playStation({id}) {
        ++latestPlay;
        reshuffle = undefined;
        setShuffled(false);
        source = null;
        insertedId = undefined;
        await music.setQueue({station: id, startPlaying: true});
        sendState();
    },
    // Plays one of the next songs; 0 is the first.
    async playNextAt({index}) {
        await music.changeToMediaAtIndex(music.queue.position + 1 + index);
    },
    // Plays a song right away and continues with the queue after it.
    async playNow({id}) {
        if (!music.nowPlayingItem) {
            return commands.playSongs({ids: [id], startWith: 0});
        }
        const length = music.queue.length;
        await music.playNext({items: queueItems([id])});
        if (music.queue.length === length) {
            throw new Error('This song is not available.');
        }
        insertedId = id;
        await commands.playNextAt({index: 0});
    },
    play: () => music.play(),
    pause: () => music.pause(),
    stop: () => music.stop(),
    next: () => music.skipToNextItem(),
    async previous() {
        // Like every other player: restart the song unless it has only just begun.
        if (music.currentPlaybackTime > 3) {
            await commands.seek({position: 0});
        } else {
            await music.skipToPreviousItem();
        }
    },
    async seek({position}) {
        await music.seekToTime(position);
        sendTime(true);
    },
    shuffle({on}) {
        if (reshuffle === undefined) {
            setShuffled(on);
        } else {
            reshuffle = on;
        }
        sendState();
    },
    repeat({mode}) {
        music.repeatMode = mode;
        sendState();
    },
    volume({volume}) {
        music.volume = volume;
        sendState();
    },
};

let warned = 0;

function warnOutdated() {
    if (Date.now() - warned > MINUTE) {
        warned = Date.now();
        fail('Apple Music did not answer, so this may be out of date.');
    }
}

const fetchData = async (path, params) => {
    const ask = async () => (await music.api.music(path, params)).data ?? {};
    const data = await cached(path, params, ask, warnOutdated);
    remember(data);
    return data;
};

// Songs that Apple has sent before. MusicKit looks up every song that it only gets the ID of, 16 at
// a time but all at once. For a long queue that is more than Apple allows (status 429).
const knownSongs = new Map();

function remember(data) {
    if (!data || typeof data !== 'object') {
        return;
    }
    if (/^(library-)?songs$/.test(data.type) && data.attributes?.playParams) {
        const {id, type, href, attributes} = data;
        knownSongs.set(id, {id, type, href, attributes});
    }
    for (const [key, value] of Object.entries(data)) {
        if (key !== 'attributes') {
            remember(value);
        }
    }
}

const queueItems = ids => ids.map(id =>
    knownSongs.has(id) ? structuredClone(knownSongs.get(id)) : {id, kind: 'song'});

// A random selection, in the original order.
function sample(list, count) {
    if (count >= list.length) {
        return list.slice();
    }
    const picked = new Set();
    while (picked.size < count) {
        picked.add(Math.floor(Math.random() * list.length));
    }
    return list.filter((_, i) => picked.has(i));
}

// All items of a list or, when it has more than maxPages pages, those of a random selection.
async function fetchList(path, params, maxPages) {
    const first = await fetchData(path, params);
    const pages = [first];
    const size = first.data?.length ?? 0;
    const total = first.meta?.total ?? 0;
    if (first.next && size && total) {
        const offsets = [];
        for (let offset = size; offset < total; offset += size) {
            offsets.push(offset);
        }
        const wanted = sample(offsets, maxPages - 1);
        while (wanted.length) {
            pages.push(...await Promise.all(
                wanted.splice(0, PARALLEL_REQUESTS).map(offset => fetchData(path, {...params, offset}))));
        }
    } else {
        while (pages.at(-1).next && pages.length < maxPages) {
            pages.push(await fetchData(pages.at(-1).next, params));
        }
    }
    return pages.flatMap(page => page.data ?? []);
}

async function songIds(path) {
    const songs = await fetchList(path, {limit: 100}, MAX_SHUFFLE_PAGES);
    return songs.filter(song => song.attributes?.playParams).map(song => song.id);
}

// Requests are answered with a 'response' event that carries their id.
const requests = {
    api: ({path, params}) => fetchData(path, params),
    all: async ({path, params}) => ({items: await fetchList(path, {...params, limit: 100}, Infinity)}),
    async post({path, body}) {
        const fetchOptions = {method: 'POST', ...(body ? {body: JSON.stringify(body)} : {})};
        try {
            const response = await music.api.music(path, {}, {fetchOptions});
            return response.data ?? {}; // adding to a playlist or the library has no answer
        } finally {
            libraryChanged();
        }
    },
    async shuffleList({path, source: from = null}) {
        const turn = ++latestPlay;
        const songs = sample(await songIds(path), MAX_SHUFFLE_SONGS);
        if (turn !== latestPlay) {
            return {}; // something else was chosen in the meantime
        }
        if (!songs.length) {
            throw new Error('There are no playable songs in this list.');
        }
        reshuffle = undefined;
        source = from;
        insertedId = undefined;
        setShuffled(true);
        // Without a starting song, MusicKit begins at the top of the shuffled queue.
        await music.setQueue({items: queueItems([...new Set(songs)]), startPlaying: true});
        sendState();
        return {};
    },
};

async function request(name, {id, ...args}) {
    try {
        if (!music) {
            throw new Error('Apple Music is not connected yet.');
        }
        emit('response', {id, data: await requests[name](args)});
    } catch (e) {
        // Apple answers 404 for things like the tracks of an empty playlist.
        emit('response', name !== 'post' && statusOf(e) === 404 ? {id, data: {}} : {id, data: {}, error: describe(e)});
    }
}

async function handle(name, args) {
    if (name in requests) {
        return request(name, args);
    }
    if (name !== 'configure' && !music) {
        return;
    }
    try {
        await commands[name](args);
    } catch (e) {
        name === 'configure' ? emit('connectionFailed', {message: describe(e)}) : fail(e);
    }
}

new QWebChannel(qt.webChannelTransport, channel => {
    bridge = channel.objects.bridge;
    bridge.command.connect(handle);
    emit('loaded');
});
