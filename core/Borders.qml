pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.launcher
import qs.services

// Gives Hyprland the colours for window borders, so they match the workspaces in the bar,
// kitty the ones for its tabs and cursor, Discord a whole theme if it has Vencord, and Thunar,
// Zen and Spotify theirs if you've asked for it.
// The last five can be made of the same thing as the bar's tiles too.
// It writes them down and asks Hyprland to look again. config/unfold.lua over there does the rest,
// which means the borders are right from login, and switching workspace never waits for this.
Singleton {
    id: root

    // Something has to mention this file for it to start
    function wake(): void {}

    // In the order Workspace.qml uses them. The final colours, not the ones on the way.
    readonly property string wanted: {
        const c = Theme.picked;
        const list = [c.pink, c.orange, c.yellow, c.green, c.blue].map(hex => `"${hex.replace("#", "").toUpperCase()}"`);
        return `-- Written by unfold. Changes here won't last.\nreturn { ${list.join(", ")}, glass = ${Prefs.tiles === "glass"} }\n`;
    }
    property string written: ""
    // kitty's tabs read the list above. This is for the rest of it.
    readonly property string kittyWanted: {
        const c = Theme.picked;
        return `# Written by unfold. Changes here won't last.\ncursor ${c.violet}\nselection_background ${c.violet}\nactive_border_color ${c.violet}\nurl_color ${c.blue}\n`;
    }
    property string kittyWritten: ""

    // What the apps are made of. The same as Theme.qml, but it can't be read from there: that one
    // fades between them, and goes dark when it's locked.
    //   tile    windows and panels        solid   menus, and anything else you couldn't read through
    //   paper   writing                   lift    under the mouse
    readonly property var skins: ({
            smoke: { tile: "rgba(18, 12, 32, 0.8)", clear: 0.8, solid: "#120C20", paper: "#FFFFFF", lift: "#3A2F56" },
            glass: { tile: "rgba(18, 12, 32, 0.52)", clear: 0.52, solid: "#120C20", paper: "#FFFFFF", lift: "#3A2F56" },
            black: { tile: "#000000", clear: 1, solid: "#000000", paper: "#FFFFFF", lift: "#3A2F56" },
            white: { tile: "#FFFFFF", clear: 1, solid: "#FFFFFF", paper: "#120C20", lift: "#E3DDEF" }
        })
    readonly property string skinName: Prefs.apps === "match" ? Prefs.tiles : "smoke"
    readonly property var skin: skins[skinName]
    readonly property bool light: skinName === "white"
    onSkinChanged: settling.restart()

    // For the kitty.conf in extras. Kept apart from the colours, so using just those leaves your background alone.
    readonly property string tilesWanted: {
        const lines = [`background ${skin.solid}`, `background_opacity ${skin.clear}`, `foreground ${skin.paper}`, `inactive_border_color ${light ? skin.lift : "#2B2145"}`];
        // The usual ones are too bright to read on white. Black and white swap over, like most light themes.
        if (light)
            lines.push(...["#E3DDEF", "#C62F3B", "#0B7A4F", "#8A5F00", "#1565B8", "#7443D6", "#0B7480", "#3A2F56", "#6B6285", "#A81E2C", "#086340", "#6F4C00", "#0F4F93", "#5C2FBA", "#075C66", "#120C20"].map((hex, i) => `color${i} ${hex}`),
                "# For faint writing, and anything that picks its own colours", "dim_opacity 0.7", "text_fg_override_threshold 4.5 ratio");
        return `# Written by unfold. Changes here won't last.\n${lines.join("\n")}\n`;
    }
    property string tilesWritten: ""

    readonly property string folder: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/unfold`

    FileView {
        id: store
        path: root.folder + "/borders.lua"
        blockLoading: true
        printErrors: false
        onSaved: {
            telling.running = true;
            nudging.restart();
        }
    }
    FileView {
        id: kittyStore
        path: root.folder + "/kitty.conf"
        blockLoading: true
        printErrors: false
        onSaved: nudging.restart()
    }
    FileView {
        id: tilesStore
        path: root.folder + "/kitty-tiles.conf"
        blockLoading: true
        printErrors: false
        onSaved: nudging.restart()
    }
    Component.onCompleted: {
        written = store.text();
        tilesWritten = tilesStore.text();
        kittyWritten = kittyStore.text();
        settling.restart();
    }

    // Waits until you've stopped flicking through colours
    onWantedChanged: settling.restart()
    onKittyWantedChanged: settling.restart()

    readonly property var materials: ["tile", "solid", "paper", "lift"].map(name => [name, skin[name]])

    // Fills the colours into the theme and puts it where Vencord looks, which reloads it by itself.
    // Does nothing if you don't have Vencord or Vesktop.
    function dress(): void {
        const c = Theme.picked;
        const names = ["pink", "orange", "yellow", "green", "blue", "violet"];
        dressing.command = ["sh", "-c", `
            theme="$1"; swaps="$2"
            for app in Vencord vesktop; do
                dir="\${XDG_CONFIG_HOME:-$HOME/.config}/$app/themes"
                [ -d "$dir" ] || continue
                sed "$swaps" "$theme" > "$dir/.unfold.part" || continue
                if cmp -s "$dir/.unfold.part" "$dir/unfold.theme.css"; then rm "$dir/.unfold.part"; else mv "$dir/.unfold.part" "$dir/unfold.theme.css"; fi
            done`, "sh", Quickshell.shellPath("extras/discord/unfold.theme.css"), [...names.map(name => [name, c[name]]), ...materials, ["deepen", light ? "45%" : "0%"]].map(([name, value]) => `s/--unfold-${name}: [^;]*;/--unfold-${name}: ${value};/`).join(";")];
        dressing.running = true;
    }
    Process {
        id: dressing
    }
    // Zen's colours, for the theme at github.com/ItsXyzzy/Unfold-Zen. Only goes in profiles that have it.
    function browse(): void {
        const c = Theme.picked;
        const lines = ["pink", "orange", "yellow", "green", "blue", "violet"].map(name => `  --unfold-${name}: ${c[name]};`);
        lines.push(...materials.map(([name, value]) => `  --unfold-${name}: ${value};`), `  --unfold-scheme: ${light ? "light" : "dark"};`);
        browsing.command = ["sh", "-c", `
            for dir in "\${XDG_CONFIG_HOME:-$HOME/.config}"/zen/*/chrome "$HOME"/.zen/*/chrome; do
                [ -d "$dir/sine-mods/unfold" ] || continue
                printf '%s\\n' "$1" > "$dir/.unfold.part" || continue
                if cmp -s "$dir/.unfold.part" "$dir/unfold-colours.css"; then rm "$dir/.unfold.part"; else mv "$dir/.unfold.part" "$dir/unfold-colours.css"; fi
            done`, "sh", `/* Written by unfold. Changes here won't last. */\n:root {\n${lines.join("\n")}\n}`];
        browsing.running = true;
    }
    Process {
        id: browsing
    }
    // Thunar's colours and folders. The folders are only made if extras/thunar/setup has been run.
    function paint(): void {
        const c = Theme.picked;
        painting.command = [Quickshell.shellPath("extras/thunar/dress"), ...["pink", "orange", "yellow", "green", "blue", "violet"].map(name => c[name].replace("#", "").toUpperCase()), ...materials.map(one => one[1])];
        painting.running = true;
    }
    Process {
        id: painting
    }
    // Spotify's, and your wallpaper, because it can't be see-through by itself. Only if
    // extras/spotify/setup has been run.
    readonly property string wall: Wallpapers.moves(Wallpapers.picture) ? Wallpapers.stills[Wallpapers.picture] ?? "" : Wallpapers.picture
    onWallChanged: settling.restart()
    function tune(): void {
        const c = Theme.picked;
        tuning.command = [Quickshell.shellPath("extras/spotify/dress"), ...["pink", "orange", "yellow", "green", "blue", "violet"].map(name => `${c[name]}`), ...materials.map(one => one[1]), light ? "light" : "dark", wall];
        tuning.running = true;
    }
    Process {
        id: tuning
    }
    // An update to Spotify clears out its folder, so this checks each time it opens
    readonly property bool listening: Media.players.some(player => player.dbusName.includes("spotify"))
    onListeningChanged: if (listening) settling.restart()
    Timer {
        id: settling
        interval: 700
        onTriggered: {
            if (root.wanted !== root.written) {
                root.written = root.wanted;
                store.setText(root.wanted);
            }
            if (root.kittyWanted !== root.kittyWritten) {
                root.kittyWritten = root.kittyWanted;
                kittyStore.setText(root.kittyWanted);
            }
            if (root.tilesWanted !== root.tilesWritten) {
                root.tilesWritten = root.tilesWanted;
                tilesStore.setText(root.tilesWanted);
            }
            root.dress();
            root.paint();
            root.browse();
            root.tune();
        }
    }
    Process {
        id: telling
        command: ["hyprctl", "reload", "config-only"]
    }
    // Every kitty that's open reads its settings again, once they're all down
    Timer {
        id: nudging
        interval: 150
        onTriggered: tellingKitty.running = true
    }
    Process {
        id: tellingKitty
        command: ["sh", "-c", 'pkill -USR1 -u "$(id -u)" -x "kitty|\\.kitty-wrapped"']
    }
}
