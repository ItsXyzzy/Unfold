pragma Singleton

import Quickshell
import QtQuick
import qs.core

// Lyrics from lrclib.net, a free lyrics library with no account or key.
// It's sent the track's name, artist, album and length, while music plays or the media section is open.
Singleton {
    id: root

    readonly property string host: "https://lrclib.net/api"

    // looking, found, instrumental, none, failed
    property string state: "looking"
    // Each line is { at, text }. Without timings, `at` is -1.
    property var lines: []
    property bool synced: false

    readonly property int current: {
        if (!synced)
            return -1;
        // A touch early, so a line is up as it's sung
        const now = Media.position + 0.2;
        let at = -1;
        for (let i = 0; i < lines.length && lines[i].at <= now; i++)
            at = i;
        return at;
    }

    readonly property string track: [Media.title, Media.artist, Math.round(Media.length)].join("\n")
    onTrackChanged: {
        if (wanted)
            clear();
    }
    readonly property bool wanted: Theme.lyrics && (Media.opened > 0 || (Theme.lively && Media.playing))
    onWantedChanged: if (wanted && track !== shown) clear()

    property string shown: ""
    property var known: ({})

    function clear(): void {
        state = "looking";
        settle.restart();
    }
    // Players send a new track in pieces, so wait for all of them
    Timer {
        id: settle
        interval: 350
        onTriggered: if (root.wanted) root.look()
    }

    // Players only say where they are when asked. Lyrics need it more often than the time does.
    Timer {
        running: root.wanted && root.synced && root.state === "found" && Media.playing
        interval: Media.opened > 0 ? 120 : 250
        repeat: true
        onTriggered: Media.player?.positionChanged()
    }

    function look(): void {
        const key = track;
        shown = key;
        if (known[key]) {
            show(known[key]);
            return;
        }
        const title = Media.player?.trackTitle ?? "";
        const artist = (Media.player?.trackArtist ?? "").replace(/ - Topic$/, "");
        const album = Media.player?.trackAlbum ?? "";
        const length = Media.length;
        if (title === "") {
            show({ state: "none" });
            return;
        }

        const finish = answer => {
            if (answer.state !== "failed")
                known[key] = answer;
            // Ignore answers for a track that's already gone
            if (key === track)
                show(answer);
        };
        const search = fallback => {
            // "Song (Official Video)" and "Song - 2011 Remaster" are both just "Song"
            const plain = title.replace(/\s*[(\[][^)\]]*(official|video|audio|lyric|visuali[sz]er|remaster|4k|hd)[^)\]]*[)\]]/gi, "").replace(/\s+-\s+[^-]*remaster.*$/i, "").trim() || title;
            // Videos tend to put "Artist - Song" in the title
            const query = artist === "" || plain.includes(" - ") ? { q: plain.replace(" - ", " ") } : { track_name: plain, artist_name: artist };
            get("search", query, (status, results) => {
                if (status !== 200) {
                    finish(fallback ?? { state: "failed" });
                    return;
                }
                // The wrong length means a different version, and its timings would be off
                const fits = results.filter(r => !(length > 0) || Math.abs(r.duration - length) <= 3);
                const best = fits.find(r => r.syncedLyrics) ?? fits.find(r => r.plainLyrics) ?? fits[0];
                finish(best?.syncedLyrics || !fallback ? parse(best) : fallback);
            });
        };

        if (artist === "") {
            search(null);
            return;
        }
        const exact = { track_name: title, artist_name: artist };
        if (album !== "")
            exact.album_name = album;
        if (length >= 1 && length <= 3600)
            exact.duration = Math.round(length);
        get("get", exact, (status, result) => {
            if (status !== 200)
                search(null);
            else if (result.syncedLyrics || result.instrumental)
                finish(parse(result));
            else
                search(parse(result));
        });
    }

    function get(what: string, query: var, done: var): void {
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE)
                return;
            let body = null;
            try {
                body = JSON.parse(request.responseText);
            } catch (e) {}
            done(body === null ? 0 : request.status, body);
        };
        request.open("GET", `${host}/${what}?${Object.entries(query).map(([k, v]) => `${k}=${encodeURIComponent(v)}`).join("&")}`);
        request.send();
    }

    function parse(result: var): var {
        if (!result)
            return { state: "none" };
        if (result.syncedLyrics) {
            const timed = [];
            for (const line of result.syncedLyrics.split("\n")) {
                const text = line.replace(/\[[^\]]*\]/g, "").trim();
                // A line that repeats can carry more than one time
                const stamps = /\[(\d+):(\d+(?:\.\d+)?)\]/g;
                let stamp;
                while ((stamp = stamps.exec(line)) !== null)
                    timed.push({ at: Number(stamp[1]) * 60 + Number(stamp[2]), text: text || "..." });
            }
            timed.sort((a, b) => a.at - b.at);
            if (timed.length > 0)
                return { state: "found", synced: true, lines: timed };
        }
        if (result.instrumental)
            return { state: "instrumental" };
        if (result.plainLyrics)
            return { state: "found", synced: false, lines: result.plainLyrics.trim().split("\n").map(text => ({ at: -1, text: text.trim() })) };
        return { state: "none" };
    }

    function show(answer: var): void {
        synced = answer.synced ?? false;
        lines = answer.lines ?? [];
        state = answer.state;
    }
}
