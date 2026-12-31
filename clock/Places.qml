pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// The time in other cities, and when the sun comes up there. It all comes from the time zones
// on your laptop, so it works offline.
Singleton {
    id: root

    readonly property int most: 5
    // Every zone there is: { zone, city, country, lat, lon }
    property var zones: []
    // The ones you picked, like "Asia/Tokyo"
    property var picked: []
    // Minutes ahead of UTC, by zone
    property var offsets: ({})
    readonly property date now: clock.date

    function cityOf(zone: string): string {
        return zone.split("/").pop().replace(/_/g, " ");
    }
    // "New York" is NY, "Tokyo" is TOK
    function shorten(city: string): string {
        const words = city.split(/[\s-]+/);
        return (words.length > 1 ? words.map(word => word[0]).join("").slice(0, 3) : city.slice(0, 3)).toUpperCase();
    }

    readonly property var list: picked.filter(zone => offsets[zone] !== undefined).map(zone => {
        const place = zones.find(one => one.zone === zone) ?? { zone, city: cityOf(zone), lat: NaN, lon: NaN };
        const offset = offsets[zone];
        // Shifted, so its UTC side reads as the time there
        const there = new Date(now.getTime() + offset * 60000);
        const minutes = there.getUTCHours() * 60 + there.getUTCMinutes();
        const sun = sunTimes(place.lat, place.lon, there, offset);
        const near = at => Math.min(Math.abs(minutes - at), 1440 - Math.abs(minutes - at)) <= 40;
        const up = sun.polar === "day" || (!sun.polar && minutes >= sun.rise && minutes < sun.set);
        const nextSun = sun.polar ? "" : minutes < sun.rise ? `Sunrise ${say(sun.rise)}` : minutes < sun.set ? `Sunset ${say(sun.set)}` : `Sunrise ${say(sun.rise)}`;
        const home = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
        return {
            zone, minutes, nextSun,
            city: place.city,
            short: shorten(place.city),
            ahead: offset + now.getTimezoneOffset(),
            days: Math.round((Date.UTC(there.getUTCFullYear(), there.getUTCMonth(), there.getUTCDate()) - home) / 86400000),
            sky: !sun.polar && (near(sun.rise) || near(sun.set)) ? "sunset" : up || sun.polar === "unknown" ? "sun" : "moon"
        };
    }).sort((a, b) => a.ahead - b.ahead)

    function say(minutes: int): string {
        return Prefs.time(minutes, false);
    }

    // The usual sunrise sum, good to a minute or two. In minutes, local time.
    function sunTimes(lat: real, lon: real, local: date, off: int): var {
        if (isNaN(lat) || isNaN(lon))
            return { polar: "unknown" };
        const rad = Math.PI / 180;
        const start = Date.UTC(local.getUTCFullYear(), 0, 0);
        const n = Math.floor((Date.UTC(local.getUTCFullYear(), local.getUTCMonth(), local.getUTCDate()) - start) / 86400000);
        const lngHour = lon / 15;

        const calc = rising => {
            const t = n + ((rising ? 6 : 18) - lngHour) / 24;
            const m = 0.9856 * t - 3.289;
            let l = m + 1.916 * Math.sin(m * rad) + 0.020 * Math.sin(2 * m * rad) + 282.634;
            l = ((l % 360) + 360) % 360;
            let ra = Math.atan(0.91764 * Math.tan(l * rad)) / rad;
            ra = ((ra % 360) + 360) % 360;
            ra = (ra + Math.floor(l / 90) * 90 - Math.floor(ra / 90) * 90) / 15;
            const sinDec = 0.39782 * Math.sin(l * rad);
            const cosDec = Math.cos(Math.asin(sinDec));
            const cosH = (Math.cos(90.833 * rad) - sinDec * Math.sin(lat * rad)) / (cosDec * Math.cos(lat * rad));
            if (cosH > 1)
                return "night";
            if (cosH < -1)
                return "day";
            const h = (rising ? 360 - Math.acos(cosH) / rad : Math.acos(cosH) / rad) / 15;
            const ut = (((h + ra - 0.06571 * t - 6.622 - lngHour) % 24) + 24) % 24;
            return Math.round(((ut * 60 + off) % 1440 + 1440) % 1440);
        };

        const rise = calc(true);
        const set = calc(false);
        if (typeof rise === "string")
            return {
                polar: rise
            };
        if (typeof set === "string")
            return {
                polar: set
            };
        return {
            rise: rise,
            set: set
        };
    }

    function search(text: string): var {
        const query = text.trim().toLowerCase();
        if (query === "")
            return [];
        return zones.filter(place => !picked.includes(place.zone)).map(place => {
            const city = place.city.toLowerCase();
            const score = city.startsWith(query) ? 0 : city.split(" ").some(word => word.startsWith(query)) ? 1 : place.country.toLowerCase() === query ? 2 : place.zone.toLowerCase().includes(query) ? 3 : -1;
            return { place, score };
        }).filter(match => match.score >= 0).sort((a, b) => a.score - b.score || a.place.city.localeCompare(b.place.city)).slice(0, 5).map(match => match.place);
    }
    function add(zone: string): void {
        if (picked.includes(zone) || picked.length >= most)
            return;
        picked = [...picked, zone];
        store.setText(JSON.stringify(picked));
        look();
    }
    function remove(zone: string): void {
        picked = picked.filter(one => one !== zone);
        store.setText(JSON.stringify(picked));
    }

    // `date` knows when the clocks change
    function look(): void {
        if (picked.length === 0)
            return;
        asker.running = false;
        asker.command = ["sh", "-c", "for z; do echo \"$z $(TZ=\"$z\" date +%z)\"; done", "sh", ...picked];
        asker.running = true;
    }
    Process {
        id: asker
        stdout: StdioCollector {
            onStreamFinished: {
                const next = Object.assign({}, root.offsets);
                for (const line of text.trim().split("\n")) {
                    const m = /^(\S+) ([+-])(\d\d)(\d\d)$/.exec(line);
                    if (m)
                        next[m[1]] = (m[2] === "-" ? -1 : 1) * (Number(m[3]) * 60 + Number(m[4]));
                }
                root.offsets = next;
            }
        }
    }
    // They only ever change on a quarter hour
    readonly property int quarter: Math.floor(now.getTime() / 900000)
    onQuarterChanged: look()

    Process {
        running: true
        // The second is where NixOS keeps it
        command: ["sh", "-c", "cat /usr/share/zoneinfo/zone.tab 2>/dev/null || cat /etc/zoneinfo/zone.tab"]
        stdout: StdioCollector {
            onStreamFinished: root.zones = root.read(text)
        }
    }
    function read(table: string): var {
        const degrees = (sign, d, m, s) => (sign === "-" ? -1 : 1) * (Number(d) + Number(m) / 60 + Number(s ?? 0) / 3600);
        return table.split("\n").filter(line => line !== "" && !line.startsWith("#")).map(line => {
            const [country, where, zone] = line.split("\t");
            const m = /^([+-])(\d\d)(\d\d)(\d\d)?([+-])(\d{3})(\d\d)(\d\d)?$/.exec(where);
            return m && zone ? { zone, country, city: cityOf(zone), lat: degrees(m[1], m[2], m[3], m[4]), lon: degrees(m[5], m[6], m[7], m[8]) } : null;
        }).filter(place => place !== null);
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    FileView {
        id: store
        path: Quickshell.statePath("cities.json")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            picked = JSON.parse(store.text());
        } catch (e) {}
        look();
    }
}
