pragma Singleton

import Quickshell
import Quickshell.Io
import Qt.labs.folderlistmodel
import QtQuick
import qs.core

// Which wallpaper is up. The desktop and the lock screen both ask here.
Singleton {
    id: root

    // Everything in the folder, by name. Videos wait until there's a still of them.
    readonly property var all: Array.from({ length: folder.count }, (_, i) => folder.get(i, "filePath"))
    readonly property var files: all.filter(path => !moves(path) || path in stills)
    property string chosen: ""
    // What a new install starts with, and what stands in if the one you chose has gone
    readonly property string spare: files.find(path => path.endsWith("/Dusk.png")) ?? files[0] ?? ""
    // At first a video only looks like it's gone, so that one gets a moment.
    readonly property string picture: files.includes(chosen) || !looked && all.includes(chosen) ? chosen : spare
    readonly property int at: files.indexOf(picture)

    // Picking one yourself stops it following the sun
    function use(path: string): void {
        if (!files.includes(path))
            return;
        if (Prefs.paper === "sun")
            Prefs.put({ paper: "stays" });
        change(path);
    }
    function change(path: string): void {
        if (path === "" || path === chosen)
            return;
        chosen = path;
        store.setText(path);
    }

    // The picture with this name. Moving or still, whichever you'd rather, if there are both.
    function named(name: string, live: bool): string {
        const all = files.filter(path => title(path).toLowerCase().replace(/ live$/, "") === name);
        return all.find(path => moves(path) === live) ?? all[0] ?? "";
    }
    // Through the day: Morning, Dusk and Night. Your own pictures work too, if they're called that.
    readonly property string phase: Prefs.paper === "sun" && files.length > 0 ? Sun.phase : ""
    onPhaseChanged: Qt.callLater(settle)
    // Videos turn up a moment after the pictures do
    onFilesChanged: if (phase !== "") Qt.callLater(settle)
    function settle(): void {
        if (phase !== "" && (looked || !moves(chosen)))
            change(named(phase, moves(chosen)));
    }
    onLookedChanged: settle()
    function follow(live: bool): void {
        Prefs.put({ paper: "sun" });
        if (phase !== "")
            change(named(phase, live));
    }
    // Goes round at the ends
    function step(by: int): void {
        if (files.length > 0)
            use(files[(at + by + files.length) % files.length]);
    }

    // " Firewatch1.png" -> "Firewatch1"
    function title(path: string): string {
        return path.split("/").pop().replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ").trim();
    }
    // Spaces and the like have to be spelled out before an Image will take them
    function url(path: string): string {
        return path === "" ? "" : "file://" + path.replace(/^file:\/\//, "").split("/").map(encodeURIComponent).join("/");
    }

    // Videos. Each one's first frame is kept as a picture, for the colours, the lock screen,
    // the switcher, and to unfold before the video takes over.
    function moves(path: string): bool {
        return /\.(mp4|webm|mkv|mov|gif)$/i.test(path);
    }
    property var stills: ({})
    property bool looked: false
    // What to give an Image. Empty until the still's there.
    function look(path: string): string {
        return url(moves(path) ? stills[path] ?? "" : path);
    }
    // Back the other way: the video a still came from, if it did
    function film(look: string): string {
        return look === "" ? "" : url(Object.keys(stills).find(path => url(stills[path]) === look) ?? "");
    }

    readonly property var missing: all.filter(path => moves(path) && !(path in stills))
    onMissingChanged: Qt.callLater(develop)
    // Ones it's already had a go at, so a broken file isn't tried forever
    property var tried: []
    function develop(): void {
        if (developing.running || folder.status !== FolderListModel.Ready)
            return;
        const next = missing.filter(path => !tried.includes(path));
        if (next.length === 0) {
            looked = true;
            return;
        }
        tried = [...tried, ...next];
        const cache = `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/unfold/stills`;
        // The name changes if the file does
        developing.command = ["sh", "-c", `
            dir="$1"; shift; mkdir -p "$dir"
            command -v ffmpeg >/dev/null || { echo "Video wallpapers need ffmpeg" >&2; exit; }
            for f in "$@"; do
                still="$dir/$(stat -c '%n %s %Y' "$f" | md5sum | cut -c1-32).jpg"
                if [ ! -s "$still" ]; then
                    # Plenty of videos don't say how their colours are stored. This guesses the way
                    # Qt does, or they'd shift a little when the video starts.
                    fix=null
                    look() { ffprobe -v error -select_streams v:0 -show_entries "stream=$1" -of default=nw=1:nk=1 "$f"; }
                    [ "$(look color_space)" = unknown ] && [ "$(look height)" -gt 576 ] && fix=setparams=colorspace=bt709
                    ffmpeg -nostdin -y -loglevel error -i "$f" -vf "$fix,format=rgb24" -frames:v 1 -q:v 2 "$still.part.jpg" && mv "$still.part.jpg" "$still"
                fi
                [ -s "$still" ] && printf '%s\\t%s\\n' "$still" "$f"
            done`, "sh", cache, ...next];
        developing.running = true;
    }
    Process {
        id: developing
        stdout: SplitParser {
            onRead: line => {
                const [still, path] = line.split("\t");
                root.stills = Object.assign({}, root.stills, { [path]: still });
            }
        }
        onExited: Qt.callLater(root.develop)
    }

    FolderListModel {
        id: folder
        folder: root.url(Theme.wallpapers)
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.mp4", "*.webm", "*.mkv", "*.mov", "*.gif"]
        onStatusChanged: Qt.callLater(root.develop)
        caseSensitive: false
        showDirs: false
        sortField: FolderListModel.Name
    }

    // Remembers your choice, and has it back before anything's drawn
    FileView {
        id: store
        path: Quickshell.statePath("wallpaper")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: chosen = store.text().trim()

    // qs -p ~/Github/unfold ipc call wallpaper next
    IpcHandler {
        target: "wallpaper"
        function next(): void {
            root.step(1);
        }
        function previous(): void {
            root.step(-1);
        }
    }
}
