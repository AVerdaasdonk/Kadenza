'use strict';
// Keeps Apple's answers on disk, because Apple allows each developer token a limited number of
// requests, and to show pages at once. Loaded before bridge.js.

const MINUTE = 60 * 1000;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;
const MAX_ANSWERS = 1500;
const MAX_AGE = 30 * DAY;
const RETRY_AFTER = [1000, 3000]; // ms, when Apple refuses a request for being one too many

// How long an answer is used without asking again. The first match counts.
const LIFETIMES = [
    [/^\/v1\/catalog\/[^/]+\/search/, HOUR],
    [/^\/v1\/catalog\//, DAY],
    [/^\/v1\/me\/recommendations/, 3 * HOUR],
    [/^\/v1\/me\/recent\//, MINUTE],
    [/^\/v1\/me\/library\/recently-added/, 10 * MINUTE],
    [/^\/v1\/me\/library/, HOUR],
];
const lifetime = path => LIFETIMES.find(([pattern]) => pattern.test(path))?.[1] ?? 0;

// Apple's lists can lag behind a change to the library, so answers from right after one expire soon.
const LAG = 10 * MINUTE;

const moment = name => Number(localStorage.getItem(name) ?? 0);
const mark = name => localStorage.setItem(name, Date.now());
const refreshCache = () => mark('refreshed');
const libraryChanged = () => mark('libraryChanged');

function isFresh(path, time) {
    let allowed = lifetime(path);
    if (path.startsWith('/v1/me/')) {
        const changed = moment('libraryChanged');
        if (time <= changed) {
            return false;
        }
        if (time < changed + LAG) {
            allowed = Math.min(allowed, MINUTE);
        }
    }
    const age = Date.now() - time;
    return time > moment('refreshed') && age >= 0 && age < allowed;
}

const settled = request => new Promise((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
});

// Without a working database, everything is simply requested again.
const database = (async () => {
    try {
        const opening = indexedDB.open('answers', 1);
        opening.onupgradeneeded = () =>
            opening.result.createObjectStore('answers').createIndex('time', 'time');
        return await settled(opening);
    } catch (e) {
        console.warn('Answers cannot be kept:', e);
        return null;
    }
})();

async function withAnswers(mode, use) {
    try {
        const db = await database;
        return db && await use(db.transaction('answers', mode).objectStore('answers'));
    } catch (e) {
        console.warn('The kept answers failed:', e);
        return null;
    }
}

let generation = 0; // so that a late answer for a previous account is not kept

function clearCache() {
    ++generation;
    return withAnswers('readwrite', store => settled(store.clear()));
}

// Removes the oldest answers.
withAnswers('readwrite', async store => {
    let surplus = await settled(store.count()) - MAX_ANSWERS;
    const walk = store.index('time').openKeyCursor();
    walk.onsuccess = () => {
        const cursor = walk.result;
        if (cursor && (surplus-- > 0 || cursor.key < Date.now() - MAX_AGE)) {
            store.delete(cursor.primaryKey);
            cursor.continue();
        }
    };
});

const statusOf = e => Number(e?.data?.status ?? e?.status ?? e?.httpStatus);

async function patiently(ask) {
    for (const delay of RETRY_AFTER) {
        try {
            return await ask();
        } catch (e) {
            if (statusOf(e) !== 429) {
                throw e;
            }
            await new Promise(resolve => setTimeout(resolve, delay));
        }
    }
    return ask();
}

const underway = new Map(); // the same question at the same time is asked once

// Gives the kept answer while it is fresh. Otherwise asks, and falls back on an old answer,
// after telling onOutdated, when that fails.
function cached(path, params, ask, onOutdated) {
    if (!lifetime(path)) {
        return patiently(ask);
    }
    const key = JSON.stringify([path, Object.entries(params ?? {}).sort()]);
    const question = `${generation} ${moment('refreshed')} ${moment('libraryChanged')} ${key}`;
    if (!underway.has(question)) {
        underway.set(question, answer(path, key, ask, onOutdated).finally(() => underway.delete(question)));
    }
    return underway.get(question);
}

async function answer(path, key, ask, onOutdated) {
    const current = generation;
    const kept = await withAnswers('readonly', store => settled(store.get(key)));
    if (kept && isFresh(path, kept.time)) {
        return kept.data;
    }
    const time = Date.now();
    try {
        const data = await (kept ? ask() : patiently(ask));
        if (current === generation) {
            await withAnswers('readwrite', store => settled(store.put({time, data}, key)));
        }
        return data;
    } catch (e) {
        if (!kept || statusOf(e) === 404 || current !== generation) {
            throw e;
        }
        onOutdated();
        return kept.data;
    }
}
