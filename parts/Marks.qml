pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.launcher

// Black icons for apps. A logo if there's one in logos/, or a drawing of what the app's for.
// To add one, see logos/README.md.
Singleton {
    id: root

    readonly property bool on: Prefs.icons === "black"

    // What each app's icon is, by every name it goes by. "@" is a drawing in Icon.qml.
    readonly property var known: {
        const all = {};
        for (const line of names.text().split("\n")) {
            const words = line.trim().split(/\s+/);
            for (const word of words)
                all[word] = words[0];
        }
        return all;
    }
    FileView {
        id: names
        path: Quickshell.shellPath("logos/names.txt")
        blockLoading: true
        printErrors: false
    }

    // For the rest, the first of these an app says it is
    readonly property var kinds: [["TerminalEmulator", "terminal"], ["WebBrowser", "world"], ["FileManager", "folder"], ["Email", "mail"], ["InstantMessaging", "chat"], ["Chat", "chat"], ["Game", "gamepad"], ["Calculator", "calculator"], ["Archiving", "box"], ["PackageManager", "box"], ["Printing", "printer"], ["AudioVideoEditing", "film"], ["Video", "film"], ["Photography", "picture"], ["TextEditor", "text"], ["WordProcessor", "text"], ["IDE", "code"], ["Monitor", "pulse"], ["Settings", "sliders"], ["Security", "shield"], ["Development", "code"], ["AudioVideo", "music"], ["Audio", "music"], ["Graphics", "picture"], ["Education", "book"], ["Science", "chart"], ["Office", "text"], ["Network", "world"], ["System", "chip"]]

    function plain(name: string): string {
        return name.toLowerCase().replace(/[^a-z0-9]/g, "");
    }

    // The best match for some names, as { logo, glyph }. Both are empty when there isn't one.
    function find(called: var, categories: var): var {
        const tries = called.filter(name => name).map(plain);
        // "Something Desktop" is usually just Something
        const short = tries.map(name => name.replace(/(desktop|client|browser|launcher|bin|gtk|qt)$/, ""));
        const hit = [...tries, ...short].find(name => name !== "" && known.hasOwnProperty(name));
        const mark = hit ? known[hit] : "@" + (kinds.find(kind => categories.includes(kind[0]))?.[1] ?? "");
        return mark.startsWith("@") ? { logo: "", glyph: mark.slice(1) } : { logo: Wallpapers.url(Quickshell.shellPath(`logos/${mark}.svg`)), glyph: "" };
    }
    function app(entry: var): var {
        // Icons can be a whole path
        return find([entry.id, entry.icon.split("/").pop().replace(/\.(png|svg|xpm)$/, ""), entry.name], entry.categories);
    }
}
