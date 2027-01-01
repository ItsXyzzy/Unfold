pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.clock
import qs.core
import qs.lock
import qs.overview
import qs.parts
import qs.services

// What the launcher can find: apps, commands and sums.
Singleton {
    id: root

    // qs -p ~/unfold ipc call launcher toggle
    signal toggled
    // What to go straight to once it's open: "clips", "settings", "looks", or nothing
    property string wants: ""
    IpcHandler {
        target: "launcher"
        function toggle(): void {
            root.wants = "";
            root.toggled();
        }
        function clipboard(): void {
            root.wants = "clips";
            root.toggled();
        }
        function settings(): void {
            root.wants = "settings";
            root.toggled();
        }
        function looks(): void {
            root.wants = "looks";
            root.toggled();
        }
    }

    // Opens the clock on a page, once the launcher's out of the way
    function later(page: string): void {
        opening.page = page;
        opening.restart();
    }
    Timer {
        id: opening
        property string page
        interval: 200
        onTriggered: Chrono.asked(page)
    }

    // The same for the notes
    Timer {
        id: jotting
        interval: 200
        onTriggered: Notes.asked()
    }

    // How often each app gets opened, so the ones you use get the big tiles
    property var counts: ({})
    FileView {
        id: store
        path: Quickshell.statePath("launches.json")
        printErrors: false
        onLoaded: {
            try {
                root.counts = JSON.parse(text());
            } catch (e) {}
        }
    }

    // Until it's learned what you use, everyday apps go first
    readonly property var everyday: ["WebBrowser", "TerminalEmulator", "FileManager", "IDE", "TextEditor", "Music", "Player", "InstantMessaging", "Chat", "Email", "Game", "Settings"]

    readonly property var apps: DesktopEntries.applications.values.filter(entry => !entry.noDisplay && entry.name !== "").map(entry => {
        const rank = everyday.findIndex(kind => entry.categories.includes(kind));
        const mark = Marks.on ? Marks.app(entry) : null;
        return {
            key: entry.id,
            name: entry.name,
            icon: mark ? mark.logo : Quickshell.iconPath(entry.icon, true),
            glyph: mark ? mark.glyph : "",
            // By name, so a change of colours doesn't rebuild the whole list
            hue: Theme.hueFor(entry.name),
            words: [entry.genericName, ...entry.keywords].join(" ").toLowerCase(),
            seed: rank < 0 ? 0 : (everyday.length - rank) / 100,
            verb: "Enter to open",
            run: () => open(entry)
        };
    })
    // "!" lists these on their own, in this order
    readonly property var commands: [
        ["Clipboard", "clips", "yellow", "copy paste history", "clips"],
        ["Screenshot", "camera", "violet", "capture picture grab", () => Capture.startSoon(false)],
        ["Record screen", "film", "pink", "capture video recording stop", () => Capture.recording ? Capture.stop() : Capture.startSoon(true)],
        ["Overview", "layers", "blue", "workspaces windows expose move", () => Overview.later()],
        ["Wallpaper", "picture", "violet", "background picture colours colors", "wallpapers"],
        ["Settings", "sliders", "blue", "bar preferences options tiles look", "settings"],
        ["Saved looks", "clips", "green", "themes codes share", "looks"],
        ["Welcome", "flag", "green", "hello help keys tour start", () => Hello.show()],
        ["Notes", "pencil", "yellow", "write jot remember note", () => jotting.restart()],
        ["Timer", "timer", "pink", "clock countdown alarm", () => later("timer")],
        ["Focus", "focus", "violet", "clock pomodoro study", () => later("focus")],
        ["Stopwatch", "watch", "blue", "clock laps", () => later("watch")],
        ["World clocks", "world", "yellow", "time zone city", () => later("world")],
        ["Lock", "lock", "orange", "screen", () => Locker.lock()],
        ["Sleep", "moon", "violet", "suspend", () => Locker.sleep()],
        ["Restart", "restart", "orange", "reboot", ["systemctl", "reboot"], true],
        ["Shut down", "power", "red", "power off shutdown", ["systemctl", "poweroff"], true],
        ["Mute", "muted", "blue", "sound volume unmute", ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]],
        ["Empty clipboard", "clear", "red", "clear history delete forget", () => Clips.empty(), true]
    ].map(([name, glyph, hue, words, command, confirm]) => ({
        key: "command:" + name,
        name, glyph, hue, words,
        icon: "",
        seed: 0,
        // Things you can't take back need Enter twice
        confirm: confirm ?? false,
        // Some open inside the launcher instead
        opens: typeof command === "string" ? command : "",
        verb: typeof command === "string" ? "Enter to open" : "Enter to run",
        run: () => typeof command === "function" ? command() : Quickshell.execDetached(command)
    }))
    readonly property var everything: [...apps, ...commands]

    function used(item: var): real {
        return (counts[item.key] ?? 0) + item.seed;
    }
    readonly property var ranked: [...apps].sort((a, b) => used(b) - used(a) || a.name.localeCompare(b.name))

    // Lower is better, -1 is no match
    function score(item: var, query: string): int {
        const name = item.name.toLowerCase();
        if (name.startsWith(query))
            return 0;
        if (name.split(/[\s-]+/).some(word => word.startsWith(query)))
            return 1;
        if (item.words.split(/[\s;]+/).some(word => word.startsWith(query)))
            return 2;
        return query.length > 1 && name.includes(query) ? 3 : -1;
    }
    function search(text: string): var {
        const query = text.trim().toLowerCase();
        if (query.startsWith("!")) {
            const rest = query.slice(1).trim();
            return commands.map((item, i) => ({ item, i, score: rest === "" ? 0 : score(item, rest) })).filter(m => m.score >= 0).sort((a, b) => a.score - b.score || a.i - b.i).map(m => m.item);
        }
        return everything.map(item => ({ item, score: score(item, query) })).filter(m => m.score >= 0).sort((a, b) => a.score - b.score || used(b.item) - used(a.item) || a.item.name.localeCompare(b.item.name)).map(m => m.item);
    }

    function open(entry: var): void {
        const terminal = Quickshell.env("TERMINAL") || "kitty";
        Quickshell.execDetached({
            command: entry.runInTerminal ? [terminal, "-e", ...entry.command] : entry.command,
            workingDirectory: entry.workingDirectory || Quickshell.env("HOME")
        });
    }
    function run(item: var): void {
        if (apps.includes(item)) {
            counts = Object.assign({}, counts, { [item.key]: (counts[item.key] ?? 0) + 1 });
            store.setText(JSON.stringify(counts));
        }
        item.run();
    }

    // A sum, a shell command after ">", or nothing
    function special(text: string): var {
        const query = text.trim();
        if (query.startsWith(">")) {
            const line = query.slice(1).trim();
            return line === "" ? null : {
                key: "special", name: line, icon: "", glyph: "terminal", hue: "green", verb: "Enter to run",
                run: () => Quickshell.execDetached(["sh", "-c", line])
            };
        }
        // "!timer 10", or 90s, or 1h30
        const wait = /^!\s*(t[a-z]*)\s+(.+)$/i.exec(query);
        const ms = wait && "timer".startsWith(wait[1].toLowerCase()) ? Chrono.parse(wait[2]) : 0;
        if (ms > 0)
            return {
                key: "special", name: Chrono.clock(ms), icon: "", glyph: "timer", hue: "pink", verb: "Enter to start",
                run: () => Chrono.startTimer(ms)
            };
        // "!note buy milk"
        const jot = /^!\s*(n[a-z]*)\s+(\S.*)$/i.exec(query);
        if (jot && "notes".startsWith(jot[1].toLowerCase()))
            return {
                key: "special", name: jot[2], icon: "", glyph: "pencil", hue: "yellow", verb: "Enter to keep it",
                run: () => Notes.add(jot[2])
            };
        // Someone's look, like "glass-strip-dots-night"
        if (/^[a-z]+-[a-z-]+$/i.test(query) && Looks.read(query))
            return {
                key: "special", name: "Try this look", icon: "", glyph: "sliders", hue: "violet", verb: "Enter to put it on",
                opens: "look:" + query, run: () => {}
            };
        const answer = sum(query);
        return answer === null ? null : {
            key: "special", name: answer, icon: "", glyph: "calculator", hue: "yellow", verb: "Enter to copy",
            run: () => Quickshell.clipboardText = answer
        };
    }

    // Works sums out by hand, so nothing you type ever runs as code
    function sum(text: string): var {
        const line = text.replace(/\s+/g, "").replace(/[x×]/g, "*").replace(/÷/g, "/").replace(/,/g, "");
        if (!/\d/.test(line) || !/\d[%)]*[-+*\/^%]|\(/.test(line) || /[^\d.+\-*\/^%()]/.test(line))
            return null;
        let at = 0;
        function part() {
            if (line[at] === "-") {
                at++;
                return -power();
            }
            if (line[at] === "(") {
                at++;
                const inside = plus();
                if (line[at++] !== ")")
                    return NaN;
                return inside;
            }
            const digits = /^(\d+\.?\d*|\.\d+)/.exec(line.slice(at));
            if (!digits)
                return NaN;
            at += digits[0].length;
            return Number(digits[0]);
        }
        function percent() {
            let value = part();
            // "50%" is a half, but "7%3" is what's left over
            while (line[at] === "%" && !/[\d(.]/.test(line[at + 1] ?? "")) {
                value /= 100;
                at++;
            }
            return value;
        }
        function power() {
            const base = percent();
            if (line[at] !== "^")
                return base;
            at++;
            return Math.pow(base, power());
        }
        function times() {
            let value = power();
            while (line[at] === "*" || line[at] === "/" || line[at] === "%") {
                const sign = line[at++];
                const next = power();
                value = sign === "*" ? value * next : sign === "/" ? value / next : value % next;
            }
            return value;
        }
        function plus() {
            let value = times();
            while (line[at] === "+" || line[at] === "-")
                value = line[at++] === "+" ? value + times() : value - times();
            return value;
        }
        const answer = plus();
        return at === line.length && isFinite(answer) ? String(Number(answer.toPrecision(12))) : null;
    }
}
