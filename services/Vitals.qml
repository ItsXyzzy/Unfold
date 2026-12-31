pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.lock

// How hard the computer's working. Read straight from Linux, so there's nothing to install.
Singleton {
    id: root

    // Apps are only counted while the section's open
    property int opened: 0

    property string processor: ""
    property real load: 0
    // One per thread, 0 to 1
    property var threads: []
    // The last two minutes of load, newest last
    readonly property int memory: 41
    property var history: Array(memory).fill(0)
    property real heat: 0
    property real speed: 0

    property bool hasGraphics: false
    property real graphics: 0
    property real graphicsHeat: 0

    // In KiB
    property real total: 1
    property real used: 0
    property real swapTotal: 0
    property real swapUsed: 0
    readonly property real fullness: used / total

    // In bytes a second
    property real down: 0
    property real up: 0

    // Calm to flat out
    function hue(share: real): color {
        return share < 0.25 ? Theme.green : share < 0.5 ? Theme.blue : share < 0.7 ? Theme.yellow : share < 0.88 ? Theme.orange : Theme.red;
    }
    function size(kib: real): string {
        return kib >= 1048576 ? `${(kib / 1048576).toFixed(1)} GB` : `${Math.round(kib / 1024)} MB`;
    }
    function rate(bytes: real): string {
        return bytes >= 1048576 ? `${(bytes / 1048576).toFixed(1)} MB/s` : `${Math.round(bytes / 1024)} KB/s`;
    }

    // ---- Where this computer keeps its sensors
    property string heatPath: ""
    property string graphicsPath: ""
    property string graphicsHeatPath: ""
    property bool nvidia: false

    Process {
        running: true
        command: ["sh", "-c", `grep -m1 '^model name' /proc/cpuinfo
for d in /sys/class/hwmon/hwmon*; do [ -r "$d/temp1_input" ] && echo "heat $(cat "$d/name") $d/temp1_input"; done
for g in /sys/class/drm/card*/device/gpu_busy_percent; do [ -r "$g" ] && echo "graphics $g"; done
command -v nvidia-smi >/dev/null && echo nvidia; true`]
        stdout: StdioCollector {
            onStreamFinished: {
                const heats = {};
                for (const line of text.split("\n")) {
                    const words = line.trim().split(" ");
                    if (line.startsWith("model name"))
                        root.processor = root.shorten(line.split(":")[1] ?? "");
                    else if (words[0] === "heat")
                        heats[words[1]] = heats[words[1]] ?? words[2];
                    else if (words[0] === "graphics" && root.graphicsPath === "")
                        root.graphicsPath = words[1];
                    else if (words[0] === "nvidia")
                        root.nvidia = true;
                }
                root.heatPath = heats.k10temp ?? heats.zenpower ?? heats.coretemp ?? heats.acpitz ?? "";
                if (root.graphicsPath !== "")
                    root.graphicsHeatPath = heats.amdgpu ?? "";
                root.hasGraphics = root.graphicsPath !== "" || root.nvidia;
            }
        }
    }
    // "AMD Ryzen AI 9 365 w/ Radeon 880M" -> "Ryzen AI 9 365"
    function shorten(name: string): string {
        return name.replace(/\((R|TM)\)/gi, "").replace(/ w\/.*| with .*| @ .*/i, "").replace(/\b(AMD|Intel|CPU|Processor|\d+-Core|1\dth Gen)\b/gi, "").replace(/\s+/g, " ").trim();
    }

    // ---- Taking readings
    component Reading: FileView {
        printErrors: false
        blockLoading: true
    }
    Reading { id: stat; path: "/proc/stat" }
    Reading { id: meminfo; path: "/proc/meminfo" }
    Reading { id: net; path: "/proc/net/dev" }
    Reading { id: frequency; path: "/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq" }
    Reading { id: heatFile; path: root.heatPath }
    Reading { id: graphicsFile; path: root.graphicsPath }
    Reading { id: graphicsHeatFile; path: root.graphicsHeatPath }

    function fresh(file: var): string {
        if (file.path === "")
            return "";
        file.reload();
        return file.text();
    }

    property var before: ({})
    property var netBefore: null

    Timer {
        // Slower when nobody's looking closely
        interval: root.opened > 0 ? 1000 : 3000
        running: !Locker.away
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }

    function sample(): void {
        const shares = [];
        const next = {};
        for (const line of fresh(stat).split("\n")) {
            if (!line.startsWith("cpu"))
                break;
            const [name, ...ticks] = line.trim().split(/\s+/);
            const n = ticks.map(Number);
            const idle = n[3] + (n[4] ?? 0);
            const all = n.slice(0, 8).reduce((a, b) => a + b, 0);
            const was = before[name];
            next[name] = { idle, all };
            shares.push(was && all > was.all ? Math.max(0, Math.min(1, 1 - (idle - was.idle) / (all - was.all))) : 0);
        }
        const first = Object.keys(before).length === 0;
        before = next;
        if (!first && shares.length > 0) {
            load = shares[0];
            threads = shares.slice(1);
            history = [...history.slice(1), load];
        }

        const kib = {};
        for (const line of fresh(meminfo).split("\n")) {
            const parts = /^(\w+):\s+(\d+)/.exec(line);
            if (parts)
                kib[parts[1]] = Number(parts[2]);
        }
        if (kib.MemTotal) {
            total = kib.MemTotal;
            used = kib.MemTotal - kib.MemAvailable;
            swapTotal = kib.SwapTotal ?? 0;
            swapUsed = swapTotal - (kib.SwapFree ?? 0);
        }

        let came = 0;
        let went = 0;
        for (const line of fresh(net).split("\n").slice(2)) {
            const [name, rest] = line.split(":");
            // Tunnels and containers carry traffic that's already been counted
            if (!rest || !/^\s*(en|eth|wl|ww)/.test(name))
                continue;
            const n = rest.trim().split(/\s+/).map(Number);
            came += n[0];
            went += n[8];
        }
        const now = Date.now();
        if (netBefore) {
            const seconds = Math.max(0.2, (now - netBefore.now) / 1000);
            down = Math.max(0, came - netBefore.came) / seconds;
            up = Math.max(0, went - netBefore.went) / seconds;
        }
        netBefore = { now, came, went };

        heat = (Number(fresh(heatFile)) || 0) / 1000;
        speed = (Number(fresh(frequency)) || 0) / 1000000;
        if (graphicsPath !== "") {
            graphics = (Number(fresh(graphicsFile)) || 0) / 100;
            graphicsHeat = (Number(fresh(graphicsHeatFile)) || 0) / 1000;
        }
    }

    // Asking an NVIDIA card anything can wake it up, so only while the section's open
    Process {
        running: root.opened > 0 && root.nvidia && root.graphicsPath === ""
        command: ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu", "--format=csv,noheader,nounits", "-l", "2"]
        stdout: SplitParser {
            onRead: line => {
                const [busy, heat] = line.split(",").map(Number);
                root.graphics = (busy || 0) / 100;
                root.graphicsHeat = heat || 0;
            }
        }
    }

    // ---- Which apps are using it
    // Each is { name, memory, load, mine, ids }
    property var apps: []
    property var ticksBefore: ({})
    property real scanned: 0

    Timer {
        interval: 2500
        running: root.opened > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!scan.running) scan.running = true
    }
    Process {
        id: scan
        command: ["sh", "-c", "grep -H '' /proc/[0-9]*/stat /proc/[0-9]*/statm 2>/dev/null; echo mine; ps -U \"$(id -u)\" -o pid="]
        stdout: StdioCollector {
            onStreamFinished: root.gather(text)
        }
    }

    // Where one app ends and whatever started it begins
    readonly property var roots: ["systemd", "init", "login", "sddm", "sddm-helper", "greetd", "Hyprland", "start-hyprland", "uwsm", "fish", "bash", "zsh", "sh", "dash", "nu", "qs", "quickshell", ".quickshell-wra", "caelestia", "app2unit", "xdg-desktop-por"]
    // Ending these would take the desktop with them
    readonly property var vital: ["systemd", "Hyprland", "qs", "quickshell", "Xwayland", "pipewire", "wireplumber", "dbus-daemon", "dbus-broker", "dbus-broker-lau", "(sd-pam)", "uwsm", "start-hyprland", "xdg-desktop-por", "sddm-helper", "easyeffects"]

    function gather(text: string): void {
        const all = {};
        const [facts, owned] = text.split("\nmine\n");
        for (const line of facts.split("\n")) {
            const parts = /^\/proc\/(\d+)\/(statm?):(.*)$/.exec(line);
            if (!parts)
                continue;
            const process = all[parts[1]] = all[parts[1]] ?? { id: Number(parts[1]) };
            if (parts[2] === "statm") {
                // Leave out memory it shares, or it'd be counted once for every process
                const [, resident, shared] = parts[3].split(" ").map(Number);
                process.memory = Math.max(0, resident - shared) * 4;
            } else {
                // The name is in brackets, and can have anything in it
                const end = parts[3].lastIndexOf(")");
                const rest = parts[3].slice(end + 2).split(" ");
                process.name = parts[3].slice(parts[3].indexOf("(") + 1, end);
                process.parent = rest[1];
                process.ticks = Number(rest[11]) + Number(rest[12]);
            }
        }
        const mine = new Set((owned ?? "").split("\n").map(id => id.trim()));
        const now = Date.now();
        const seconds = scanned > 0 ? (now - scanned) / 1000 : 0;
        const ticks = {};
        const groups = {};
        for (const id in all) {
            const process = all[id];
            if (process.memory === undefined || process.ticks === undefined)
                continue;
            ticks[id] = process.ticks;
            // The kernel's own have no memory
            if (process.memory === 0)
                continue;
            // Climb to whatever started it all, so a browser's fifty processes are one app
            let top = process;
            for (let steps = 0; steps < 20 && !roots.includes(top.name); steps++) {
                const parent = all[top.parent];
                if (!parent?.name || roots.includes(parent.name))
                    break;
                top = parent;
            }
            const group = groups[top.name] = groups[top.name] ?? { raw: top.name, memory: 0, load: 0, mine: true, ids: [] };
            group.memory += process.memory;
            if (seconds > 0 && ticksBefore[id] !== undefined)
                group.load += Math.max(0, process.ticks - ticksBefore[id]) / 100 / seconds / Math.max(1, threads.length);
            group.mine = group.mine && mine.has(id);
            group.ids.push(process.id);
        }
        ticksBefore = ticks;
        scanned = now;
        apps = Object.values(groups).map(group => Object.assign(group, {
            name: title(group.raw),
            closable: group.mine && !vital.includes(group.raw)
        }));
    }

    property var titles: ({ qs: "Quickshell", ".quickshell-wra": "Quickshell" })
    function title(raw: string): string {
        if (titles[raw])
            return titles[raw];
        const bare = raw.replace(/^\.|-wrap\w*$|-bin$/g, "");
        // Only trust a guess that shares its first letters
        const entry = DesktopEntries.heuristicLookup(bare);
        const sure = entry && (entry.id.toLowerCase().includes(bare.toLowerCase()) || entry.name.toLowerCase().startsWith(bare.toLowerCase().slice(0, 4)));
        return titles[raw] = sure ? entry.name : bare.charAt(0).toUpperCase() + bare.slice(1).replace(/[-_]/g, " ");
    }

    // Asks it to close, so it can save first
    function end(app: var): void {
        if (app.closable)
            Quickshell.execDetached(["kill", ...app.ids.map(String)]);
    }
}
