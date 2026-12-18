pragma Singleton

import QtQuick

QtObject {
    function time(seconds: real): string {
        const s = Math.max(0, Math.floor(seconds || 0));
        const pad = n => String(n).padStart(2, "0");
        const h = Math.floor(s / 3600);
        const m = Math.floor(s / 60) % 60;
        return h > 0 ? h + ":" + pad(m) + ":" + pad(s % 60) : m + ":" + pad(s % 60);
    }

    function artwork(art: var, size: int): string {
        return art && art.url ? art.url.replace("{w}", size).replace("{h}", size).replace("{f}", "jpg").replace("{c}", "bb") : "";
    }

    // Some old playlists claim to be from 1970; that only means that the date is unknown.
    function date(iso: string): string {
        return iso && !iso.startsWith("1970") ? new Date(iso).toLocaleDateString(Qt.locale(), Locale.ShortFormat) : "";
    }

    // Releases can have only a year, and can really be from 1970.
    function releaseDate(text: string): string {
        const [year, month, day] = text.split("-");
        return day ? new Date(year, month - 1, day).toLocaleDateString(Qt.locale(), Locale.ShortFormat) : text;
    }

    function plain(text: string): string {
        return text.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim();
    }

    // Flattens an Apple Music API resource to what the delegates need.
    function item(resource: var): var {
        const a = resource.attributes || {};
        return {
            itemId: resource.id,
            type: resource.type,
            href: resource.href || "",
            name: a.name || "",
            subtitle: a.artistName || a.curatorName || (resource.type === "artists" ? (a.genreNames || []).join(", ") : ""),
            album: a.albumName || "",
            artwork: artwork(a.artwork || resource.relationships?.catalog?.data?.[0]?.attributes?.artwork, 320),
            duration: (a.durationInMillis || 0) / 1000,
            playable: !!a.playParams,
            trackCount: a.trackCount ? String(a.trackCount) : "",
            genre: (a.genreNames || [])[0] || "",
            year: (a.releaseDate || "").slice(0, 4),
            added: date(a.dateAdded || ""),
            modified: date(a.lastModifiedDate || ""),
            released: releaseDate(a.releaseDate || ""),
            length: a.durationInMillis ? time(a.durationInMillis / 1000) : "",
            trackNumber: a.trackNumber ? String(a.trackNumber) : "",
            discNumber: a.discNumber ? String(a.discNumber) : "",
            explicit: a.contentRating === "explicit" ? qsTr("Explicit") : "",
            lyrics: a.hasLyrics ? qsTr("Yes") : "",
            description: plain(a.description?.short || a.description?.standard || ""),
            editable: a.canEdit === undefined ? "" : a.canEdit ? qsTr("Yes") : qsTr("No"),
            // For sorting
            releaseDate: a.releaseDate || "",
            addedAt: (a.dateAdded || "").replace(/^1970.*/, ""),
            modifiedAt: (a.lastModifiedDate || "").replace(/^1970.*/, ""),
            track: (a.discNumber || 0) * 1000 + (a.trackNumber || 0)
        };
    }
}
