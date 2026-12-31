pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Everything you've copied. cliphist keeps it, and wl-clipboard does the copying.
// Passwords are left out, as long as your password manager marks them.
Singleton {
    id: root

    // Something has to mention this file for it to start
    function wake(): void {}

    // Newest first
    property var items: []
    property bool there: true

    readonly property string keep: `
        case "$CLIPBOARD_STATE" in sensitive|clear|nil) exit 0 ;; esac
        wl-paste --list-types | grep -q x-kde-passwordManagerHint && exit 0
        exec cliphist -max-items 300 store`

    // Browsers offer pictures as text as well, so each kind has its own watcher
    component Watcher: Process {
        id: watcher
        required property string kind
        property real began: 0
        running: true
        command: ["wl-paste", "--type", kind, "--watch", "sh", "-c", root.keep]
        onStarted: began = Date.now()
        // Starts again if it falls over, but not if it can't start at all
        onExited: if (Date.now() - began > 5000) running = true
    }
    Watcher { kind: "text" }
    Watcher { kind: "image" }

    function refresh(): void {
        listing.running = true;
    }
    Process {
        id: listing
        command: ["sh", "-c", "command -v cliphist wl-paste >/dev/null || { echo missing; exit; }; cliphist -preview-width 160 list"]
        stdout: StdioCollector {
            onStreamFinished: root.read(text)
        }
    }

    function read(text: string): void {
        there = text.trim() !== "missing";
        items = !there ? [] : text.split("\n").filter(line => line.includes("\t")).map(line => {
            const cut = line.indexOf("\t");
            const id = line.slice(0, cut);
            const words = line.slice(cut + 1);
            const picture = /^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/.exec(words);
            if (picture)
                return { id, kind: "picture", words: `${picture[3]} x ${picture[4]}`, format: picture[2], size: picture[1] };
            const kind = /^#([0-9a-f]{6}|[0-9a-f]{3})$/i.test(words) ? "color" : /^(https?:\/\/|www\.)\S+$/i.test(words) ? "link" : "text";
            return { id, kind, words, format: "", size: "" };
        });
    }

    function search(text: string): var {
        const words = text.trim().toLowerCase().split(/\s+/);
        return items.filter(item => {
            const inside = `${item.words} ${item.kind}`.toLowerCase();
            return words.every(word => inside.includes(word));
        });
    }

    function copy(item: var): void {
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy --type "$2"', "sh", item.id, item.kind === "picture" ? `image/${item.format}` : "text/plain"]);
    }
    function remove(item: var): void {
        items = items.filter(other => other !== item);
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t" "$1" | cliphist delete', "sh", item.id]);
    }
    function empty(): void {
        items = [];
        Quickshell.execDetached(["sh", "-c", 'cliphist wipe; rm -rf "$1"', "sh", folder]);
    }

    // Pictures get written out here to be shown. It's private, and goes when you log out.
    readonly property string folder: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/unfold-clips`
    function file(item: var): string {
        return `${folder}/${item.id}.${item.format}`;
    }
}
