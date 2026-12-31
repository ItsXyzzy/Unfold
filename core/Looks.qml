pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.launcher

// Looks you've kept, and the codes for sharing them, like "glass-strip-dots-night".
// A code says how things look and nothing else: never your clock, units or which tiles you've hidden.
Singleton {
    id: root

    readonly property int most: 12
    // Each is { name, code, path, six }: what you called it, the wallpaper it had, and its colours
    property var list: []

    // Every word a code can have, and what it sets. Anything left out is the usual.
    readonly property var words: ({
            smoke: { tiles: "smoke" },
            glass: { tiles: "glass" },
            black: { tiles: "black" },
            white: { tiles: "white" },
            colour: { icons: "colour" },
            strip: { behind: "strip" },
            dots: { numbers: "dots" },
            kanji: { numbers: "kanji" },
            centred: { middle: "workspaces" },
            distinct: { way: "distinct" },
            close: { way: "close" },
            sun: { paper: "sun" },
            morning: { picture: "morning" },
            dusk: { picture: "dusk" },
            night: { picture: "night" },
            autumn: { picture: "autumn" },
            live: { live: true },
            // For when there's nothing else to say, so it still looks like a code
            plain: {}
        })
    readonly property var usual: ({ tiles: "smoke", icons: "black", behind: "none", numbers: "numbers", middle: "clock", paper: "stays", way: "yours", picture: "", live: false })

    // The one that's on now
    readonly property string code: {
        const picture = Wallpapers.title(Wallpapers.picture).toLowerCase();
        const plain = picture.replace(/ live$/, "");
        const now = {
            tiles: Prefs.tiles, icons: Prefs.icons, behind: Prefs.behind, numbers: Prefs.numbers, middle: Prefs.middle,
            paper: Prefs.paper, way: Hues.way,
            // Following the sun picks for itself, and only the ones it comes with mean anything to anyone else
            picture: Prefs.paper !== "sun" && ["morning", "dusk", "night", "autumn"].includes(plain) ? plain : "",
            live: Wallpapers.moves(Wallpapers.picture) && ["morning", "dusk", "night", "autumn"].includes(plain)
        };
        // The tiles always go first, so a code's easy to tell from anything else
        const parts = Object.keys(words).filter(word => {
            const [key, value] = Object.entries(words[word])[0] ?? [];
            return key && now[key] === value && (key === "tiles" || value !== usual[key]);
        });
        return parts.length > 1 ? parts.join("-") : `${parts[0]}-plain`;
    }

    // What a code sets, or null if it isn't one
    function read(text: string): var {
        const parts = text.trim().toLowerCase().split(/[-\s]+/);
        if (!words[parts[0]]?.tiles || !parts.every(part => words.hasOwnProperty(part)))
            return null;
        return Object.assign({}, usual, ...parts.map(part => words[part]));
    }

    function wear(text: string, path: string): bool {
        const look = read(text);
        if (!look)
            return false;
        Prefs.put({ tiles: look.tiles, icons: look.icons, behind: look.behind, numbers: look.numbers, middle: look.middle });
        Hues.use(look.way);
        const named = look.picture === "" ? "" : Wallpapers.named(look.picture, look.live);
        // Your own copy of a look remembers your own pictures too
        const picture = named !== "" ? named : Wallpapers.files.includes(path) ? path : "";
        if (look.paper === "sun")
            Wallpapers.follow(look.live);
        else if (picture !== "")
            Wallpapers.use(picture);
        else
            Prefs.put({ paper: "stays" });
        return true;
    }

    function keep(name: string): void {
        const called = name.trim().slice(0, 24) || `Look ${list.length + 1}`;
        const six = Hues.names.map(hue => Hues.now[hue]);
        list = [{ name: called, code, path: Wallpapers.picture, six }, ...list.filter(one => one.name !== called)].slice(0, most);
        store.setText(JSON.stringify(list));
    }
    function drop(at: int): void {
        list = list.filter((_, i) => i !== at);
        store.setText(JSON.stringify(list));
    }

    FileView {
        id: store
        path: Quickshell.statePath("looks.json")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            const saved = JSON.parse(store.text());
            if (Array.isArray(saved))
                list = saved.filter(one => typeof one?.name === "string" && read(one.code ?? "") !== null && Array.isArray(one.six));
        } catch (e) {}
    }

    // qs -p ~/Github/unfold ipc call look wear glass-strip-dots-night
    IpcHandler {
        target: "look"
        function wear(code: string): string {
            return root.wear(code, "") ? "On" : "That's not a look";
        }
        function code(): string {
            return root.code;
        }
    }
}
