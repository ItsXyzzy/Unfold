pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.core

// Workspaces and windows, from Hyprland
Singleton {
    id: root

    // Always five, up to ten if you use more
    readonly property int count: {
        const ids = Hyprland.workspaces.values.map(w => w.id).filter(id => id > 0 && id <= 10);
        return Math.max(5, ...ids);
    }

    function windows(id: int): var {
        return Hyprland.toplevels.values.filter(t => t.workspace?.id === id);
    }

    function urgent(id: int): bool {
        return Hyprland.workspaces.values.some(w => w.id === id && w.urgent);
    }

    // Newer Hyprland configs are written in Lua, which changes how commands look
    function show(id: int): void {
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = "${id}" })` : `workspace ${id}`);
    }

    function jumpTo(window: var): void {
        const address = `address:0x${window.address}`;
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ window = "${address}" })` : `focuswindow ${address}`);
    }

    // Moves a window to a workspace, by its name, and leaves you where you are
    function send(window: var, name: string): void {
        const address = `address:0x${window.address}`;
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.window.move({ window = "${address}", workspace = ${JSON.stringify(name)}, follow = false })` : `movetoworkspacesilent ${name},${address}`);
    }
    function toggleSpecial(name: string): void {
        const short = name.replace(/^special:?/, "");
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.workspace.toggle_special(${short === "" ? "" : JSON.stringify(short)})` : `togglespecialworkspace ${short}`);
    }
    function close(window: var): void {
        const address = `address:0x${window.address}`;
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.window.close({ window = "${address}" })` : `closewindow ${address}`);
    }

    // What goes on a special workspace instead of a letter, going by its name
    function markOf(name: string): string {
        return ({
                discord: "chat", chat: "chat", messages: "chat",
                music: "music", spotify: "music",
                mail: "mail", email: "mail",
                browser: "world", web: "world",
                notes: "pencil",
                code: "code",
                terminal: "terminal",
                files: "folder",
                steam: "gamepad", games: "gamepad"
            })[name.replace(/^special:/, "").toLowerCase()] ?? "";
    }
    // The same in kanji: talk, sound, letter, net, note, make, end, book, play. Anything else is just "special".
    function signOf(name: string): string {
        return ({ chat: "話", music: "音", mail: "信", world: "網", pencil: "記", code: "作", terminal: "端", folder: "書", gamepad: "遊" })[markOf(name)] ?? "特";
    }

    // An app's window, going by any names it has. One in a special workspace wins.
    function windowOf(names: var): var {
        const tidy = name => String(name ?? "").toLowerCase().replace(/\.desktop$/, "");
        const wanted = names.map(tidy).filter(name => name !== "");
        const found = Hyprland.toplevels.values.filter(t => wanted.includes(tidy(t.wayland?.appId || t.lastIpcObject?.class)));
        return found.find(t => tucked(t)) ?? found[0] ?? null;
    }
    // Whether it's in a special workspace. Focusing it there opens that up.
    function tucked(window: var): bool {
        return (window?.workspace?.name ?? window?.lastIpcObject?.workspace?.name ?? "").startsWith("special");
    }

    // Window sizes only update when asked for
    function refresh(): void {
        Hyprland.refreshToplevels();
    }

    // "org.kde.dolphin" -> "Dolphin"
    function appName(window: var): string {
        const id = window?.lastIpcObject?.class || window?.title || "Window";
        const last = id.split(".").filter(part => part !== "").pop() ?? id;
        return last.charAt(0).toUpperCase() + last.slice(1).replace(/[-_]/g, " ");
    }

    // An app keeps its colour wherever it can. If two different apps on the same
    // map would match, the later one moves along to the next free colour.
    function appColors(windows: var): var {
        const colors = [Theme.pink, Theme.orange, Theme.yellow, Theme.green, Theme.blue, Theme.violet];
        const chosen = {};
        const taken = new Set();
        for (const name of [...new Set(windows.map(w => appName(w)))].sort()) {
            let at = 0;
            for (const c of name)
                at = (at * 31 + c.charCodeAt(0)) % 9973;
            at %= colors.length;
            for (let tries = 0; taken.has(at) && tries < colors.length; tries++)
                at = (at + 1) % colors.length;
            taken.add(at);
            chosen[name] = colors[at];
        }
        return chosen;
    }
}
