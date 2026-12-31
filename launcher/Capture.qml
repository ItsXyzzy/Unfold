pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
import qs.lock

// Screenshots and recordings. This does the work, CaptureView.qml is what you see.
// grim takes the picture, and gpu-screen-recorder makes the video.
Singleton {
    id: root

    // Something has to mention this file for it to start
    function wake(): void {}

    // "", then "getting" the screen, "choosing" what to take, and "counting" down to a recording
    property string state: ""
    property bool video: false

    // The screen it's on, frozen as it was
    property string screen: ""
    property string shot: ""
    property point corner: Qt.point(0, 0)
    // What can be clicked, top one first: [x, y, width, height]
    property var windows: []

    // Which sounds go in a recording. It remembers.
    property bool sound: true
    property bool mic: false

    property bool recording: false
    property bool stopping: false
    // The part being recorded, or null for the whole screen
    property var area: null
    property int seconds: 0

    // When there's something to show for it
    signal finished(title: string, detail: string, file: string, picture: string)
    signal failed(why: string)

    readonly property string home: Quickshell.env("HOME")
    readonly property string pictures: `${Quickshell.env("XDG_PICTURES_DIR") || home + "/Pictures"}/Screenshots`
    readonly property string videos: `${Quickshell.env("XDG_VIDEOS_DIR") || home + "/Videos"}/Recordings`
    // Private, and gone when you log out
    readonly property string scratch: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/unfold-capture`

    function stamp(): string {
        return Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss");
    }
    function length(seconds: int): string {
        return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;
    }

    // qs -p ~/Github/unfold ipc call capture picture
    IpcHandler {
        target: "capture"
        function picture(): void {
            root.start(false);
        }
        // Again to stop
        function video(): void {
            root.start(true);
        }
        function stop(): void {
            root.stop();
        }
    }

    function start(asVideo: bool): void {
        if (Locker.away || state === "getting" || state === "counting")
            return;
        if (asVideo && recording) {
            stop();
            return;
        }
        video = asVideo;
        if (state === "choosing")
            return;
        screen = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0].name;
        shot = `${scratch}/shot-${Date.now()}.ppm`;
        state = "getting";
        getting.running = true;
    }
    // From the launcher, which needs to be out of the picture first
    function startSoon(asVideo: bool): void {
        soon.asVideo = asVideo;
        soon.restart();
    }
    Timer {
        id: soon
        property bool asVideo: false
        interval: 420 * Theme.pace
        onTriggered: root.start(asVideo)
    }

    Process {
        id: getting
        command: ["sh", "-c", `
            command -v grim >/dev/null || { echo "@needs grim"; exit; }
            mkdir -p "$4"
            umask 077
            mkdir -p "$2" && rm -f "$2"/shot-*.ppm
            grim -o "$1" -t ppm "$3" || { echo "@Couldn't take a picture"; exit; }
            hyprctl monitors -j; echo "@@"; hyprctl clients -j`, "sh", root.screen, root.scratch, root.shot, root.pictures]
        stdout: StdioCollector {
            onStreamFinished: root.got(text)
        }
    }
    function got(text: string): void {
        if (state !== "getting")
            return;
        if (text.startsWith("@")) {
            state = "";
            failed(text.startsWith("@needs") ? "Needs grim installed" : text.slice(1).trim());
            return;
        }
        // Windows are a nice extra. Dragging a box works without them.
        try {
            const [monitors, clients] = text.split("@@\n").map(part => JSON.parse(part));
            look(monitors.find(one => one.name === screen), clients);
        } catch (e) {
            windows = [];
        }
        state = "choosing";
    }
    function look(monitor: var, clients: var): void {
        corner = Qt.point(monitor.x, monitor.y);
        const turned = monitor.transform % 2 === 1;
        const wide = (turned ? monitor.height : monitor.width) / monitor.scale;
        const tall = (turned ? monitor.width : monitor.height) / monitor.scale;
        const scratchpad = monitor.specialWorkspace?.id || null;
        const height = one => (one.workspace.id === scratchpad ? 8 : 0) + (one.fullscreen > 0 ? 4 : 0) + (one.pinned ? 2 : 0) + (one.floating ? 1 : 0);
        windows = clients.filter(one => one.mapped && !one.hidden && one.monitor === monitor.id && (one.pinned || one.workspace.id === monitor.activeWorkspace.id || one.workspace.id === scratchpad)).sort((a, b) => height(b) - height(a) || a.focusHistoryID - b.focusHistoryID).map(one => {
            const x = Math.max(0, one.at[0] - monitor.x);
            const y = Math.max(0, one.at[1] - monitor.y);
            return [x, y, Math.min(wide, one.at[0] - monitor.x + one.size[0]) - x, Math.min(tall, one.at[1] - monitor.y + one.size[1]) - y];
        }).filter(box => box[2] > 8 && box[3] > 8);
    }

    function cancel(): void {
        state = "";
    }

    // The view has cut the picture out
    function newPicture(): string {
        return `${pictures}/${stamp()}.png`;
    }
    function keep(file: string, ok: bool): void {
        if (!ok) {
            failed(`Couldn't save it in ${pictures.replace(home, "~")}`);
            return;
        }
        Quickshell.execDetached(["sh", "-c", 'wl-copy --type image/png < "$1"', "sh", file]);
        finished("Copied", "Saved in Screenshots", file, "");
    }

    // Recording. The box is in this screen's pixels, before scaling.
    function count(box: var): void {
        area = box;
        state = "counting";
    }
    function record(): void {
        if (state !== "counting")
            return;
        state = "";
        file = `${videos}/${stamp()}.mp4`;
        const sounds = [...(sound ? ["default_output"] : []), ...(mic ? ["default_input"] : [])];
        const what = area ? ["-w", "region", "-region", `${area[2]}x${area[3]}+${corner.x + area[0]}+${corner.y + area[1]}`] : ["-w", screen];
        starting.command = ["sh", "-c", `
            command -v gpu-screen-recorder >/dev/null || { echo missing; exit; }
            mkdir -p "$1" "$2"
            log="$2/recorder.log"; shift 2
            setsid gpu-screen-recorder "$@" >"$log" 2>&1 </dev/null &
            echo $!`, "sh", videos, scratch, ...what, "-f", "60", "-ac", "aac", ...(sounds.length ? ["-a", sounds.join("|")] : []), "-o", file];
        starting.running = true;
    }
    property string file: ""
    property int pid: 0
    property real began: 0

    Process {
        id: starting
        stdout: StdioCollector {
            onStreamFinished: {
                const pid = parseInt(text);
                if (!pid) {
                    root.failed("Needs gpu-screen-recorder installed");
                    return;
                }
                root.watch(pid, root.file, Date.now(), root.area, root.screen);
                note.setText(JSON.stringify({ pid, file: root.file, began: root.began, area: root.area, screen: root.screen }));
            }
        }
    }
    function watch(pid: int, file: string, began: real, area: var, screen: string): void {
        root.pid = pid;
        root.file = file;
        root.began = began;
        root.area = area;
        root.screen = screen;
        seconds = Math.max(0, Math.floor((Date.now() - began) / 1000));
        stopping = false;
        recording = true;
        watching.running = true;
    }
    // It carries on if unfold restarts, so this is how the red tile finds it again
    FileView {
        id: note
        path: `${root.scratch}/recording.json`
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            const last = JSON.parse(note.text());
            if (last.pid)
                watch(last.pid, last.file, last.began, last.area, last.screen);
        } catch (e) {}
    }
    // Ends when the recorder does, whoever stopped it
    Process {
        id: watching
        command: ["tail", "-s", "0.2", `--pid=${root.pid}`, "-f", "/dev/null"]
        onExited: root.ended()
    }
    Timer {
        running: root.recording && !root.stopping
        interval: 1000
        repeat: true
        onTriggered: root.seconds = Math.floor((Date.now() - root.began) / 1000)
    }

    function stop(): void {
        if (!recording || stopping)
            return;
        stopping = true;
        // Only if that's still what the number belongs to
        Quickshell.execDetached(["sh", "-c", '[ "$(cat /proc/$1/comm)" = gpu-screen-reco ] && kill -INT "$1"', "sh", String(pid)]);
    }
    function ended(): void {
        recording = false;
        stopping = false;
        pid = 0;
        area = null;
        note.setText("{}");
        checking.running = true;
    }
    Process {
        id: checking
        command: ["sh", "-c", '[ -s "$1" ] || { echo no; exit; }; ffmpeg -y -loglevel error -i "$1" -frames:v 1 -vf scale=272:-2 "$2" </dev/null 2>/dev/null && echo picture || echo yes', "sh", root.file, root.still]
        stdout: StdioCollector {
            onStreamFinished: {
                const said = text.trim();
                if (said === "no")
                    root.failed("The recorder stopped early");
                else
                    root.finished("Recorded", `${root.length(root.seconds)}, in Recordings`, root.file, said === "picture" ? root.still : "");
            }
        }
    }
    readonly property string still: `${scratch}/still-${began}.jpg`

    FileView {
        id: choices
        path: Quickshell.statePath("capture.json")
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                root.sound = saved.sound ?? true;
                root.mic = saved.mic ?? false;
            } catch (e) {}
        }
    }
    function choose(sound: bool, mic: bool): void {
        root.sound = sound;
        root.mic = mic;
        choices.setText(JSON.stringify({ sound, mic }));
    }
}
