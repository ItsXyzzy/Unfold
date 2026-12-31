pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services

// The timer, focus sessions and the stopwatch. They remember when they end rather than counting,
// so they stay right through a restart or a nap.
Singleton {
    id: root

    property real now: Date.now()

    component Run: QtObject {
        property real length: 0
        // When it ends, or 0 if it isn't running
        property real ends: 0
        // What was left when it was paused
        property real rest: 0
        readonly property bool running: ends > 0
        readonly property bool started: running || rest > 0
        readonly property real left: running ? Math.max(0, ends - root.now) : started ? rest : length
        readonly property real share: length > 0 ? Math.min(1, left / length) : 0

        function start(): void {
            root.now = Date.now();
            ends = root.now + (rest > 0 ? rest : length);
            rest = 0;
        }
        function pause(): void {
            if (!running)
                return;
            rest = Math.max(1, ends - Date.now());
            ends = 0;
        }
        function clear(): void {
            ends = 0;
            rest = 0;
        }
        function add(ms: real): void {
            if (running)
                ends += ms;
            else if (started)
                rest += ms;
            length += ms;
        }
    }

    // ---- Timer
    readonly property Run timer: Run { length: 5 * 60000 }
    property bool done: false

    function setTimer(ms: real): void {
        if (timer.started)
            return;
        done = false;
        timer.length = Math.max(5000, Math.min(24 * 3600000, ms));
        save();
    }
    function startTimer(ms: real): void {
        timer.clear();
        setTimer(ms);
        timer.start();
        save();
    }
    function toggleTimer(): void {
        done = false;
        timer.running ? timer.pause() : timer.start();
        save();
    }
    function addMinute(): void {
        timer.started ? timer.add(60000) : setTimer(timer.length + 60000);
        save();
    }
    function clearTimer(): void {
        timer.clear();
        done = false;
        save();
    }

    // ---- Focus: four rounds with short breaks between, then a long one
    readonly property Run session: Run { length: root.minutes.focus * 60000 }
    property bool focusing: false
    property string phase: "focus" // focus, short or long
    property int round: 0
    property var minutes: ({ focus: 25, short: 5, long: 15 })
    // Turns quiet on in the bell while you focus
    property bool hush: true
    // Goes on to the next part by itself
    property bool flows: true
    property bool chimes: true
    property string line: ""

    readonly property var parts: ["focus", "short", "focus", "short", "focus", "short", "focus", "long"]
    readonly property int part: phase === "long" ? 7 : phase === "short" ? round * 2 - 1 : round * 2

    function setMinutes(which: string, to: int): void {
        if (focusing)
            return;
        minutes = Object.assign({}, minutes, { [which]: Math.max(1, Math.min(120, to)) });
        session.length = minutes.focus * 60000;
        save();
    }
    function toggleFocus(): void {
        if (!focusing) {
            focusing = true;
            phase = "focus";
            round = 0;
            line = Lines.pick("focus");
            session.clear();
            session.length = minutes.focus * 60000;
            session.start();
        } else {
            session.running ? session.pause() : session.start();
        }
        save();
    }
    function stopFocus(): void {
        focusing = false;
        phase = "focus";
        round = 0;
        session.clear();
        session.length = minutes.focus * 60000;
        save();
    }
    // `finished` is false when you skipped, which doesn't count towards your history
    function nextPart(finished: bool): void {
        const was = phase;
        if (finished && was === "focus")
            History.add(session.length / 60000);
        if (was === "focus") {
            round++;
            phase = round >= 4 ? "long" : "short";
        } else {
            if (was === "long")
                round = 0;
            phase = "focus";
        }
        session.clear();
        session.length = minutes[phase] * 60000;
        line = Lines.pick(phase === "long" ? "cycle" : phase);
        turnedOff = false;
        // Before the message, or quiet would hide it
        shush();
        if (finished) {
            const next = `${minutes[phase]} minute${minutes[phase] === 1 ? "" : "s"}`;
            tell(phase === "focus" ? `Back to it, ${next}` : `${phase === "long" ? "Long break" : "Break"}, ${next}`, line, false);
            if (chimes)
                chime();
        }
        if (flows)
            session.start();
        save();
    }

    // Only ever turns off quiet if it was the one to turn it on
    property bool hushed: false
    // You turned it off yourself, so leave it until the next round
    property bool turnedOff: false
    readonly property bool wantsQuiet: hush && focusing && phase === "focus" && session.running && !turnedOff
    onWantsQuietChanged: shush()
    function shush(): void {
        if (wantsQuiet) {
            if (!Notices.quiet)
                hushing.restart();
            return;
        }
        hushing.stop();
        if (hushed) {
            hushed = false;
            Notices.quiet = false;
        }
        save();
    }
    Timer {
        id: hushing
        interval: 1500
        onTriggered: {
            if (root.wantsQuiet && !Notices.quiet) {
                root.hushed = true;
                Notices.quiet = true;
                root.save();
            }
        }
    }
    Connections {
        target: Notices
        function onQuietChanged(): void {
            if (!Notices.quiet && root.hushed) {
                root.hushed = false;
                root.turnedOff = true;
                root.save();
            }
        }
    }

    // ---- Stopwatch
    property real began: 0
    property real banked: 0
    property var laps: []
    readonly property bool watching: began > 0
    readonly property bool watched: watching || banked > 0

    function elapsed(): real {
        return banked + (watching ? Math.max(0, Date.now() - began) : 0);
    }
    function toggleWatch(): void {
        if (watching) {
            banked = elapsed();
            began = 0;
        } else {
            now = Date.now();
            began = now;
        }
        save();
    }
    function lap(): void {
        if (watching)
            laps = [...laps, elapsed()];
        save();
    }
    function clearWatch(): void {
        began = 0;
        banked = 0;
        laps = [];
        save();
    }

    // ---- What the bar shows. Whatever ends first leads, and the rest get a small square each.
    readonly property var live: {
        const list = [];
        if (done)
            list.push({ key: "timer", hue: "pink", text: "00:00", share: 1, running: true, done: true, order: -1 });
        else if (timer.started)
            list.push({ key: "timer", hue: "pink", text: clock(timer.left), share: timer.share, running: timer.running, order: timer.left });
        if (focusing)
            list.push({ key: "focus", hue: phase === "focus" ? "violet" : "green", text: clock(session.left), share: session.share, running: session.running, order: session.left });
        if (watched) {
            const ms = banked + (watching ? Math.max(0, now - began) : 0);
            list.push({ key: "watch", hue: "blue", text: clock(Math.floor(ms / 1000) * 1000), share: ms % 60000 / 60000, running: watching, rises: true, order: 1e12 });
        }
        return list.sort((a, b) => (b.running ? 1 : 0) - (a.running ? 1 : 0) || a.order - b.order);
    }
    readonly property var lead: live[0] ?? null
    function find(key: string): var {
        return live.find(item => item.key === key) ?? null;
    }

    // Pause or carry on with whatever the bar's showing
    function toggle(): void {
        if (!lead)
            return;
        if (lead.done)
            clearTimer();
        else if (lead.key === "timer")
            toggleTimer();
        else if (lead.key === "focus")
            toggleFocus();
        else
            toggleWatch();
    }

    // Rounds up, so it says 00:01 until it's really over
    function clock(ms: real): string {
        const s = Math.ceil(ms / 1000);
        const two = n => String(n).padStart(2, "0");
        const rest = `${two(Math.floor(s / 60) % 60)}:${two(s % 60)}`;
        return s < 6000 ? `${two(Math.floor(s / 60))}:${two(s % 60)}` : `${Math.floor(s / 3600)}:${rest}`;
    }
    // Four digits. Hours and minutes once minutes and seconds won't fit.
    function digits(ms: real): string {
        const s = Math.ceil(ms / 1000);
        const [a, b] = s < 6000 ? [Math.floor(s / 60), s % 60] : [Math.floor(s / 3600), Math.floor(s / 60) % 60];
        return String(a).padStart(2, "0") + String(b).padStart(2, "0");
    }
    // "10", "90s", "1h30", "2h", "1:30" for a minute and a half. 0 if it's none of those.
    function parse(text: string): real {
        const t = text.trim().toLowerCase().replace(/\s+/g, "");
        let m = /^(\d{1,3}):(\d{2})$/.exec(t);
        if (m)
            return (Number(m[1]) * 60 + Number(m[2])) * 1000;
        m = /^(\d+(?:\.\d+)?)(m|min|mins|minutes?)?$/.exec(t);
        if (m)
            return Number(m[1]) * 60000;
        // The m can go missing after an hour, like 1h30
        m = /^(?:(\d+)h(?:ours?|rs?)?(?:(\d+)$)?)?(?:(\d+)m(?:ins?|inutes?)?)?(?:(\d+)s(?:ecs?|econds?)?)?$/.exec(t);
        return m ? (Number(m[1] ?? 0) * 3600 + Number(m[2] ?? m[3] ?? 0) * 60 + Number(m[4] ?? 0)) * 1000 : 0;
    }

    function tell(title: string, body: string, urgent: bool): void {
        Quickshell.execDetached(["notify-send", "-a", "unfold", "-i", "clock", "-u", urgent ? "critical" : "normal", title, body]);
    }
    function chime(): void {
        Quickshell.execDetached(["sh", "-c", "for f in /usr/share /run/current-system/sw/share; do f=$f/sounds/freedesktop/stereo/complete.oga; [ -f \"$f\" ] && { pw-play \"$f\" || paplay \"$f\"; exit; }; done"]);
    }

    Timer {
        running: root.timer.running || root.session.running || root.watching
        repeat: true
        interval: 200
        triggeredOnStart: true
        onTriggered: {
            root.now = Date.now();
            if (root.timer.running && root.now >= root.timer.ends) {
                root.timer.clear();
                root.done = true;
                root.save();
                // Gets through even if you're focusing
                root.tell("Time's up", `Your ${root.clock(root.timer.length)} timer is done`, Notices.quiet);
                root.chime();
            }
            if (root.session.running && root.now >= root.session.ends)
                root.nextPart(true);
        }
    }

    // ---- From the keyboard: qs -p ~/Github/unfold ipc call clock open timer
    signal asked(page: string)
    IpcHandler {
        target: "clock"
        // calendar, timer, focus, stopwatch, world or soon
        function open(page: string): void {
            root.asked(({ calendar: "cal", stopwatch: "watch" })[page] ?? page);
        }
        function timer(length: string): void {
            const ms = root.parse(length);
            if (ms > 0)
                root.startTimer(ms);
        }
        function focus(): void {
            root.toggleFocus();
        }
        function pause(): void {
            root.toggle();
        }
    }

    // ---- Remembering it all
    property bool ready: false
    function save(): void {
        if (ready)
            saving.restart();
    }
    Timer {
        id: saving
        interval: 300
        onTriggered: store.setText(JSON.stringify({
            timer: { length: root.timer.length, ends: root.timer.ends, rest: root.timer.rest },
            session: { length: root.session.length, ends: root.session.ends, rest: root.session.rest },
            focusing: root.focusing, phase: root.phase, round: root.round, minutes: root.minutes, line: root.line,
            hush: root.hush, flows: root.flows, chimes: root.chimes, hushed: root.hushed,
            began: root.began, banked: root.banked, laps: root.laps
        }))
    }
    FileView {
        id: store
        path: Quickshell.statePath("clock.json")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            const kept = JSON.parse(store.text());
            for (const key of ["focusing", "phase", "round", "minutes", "line", "hush", "flows", "chimes", "hushed", "began", "banked", "laps"])
                if (kept[key] !== undefined)
                    root[key] = kept[key];
            for (const key of ["timer", "session"])
                for (const part of ["length", "ends", "rest"])
                    root[key][part] = kept[key][part];
        } catch (e) {}
        ready = true;
        shush();
    }
}
