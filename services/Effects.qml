pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import Qt.labs.folderlistmodel

// Easy Effects, over the same socket its own command line uses.
// Changes are live. Saved presets are never written to, so loading one again undoes them.
// It comes with a few of its own, in extras/easyeffects.
Singleton {
    id: root

    // Only connected while the media section is open
    property bool listening: false
    onListeningChanged: {
        starting = 0;
        settling = false;
        state = "waiting";
        socket.connected = listening;
        if (listening)
            patience.restart();
    }

    // waiting, away (not running), missing (no equalizer in the preset), old (too old to control), ready
    property string state: "waiting"
    readonly property bool connected: socket.connected
    readonly property bool ready: state === "ready"

    property string preset: ""
    property int instance: 0
    property bool bypassed: false
    property bool allBypassed: false
    readonly property bool on: ready && !bypassed && !allBypassed

    // Sorted from low to high. `index` is the band's number in Easy Effects.
    property var bands: []
    property var gains: []
    // How many dB the top of the curve stands for
    property real range: 12

    readonly property var presets: {
        const names = [];
        for (let i = 0; i < files.count; i++)
            names.push(files.get(i, "fileBaseName"));
        return names;
    }
    readonly property string folder: `${Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share"}/easyeffects/output`
    FolderListModel {
        id: files
        folder: `file://${root.folder}`
        nameFilters: ["*.json"]
        showDirs: false
        caseSensitive: false
    }

    // Replies come back in the order they were asked for, one per line
    property var waiting: []

    function ask(questions: var): void {
        waiting = [...waiting, ...questions.map(q => q[1])];
        socket.write(questions.map(q => q[0] + "\n").join(""));
        socket.flush();
    }
    function tell(message: string): void {
        socket.write(message + "\n");
        socket.flush();
    }
    function path(property: string): string {
        return `output:equalizer:${instance}:${property}`;
    }

    function read(): void {
        const found = [];
        ask([
            // The bypass reply has no line ending, so it arrives stuck to the front of the next one
            ["get_global_bypass\nget_last_loaded_preset:output", reply => {
                allBypassed = reply.charAt(0) === "1";
                preset = reply.slice(1);
            }],
            ...[0, 1, 2, 3].map(id => [`get_property:output:equalizer:${id}:numBands`, reply => {
                if (!reply.startsWith("error"))
                    found.push([id, parseInt(reply)]);
                if (id < 3)
                    return;
                if (found.length === 0)
                    lacking();
                else
                    readBands(found[0][0], found[0][1]);
            }])
        ]);
    }

    // Every effect that could be in use, to tell an empty setup from someone's own
    readonly property var others: ["autogain", "autotune", "bass_enhancer", "bass_loudness", "compressor", "convolver", "crossfeed", "crosstalk_canceller", "crusher", "crystalizer", "deepfilternet", "deesser", "delay", "echo_canceller", "exciter", "expander", "filter", "gate", "harmonizer", "level_meter", "limiter", "loudness", "maximizer", "midside_equalizer", "multiband_compressor", "multiband_gate", "multiband_limiter", "pitch", "preamp", "reverb", "rnnoise", "speex", "stereo_tools", "voice_suppressor"]

    // Nothing set up yet means nothing to lose, so start with Flat. Otherwise wait to be asked.
    function lacking(): void {
        if (settling || preset !== "") {
            state = "missing";
            return;
        }
        let used = false;
        const last = others.length * 2 - 1;
        ask([...others.map(name => `get_property:output:${name}:0:bypass`), ...others.map(name => `get_property:output:${name}:1:bypass`)].map((question, i) => [question, reply => {
            used = used || !reply.startsWith("error");
            if (i < last)
                return;
            if (used)
                state = "missing";
            else
                begin();
        }]));
    }

    // Loads the plainest of our own
    property bool settling: false
    function begin(): void {
        settling = true;
        bring(true);
    }

    // Copies ours in the first time, and again if they're needed. Never over a file that's there.
    function bring(needed: bool): void {
        bringing.needed = needed;
        bringing.running = true;
    }
    Process {
        id: bringing
        property bool needed: false
        command: ["sh", "-c", `
            [ "$4" = no ] && [ -e "$3" ] && exit
            mkdir -p "$2" && for file in "$1"/*.json; do
                [ -e "$2/\${file##*/}" ] || cp "$file" "$2/"
            done && mkdir -p "\${3%/*}" && touch "$3"`, "sh", Quickshell.shellPath("extras/easyeffects"), root.folder, Quickshell.statePath("equalizer"), needed ? "yes" : "no"]
        onExited: {
            // A folder that wasn't there at the start is never looked at again, unless it's set again
            if (files.count === 0) {
                files.folder = "";
                files.folder = `file://${root.folder}`;
            }
            if (!root.connected)
                return;
            if (needed)
                root.load("Flat");
            else
                root.read();
        }
    }

    function readBands(id: int, count: int): void {
        instance = id;
        const heard = [];
        const questions = [[`get_property:${path("bypass")}`, reply => bypassed = reply === "true"]];
        for (let i = 0; i < count; i++) {
            questions.push([`get_property:${path(`left:band${i}Frequency`)}`, reply => heard.push({ index: i, hz: parseFloat(reply), gain: 0 })]);
            questions.push([`get_property:${path(`left:band${i}Gain`)}`, reply => {
                heard[i].gain = parseFloat(reply);
                if (i === count - 1)
                    settle(heard);
            }]);
        }
        ask(questions);
    }

    function settle(heard: var): void {
        // Single bands can only be reached from version 8.2.8
        if (heard.some(b => isNaN(b.hz) || isNaN(b.gain))) {
            state = "old";
            return;
        }
        heard.sort((a, b) => a.hz - b.hz);
        range = Math.max(12, ...heard.map(b => Math.ceil(Math.abs(b.gain))));
        bands = heard;
        gains = heard.map(b => b.gain);
        state = "ready";
    }

    function setGain(at: int, db: real): void {
        const value = Math.max(-range, Math.min(range, Math.round(db * 2) / 2));
        if (!ready || gains[at] === value)
            return;
        const next = [...gains];
        next[at] = value;
        gains = next;
        // Both sides, for presets that split left and right
        tell(`set_property:${path(`left:band${bands[at].index}Gain`)}:${value}\nset_property:${path(`right:band${bands[at].index}Gain`)}:${value}`);
    }
    function flatten(): void {
        for (let i = 0; i < bands.length; i++)
            setGain(i, 0);
    }

    function toggle(): void {
        if (!ready)
            return;
        const off = on;
        if (!off && allBypassed) {
            allBypassed = false;
            tell("global_bypass:0");
        }
        bypassed = off;
        tell(`set_property:${path("bypass")}:${off}`);
    }

    function load(name: string): void {
        preset = name;
        tell(`load_preset:output:${name}`);
        reread.restart();
    }
    function step(by: int): void {
        if (presets.length === 0)
            return;
        const at = presets.indexOf(preset);
        load(presets[at < 0 ? 0 : (at + by + presets.length) % presets.length]);
    }

    // Starts it when it isn't running, or adds an equalizer when there isn't one
    function open(): void {
        if (connected) {
            begin();
        } else {
            starting = 12;
            state = "waiting";
            Quickshell.execDetached(["easyeffects", "--service-mode"]);
            retry.restart();
        }
    }

    property int starting: 0
    Timer {
        id: retry
        interval: 700
        repeat: true
        onTriggered: {
            if (root.connected || !root.listening || root.starting-- <= 0) {
                stop();
                if (!root.connected)
                    root.state = "away";
                return;
            }
            socket.connected = true;
        }
    }
    // Gives a new preset a moment to land
    Timer {
        id: reread
        interval: 250
        onTriggered: if (root.connected) root.read()
    }
    // Versions too old to answer would leave it waiting forever
    Timer {
        id: patience
        interval: 2500
        onTriggered: if (root.connected && root.state === "waiting") root.state = "old"
    }

    Socket {
        id: socket
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/EasyEffectsServer`
        onConnectedChanged: {
            root.waiting = [];
            if (connected) {
                patience.restart();
                root.bring(false);
            } else if (root.listening) {
                root.state = "away";
            }
        }
        onError: if (!connected && root.starting <= 0) root.state = "away"
        parser: SplitParser {
            onRead: line => {
                const next = root.waiting[0];
                root.waiting = root.waiting.slice(1);
                if (next)
                    next(line);
            }
        }
    }
}
