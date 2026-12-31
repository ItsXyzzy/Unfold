pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The laptop screen's brightness, from 0 to 1. Follows it whoever changes it.
Singleton {
    id: root

    property string device: ""
    property real most: 0
    property real level: 0
    // False if there's no screen here that can be dimmed
    readonly property bool there: most > 0
    // Told about every change except the first reading
    signal changed

    // Never below 5%, so you can't lose the screen
    property real wanted: -1
    function setLevel(value: real): void {
        wanted = Math.max(0.05, Math.min(1, value));
        send();
    }
    // One at a time. Dragging asks far faster than the screen can answer, so only the latest counts.
    function send(): void {
        if (wanted < 0 || setting.running || !there)
            return;
        setting.command = ["brightnessctl", "-q", "-d", device, "set", `${Math.round(wanted * 100)}%`];
        wanted = -1;
        setting.running = true;
    }
    Process {
        id: setting
        onRunningChanged: if (!running) root.send()
    }

    // "amdgpu_bl1,backlight,120,47%,255"
    Process {
        command: ["brightnessctl", "-m", "-c", "backlight"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(",");
                if (root.there || parts.length < 5 || !(Number(parts[4]) > 0))
                    return;
                root.level = Number(parts[2]) / Number(parts[4]);
                root.most = Number(parts[4]);
                root.device = parts[0];
            }
        }
    }
    FileView {
        path: root.device === "" ? "" : `/sys/class/backlight/${root.device}/brightness`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const now = Number(text()) / root.most;
            if (!isFinite(now) || Math.abs(now - root.level) < 0.002)
                return;
            root.level = now;
            root.changed();
        }
    }
}
