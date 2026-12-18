// Stand-in for MusicKit JS: silent playback and made-up data, so the app can be
// run without an Apple key. Use with KADENZA_FAKE_MUSICKIT=<this file>.
(() => {
    const listeners = {};
    const fire = name => (listeners[name] ?? []).forEach(f => f({}));
    const song = (i, type = 'songs') => ({
        id: `${type === 'songs' ? '' : 'i.'}${i}`, type, href: `/v1/catalog/nl/songs/${i}`,
        attributes: {name: `Test Song ${i}${i === 777 ? ' with a very long title that never fits' : ''}`,
                     artistName: `Artist ${i % 7}${i === 777 ? ' and the Extraordinarily Long Band Name' : ''}`, albumName: `Album ${i % 5}`,
                     trackNumber: 1 + i % 12, discNumber: 1, hasLyrics: i % 2 === 1, ...(i % 3 ? {} : {contentRating: 'explicit'}),
                     genreNames: ['Pop'], releaseDate: `${1990 + i % 30}-05-01`, durationInMillis: 180000 + i * 1000, playParams: {id: `${i}`}},
    });
    const page = (path, params, total, make) => {
        const url = new URL(path, 'http://x');
        const offset = Number(params.offset ?? url.searchParams.get('offset') ?? 0);
        const data = [];
        for (let i = offset; i < Math.min(total, offset + 25); ++i) data.push(make(i));
        return {data, meta: {total}, ...(offset + 25 < total ? {next: `${url.pathname}?offset=${offset + 25}`} : {})};
    };
    const playlists = Array.from({length: 30}, (_, i) => ({id: `p.${i}`, type: 'library-playlists',
        href: `/v1/me/library/playlists/p.${i}`, attributes: {name: `List ${i}`, canEdit: i % 2 === 1, description: {standard: `About <b>list</b>\n${i}`}, dateAdded: i ? '2024-01-31T12:10:39Z' : '1970-01-01T00:00:00Z'}}));
    const added = {}; // songs per new playlist
    const unlisted = []; // like Apple, the list only shows a new playlist after a while
    let queue = [], unshuffled = [], index = -1, shuffled = 0, clock;
    const byId = id => ({...song(Number(id.replace('i.', '')), id.startsWith('i.') ? 'library-songs' : 'songs'), id});
    // Like the real one, looks up the songs that come without details; Apple refuses too many at once.
    const load = items => {
        if (items.filter(item => !item.attributes).length > 32) {
            throw new Error('Unable to read body as JSON for https://api.music.apple.com/v1/me/library/songs/');
        }
        return items.map(item => item.attributes ? item : byId(item.id));
    };
    const shuffleQueue = () => {
        const rest = queue.slice();
        const first = index > -1 ? rest.splice(index, 1) : [];
        for (let i = rest.length - 1; i > 0; --i) {
            const j = Math.floor(Math.random() * (i + 1));
            [rest[i], rest[j]] = [rest[j], rest[i]];
        }
        queue = [...first, ...rest];
        fire('queueItemsDidChange'); // like MusicKit: before the position is right
    };
    const moveTo = i => {
        index = i;
        music.currentPlaybackTime = 0;
        fire('queuePositionDidChange');
        fire('nowPlayingItemDidChange');
    };
    const music = {
        isAuthorized: true, isPlaying: false, playbackState: 0, volume: 1, repeatMode: 0,
        currentPlaybackTime: 0,
        get shuffleMode() { return shuffled; },
        set shuffleMode(mode) {
            if (mode === shuffled) return;
            const playing = this.nowPlayingItem;
            shuffled = mode;
            if (mode) shuffleQueue(); else { queue = unshuffled.slice(); fire('queueItemsDidChange'); }
            if (playing) index = queue.findIndex(item => item.id === playing.id);
            fire('shuffleModeDidChange');
        },
        get queue() {
            return {items: queue, position: index, length: queue.length, splice(i, count, extra = []) {
                const removed = queue.splice(i, count, ...extra);
                unshuffled = unshuffled.filter(item => !removed.some(({id}) => id === item.id)); // all of them
                unshuffled.splice(i, 0, ...extra);
                fire('queueItemsDidChange');
                return removed;
            }};
        },
        get nowPlayingItem() { return queue[index]; },
        get currentPlaybackDuration() { return queue[index]?.isLiveRadioStation ? Infinity : (queue[index]?.attributes.durationInMillis ?? 0) / 1000; },
        addEventListener(name, f) { (listeners[name] ??= []).push(f); },
        async authorize() { this.isAuthorized = true; },
        async unauthorize() { this.isAuthorized = false; },
        async setQueue({songs, items, station, startWith = -1}) {
            if (station?.startsWith('ra.live')) {
                queue = [{id: station, type: 'stations', isLiveRadioStation: true, attributes: {name: 'Live Station'}}];
                unshuffled = queue.slice();
                moveTo(0);
                return this.play();
            }
            if (station) songs = ['201', '202', '203'];
            unshuffled = load(items ?? songs.map(id => ({id, kind: 'song'})));
            queue = unshuffled.slice();
            index = startWith;
            // MusicKit leaves the position where it was, so the wrong song starts.
            if (shuffled) shuffleQueue(); else fire('queueItemsDidChange');
            moveTo(Math.max(index, 0));
            await this.play();
        },
        async playNext({items: wanted}) {
            const items = load(wanted);
            queue.splice(index + 1, 0, ...items);
            unshuffled.splice(index + 1, 0, ...items);
            fire('queueItemsDidChange');
        },
        async playLater({items: wanted}) {
            const items = load(wanted);
            queue.push(...items);
            unshuffled.push(...items);
            fire('queueItemsDidChange');
        },
        async changeToMediaAtIndex(i) { moveTo(i); await this.play(); },
        async play() {
            this.isPlaying = true; this.playbackState = 2; fire('playbackStateDidChange');
            clearInterval(clock);
            clock = setInterval(() => { this.currentPlaybackTime += 1; fire('playbackTimeDidChange'); }, 1000);
        },
        async pause() { if (!this.nowPlayingItem?.isLiveRadioStation) await this.halt(); },
        async halt() { clearInterval(clock); this.isPlaying = false; this.playbackState = 3; fire('playbackStateDidChange'); },
        async stop() { await this.halt(); queue = []; unshuffled = []; moveTo(-1); fire('queueItemsDidChange'); },
        async skipToNextItem() { moveTo(Math.min(index + 1, queue.length - 1)); },
        async skipToPreviousItem() { moveTo(Math.max(index - 1, 0)); },
        async seekToTime(t) { this.currentPlaybackTime = t; },
        api: {async music(path, params = {}, {fetchOptions} = {}) {
            (window.asked ??= []).push(path); // for tests: what reached Apple
            if (window.refuse) throw {data: {status: 429}, message: 'Too Many Requests'};
            const playlist = path.match(/\/me\/library\/playlists(?:\/(p\.[^/?]+)\/tracks)?(?:\?|$)/);
            if (fetchOptions?.method === 'POST') {
                const url = new URL(path, 'http://x');
                if (url.pathname === '/v1/me/library') {
                    const id = ['songs', 'albums', 'playlists'].map(type => url.searchParams.get(`ids[${type}]`)).find(Boolean);
                    if (!id || id.startsWith('i.') || fetchOptions.body) throw {data: {status: 400}, message: 'Bad library request'};
                    return {};
                }
                const body = JSON.parse(fetchOptions.body);
                if (!playlist || body.attributes?.name === 'fail') throw {data: {status: 404}, message: 'Refused'};
                if (playlist[1]) {
                    (added[playlist[1]] ??= []).push(...body.data);
                    return {};
                }
                playlists.unshift(...unlisted.splice(0));
                const id = `p.new${playlists.length}`;
                const made = {id, type: 'library-playlists', href: `/v1/me/library/playlists/${id}`,
                    attributes: {...body.attributes, canEdit: true}};
                unlisted.push(made);
                added[id] = body.relationships?.tracks.data ?? [];
                return {data: {data: [made]}};
            }
            if (playlist && !playlist[1]) return {data: page(path, params, playlists.length, i => playlists[i])};
            if (playlist && playlist[1].startsWith('p.new')) return {data: {data: added[playlist[1]].map(({id}) => byId(id))}};
            if (path.includes('/me/recommendations')) {
                const contents = type => ({contents: {data: Array.from({length: 12}, (_, i) => ({
                    id: `${type}.${i}`, type, href: `/v1/catalog/nl/${type}/${i}`,
                    attributes: {name: `${type} ${i}`, curatorName: 'Apple Music', playParams: {id: `${i}`}},
                }))}});
                const shelf = (title, relationships) => ({type: 'personal-recommendation',
                    attributes: {title: {stringForDisplay: title}}, relationships});
                return {data: {data: [
                    shelf('Made for You', contents('playlists')),
                    shelf('Group', {recommendations: {data: [shelf('New Releases', contents('albums'))]}}),
                    shelf('Stations for You', contents('stations')),
                    shelf('Only videos', contents('music-videos')),
                ]}};
            }
            if (path.includes('/recent/played')) {
                return {data: {data: Array.from({length: 30}, (_, i) => song(100 + i))}};
            }
            if (path.includes('/library/search')) {
                const url = new URL(path, 'http://x');
                const [type, term, offset] = ['types', 'term', 'offset'].map(k => params[k] ?? url.searchParams.get(k));
                const kind = type.replace('library-', '');
                const found = Array.from({length: 60}, (_, i) => kind === 'songs' ? song(i, type) : ({id: `s.${i}`, type,
                    href: `/v1/me/library/${kind}/s.${i}`, attributes: {name: `Found ${kind} ${i}`}}))
                    .filter(item => item.attributes.name.toLowerCase().includes(term.toLowerCase()));
                const start = Number(offset ?? 0);
                return {data: {results: found.length ? {[type]: {data: found.slice(start, start + 25),
                    ...(start + 25 < found.length ? {next: `/v1/me/library/search?offset=${start + 25}`} : {})}} : {}}};
            }
            if (path === '/v1/me/library/artists') {
                return {data: page(path, params, 40, i => ({id: `r.${i}`, type: 'library-artists',
                    href: `/v1/me/library/artists/r.${i}`, attributes: {name: `My Artist ${i}`}}))};
            }
            if (path.endsWith('/charts')) {
                const songs = {name: 'Top Songs', chart: 'most-played', data: Array.from({length: Math.min(params.limit, 60)}, (_, i) => song(400 + i))};
                const covers = (type, name) => ({name, data: Array.from({length: 12}, (_, i) => ({id: `${i}`, type,
                    href: `/v1/catalog/nl/${type}/${i}`, attributes: {name: `${name} ${i}`, playParams: {id: `${i}`}}}))});
                return {data: {results: {songs: [songs], ...(params.types.includes('albums') ? {albums: [covers('albums', 'Top Albums')],
                    playlists: [covers('playlists', 'Top Playlists')], cityCharts: [covers('playlists', 'City Charts')]} : {})}}};
            }
            const stations = (n, name, id = 'ra.') => Array.from({length: n}, (_, i) => ({id: `${id}${i}`, type: 'stations',
                href: `/v1/catalog/nl/stations/ra.${i}`, attributes: {name: `${name} ${i}`, playParams: {id: `ra.${i}`}}}));
            if (path.endsWith('/station-genres')) {
                return {data: {data: Array.from({length: 15}, (_, i) => ({id: `${i}`, type: 'station-genres',
                    href: `/v1/catalog/nl/station-genres/${i}`, attributes: {name: `Genre ${i}`}}))}};
            }
            if (path.endsWith('/stations')) {
                return {data: {data: params['filter[identity]'] ? stations(1, 'My Station') : params['filter[featured]'] ? stations(3, 'Live', 'ra.live')
                    : stations(20, 'Genre Station')}};
            }
            if (path.includes('/view/top-songs')) return {data: page(path, params, 60, i => song(300 + i))};
            const artist = path.match(/^(.*)\/artists\/([^/?]+)$/);
            if (artist) {
                const list = (type, name, n = 3) => Array.from({length: n}, (_, i) => ({id: `${type}${i}`, type,
                    href: `${artist[1]}/${type}/${i}`, attributes: {name: `${name} ${i}`}}));
                if (artist[2] === 'r.3') return {data: {data: [{id: 'r.3', type: 'library-artists', relationships: {catalog: {data: []}}}]}};
                if (artist[1].includes('/me/')) return {data: {data: [{id: artist[2], type: 'library-artists',
                    relationships: {catalog: {data: [{id: '77', type: 'artists', href: '/v1/catalog/nl/artists/77'}]}}}]}};
                await new Promise(resolve => setTimeout(resolve, 500)); // later than the albums from the library
                return {data: {data: [{id: artist[2], type: 'artists', attributes: {name: `Artist ${artist[2]}`, genreNames: ['Pop', 'Rock']},
                    views: {'top-songs': {data: Array.from({length: 12}, (_, i) => song(300 + i))},
                        'full-albums': {attributes: {title: 'Albums'}, data: list('albums', 'Full')},
                        singles: {data: list('albums', 'Single')}, 'similar-artists': {data: list('artists', 'Similar')},
                        'appears-on-albums': {data: []}}}]}};
            }
            const album = path.match(/^(.*)\/albums\/l\.(\d+)$/);
            if (album && params.include === 'artists') {
                return {data: {data: [{id: `l.${album[2]}`, type: 'library-albums', relationships: {artists: {data: [{
                    id: 'r.50', type: 'library-artists', href: `${album[1]}/artists/r.50`,
                    attributes: {name: `Artist ${album[2] % 7}`}}]}}}]}};
            }
            const one = path.match(/^(.*)\/songs\/([^/?]+)$/);
            if (one) {
                const item = byId(one[2]);
                const library = one[2].startsWith('i.');
                const [id, name] = params.include === 'artists'
                    ? [`r.${one[2]}`, item.attributes.artistName] : [`l.${one[2]}`, item.attributes.albumName];
                return {data: {data: [{...item, relationships: {[params.include]: {data: [{
                    id, type: `${library ? 'library-' : ''}${params.include}`, href: `${one[1]}/${params.include}/${id}`,
                    attributes: {name},
                }]}}}]}};
            }
            if (path.includes('/search')) {
                const offset = Number(new URL(path, 'http://x').searchParams.get('offset') ?? 0);
                const make = {
                    songs: i => song(i),
                    artists: i => ({id: `${i}`, type: 'artists', href: `/v1/catalog/nl/artists/${i}`,
                        attributes: {name: `Artist ${i}`, genreNames: ['Pop']}}),
                    albums: i => ({id: `${i}`, type: 'albums', href: `/v1/catalog/nl/albums/${i}`,
                        attributes: {name: `Album ${i}`, artistName: `Artist ${i % 7}`}}),
                    playlists: i => ({id: `pl.${i}`, type: 'playlists', href: `/v1/catalog/nl/playlists/pl.${i}`,
                        attributes: {name: `Playlist ${i}`, curatorName: 'Apple Music'}}),
                };
                make.stations = i => ({id: `ra.${i}`, type: 'stations', href: `/v1/catalog/nl/stations/ra.${i}`, attributes: {name: `Station ${i}`, playParams: {id: `ra.${i}`}}});
                const types = (params.types ?? new URL(path, 'http://x').searchParams.get('types')).split(',');
                return {data: {results: Object.fromEntries(types.map(type => [type, {
                    data: Array.from({length: 25}, (_, i) => make[type](offset + i)),
                    ...(offset < 50 ? {next: `${path.split('?')[0]}?types=${type}&offset=${offset + 25}`} : {}),
                }]))}};
            }
            if (path.includes('/playlists/p.big/tracks')) {
                const offset = Number(params.offset ?? 0); // as large as a real library
                return {data: {meta: {total: 4166}, next: 'more', data: Array.from({length: Math.min(100, 4166 - offset)},
                    (_, i) => song(offset + i, 'library-songs'))}};
            }
            if (path.includes('/tracks') || path.includes('/songs')) {
                return {data: page(path, params, 60, i => song(i, 'library-songs'))};
            }
            return {data: page(path, params, 60, i => ({id: `l.${i}`, type: 'library-albums', href: `/v1/me/library/albums/l.${i}`,
                attributes: {name: `Test Album ${i}`, artistName: `Artist ${i % 7}`, trackCount: 10 + i, releaseDate: '2001-02-03', dateAdded: '2024-01-31T12:10:39Z'}}))};
        }},
    };
    window.MusicKit = {
        PlaybackStates: {none: 0, loading: 1, playing: 2, paused: 3, stopped: 4, ended: 5, seeking: 6, waiting: 8, stalled: 9, completed: 10},
        PlayerShuffleMode: {off: 0, songs: 1},
        configure: async ({features = []}) => {
            music._bag = {features: {'seamless-audio-transitions': !features.includes('-seamless-audio-transitions')}};
            window.audioPlayer = {
                isSeamlessAudioTransitionsEnabled: music._bag.features['seamless-audio-transitions'],
                cleared: 0, clearNextManifest() { ++this.cleared; },
            };
            return music;
        }, getInstance: () => music,
    };
})();
