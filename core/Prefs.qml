pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// How the bar looks and where things sit. Type !settings in the launcher to change it.
// It tells Theme.qml what to do. Theme never asks.
Singleton {
    id: root

    readonly property var usual: ({
            tiles: "smoke",
            apps: "match",
            icons: "black",
            paper: "stays",
            behind: "none",
            numbers: "numbers",
            where: "top",
            middle: "clock",
            bar: "stays",
            speed: "normal",
            clock: "minutes",
            hidden: []
        })
    // Yours, not the look's, so "Back to normal" leaves them be. New installs go by the system's language.
    readonly property var local: {
        const here = Qt.locale();
        return {
            hours: /ap/i.test(here.timeFormat(Locale.ShortFormat)) ? "12" : "24",
            week: here.firstDayOfWeek === Locale.Sunday ? "sunday" : "monday",
            units: here.measurementSystem === Locale.ImperialUSSystem ? "us" : "metric"
        };
    }

    // smoke, glass, black or white
    property string tiles: usual.tiles
    // What kitty, Thunar, Discord and Zen are made of: match for the same as the tiles, or smoke
    property string apps: usual.apps
    // What apps look like: black, or colour for the ones in your icon theme
    property string icons: usual.icons
    // stays, or sun to change the wallpaper through the day
    property string paper: usual.paper
    // none, or strip for one long bar behind the tiles
    property string behind: usual.behind
    // What workspaces show: numbers, dots or kanji
    property string numbers: usual.numbers
    // top or bottom
    property string where: usual.where
    // clock or workspaces
    property string middle: usual.middle
    // stays, or tucks away until you want it
    property string bar: usual.bar
    // calm, normal or quick
    property string speed: usual.speed
    // minutes or seconds
    property string clock: usual.clock
    // 24 or 12
    property string hours: "24"
    // monday or sunday
    property string week: "monday"
    // metric or us
    property string units: "metric"
    // Tiles you don't want: weather, vitals, media, notes, bluetooth, battery
    property var hidden: usual.hidden

    readonly property bool strip: behind === "strip"
    // At the bottom of the screen, where everything unfolds upwards
    readonly property bool low: where === "bottom"
    readonly property bool tucks: bar === "tucks"
    readonly property bool seconds: clock === "seconds"
    readonly property bool halves: hours === "12"
    readonly property bool us: units === "us"
    readonly property bool dots: numbers === "dots"
    readonly property real pace: ({ calm: 1.6, quick: 0.6 })[speed] ?? 1
    onTilesChanged: Theme.tiles = tiles
    onPaceChanged: Theme.speed = pace

    // Minutes past midnight, as "18:42" or "6:42 pm". `short` leaves out the pm.
    function time(minutes: int, short: bool): string {
        const h = Math.floor(minutes / 60) % 24;
        const m = String(minutes % 60).padStart(2, "0");
        return !halves ? `${String(h).padStart(2, "0")}:${m}` : `${h % 12 || 12}:${m}${short ? "" : h < 12 ? " am" : " pm"}`;
    }
    function timeOf(date: date, short: bool): string {
        return time(date.getHours() * 60 + date.getMinutes(), short);
    }

    // What the settings show, in order. Saved looks have a page of their own after these.
    readonly property var pages: ["Look", "Bar", "Time", "Saved"]
    readonly property var rows: [
        { page: "Look", key: "tiles", name: "Tiles", options: [["smoke", "Smoke"], ["glass", "Glass"], ["black", "Black"], ["white", "White"]] },
        { page: "Look", key: "apps", name: "Themed apps", options: [["match", "Match the tiles"], ["smoke", "Always smoke"]] },
        { page: "Look", key: "icons", name: "App icons", options: [["black", "Black"], ["colour", "Colour"]] },
        { page: "Look", key: "behind", name: "Behind them", options: [["none", "Nothing"], ["strip", "One strip"]] },
        { page: "Look", key: "numbers", name: "Workspaces", options: [["numbers", "1 2 3"], ["dots", "Dots"], ["kanji", "一二三"]] },
        { page: "Look", key: "paper", name: "Wallpaper", options: [["stays", "Stays put"], ["sun", "Follows the sun"]] },
        { page: "Look", key: "speed", name: "Animations", options: [["calm", "Calm"], ["normal", "Normal"], ["quick", "Quick"]] },
        { page: "Look", key: "", name: "Or just", options: [["surprise", "Surprise me"], ["reset", "Back to normal"]] },
        { page: "Bar", key: "where", name: "Where", options: [["top", "Top"], ["bottom", "Bottom"]] },
        { page: "Bar", key: "middle", name: "In the middle", options: [["clock", "Clock"], ["workspaces", "Workspaces"]] },
        { page: "Bar", key: "bar", name: "The bar", options: [["stays", "Stays put"], ["tucks", "Tucks away"]] },
        { page: "Bar", key: "hidden", name: "Show", options: [["weather", "", "cloud"], ["vitals", "", "chip"], ["media", "", "music"], ["notes", "", "pencil"], ["bluetooth", "", "bluetooth"], ["battery", "", "battery"]] },
        { page: "Time", key: "hours", name: "Clock", options: [["24", "18:42"], ["12", "6:42 pm"]] },
        { page: "Time", key: "clock", name: "Clock shows", options: [["minutes", "Minutes"], ["seconds", "Seconds"]] },
        { page: "Time", key: "week", name: "Week starts", options: [["monday", "Monday"], ["sunday", "Sunday"]] },
        { page: "Time", key: "units", name: "Weather", options: [["metric", "°C, km/h"], ["us", "°F, mph"]] }
    ]

    function shows(tile: string): bool {
        return !hidden.includes(tile);
    }
    // Whether an option is the one in use
    function on(key: string, option: string): bool {
        return key === "hidden" ? shows(option) : key !== "" && root[key] === option;
    }
    function choose(key: string, option: string): void {
        if (key === "hidden")
            put({ hidden: shows(option) ? [...hidden, option] : hidden.filter(tile => tile !== option) });
        else if (option === "surprise")
            surprise();
        else if (option === "reset")
            put(usual);
        else
            put({ [key]: option });
    }

    // Shuffles the look, but leaves alone what's shown and how it behaves
    function surprise(): void {
        const before = JSON.stringify(all());
        for (let tries = 0; tries < 20 && JSON.stringify(all()) === before; tries++) {
            const next = {};
            for (const key of ["tiles", "behind", "numbers", "middle"]) {
                const options = rows.find(row => row.key === key).options;
                next[key] = options[Math.floor(Math.random() * options.length)][0];
            }
            put(next);
        }
    }

    function all(): var {
        return { tiles, apps, icons, paper, behind, numbers, where, middle, bar, speed, clock, hours, week, units, hidden };
    }
    function put(some: var): void {
        // Tiles slide to their new places, but only when it's you moving them
        moving = true;
        moved.restart();
        fill(some);
        store.setText(JSON.stringify(all()));
    }
    // Anything it doesn't recognise is left as it was
    function fill(some: var): void {
        for (const row of rows) {
            if (row.key === "" || some[row.key] === undefined)
                continue;
            if (row.key === "hidden") {
                if (Array.isArray(some.hidden))
                    hidden = some.hidden.filter(tile => row.options.some(one => one[0] === tile));
            } else if (row.options.some(one => one[0] === some[row.key])) {
                root[row.key] = some[row.key];
            }
        }
    }

    property bool moving: false
    Timer {
        id: moved
        interval: 700 * root.pace
        onTriggered: root.moving = false
    }

    // Read before anything's drawn, so the bar starts out right
    FileView {
        id: store
        path: Quickshell.statePath("settings.json")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            fill(JSON.parse(store.text()));
        } catch (e) {
            // Nothing saved yet
            fill(local);
        }
    }
}
