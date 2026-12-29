pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Gives Hyprland the colours for window borders, so they match the workspaces in the bar,
// kitty the ones for its tabs and cursor, Discord a whole theme if it has Vencord, and Thunar
// and Zen theirs if you've asked for it.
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
    Component.onCompleted: {
        written = store.text();
        kittyWritten = kittyStore.text();
        settling.restart();
    }

    // Waits until you've stopped flicking through colours
    onWantedChanged: settling.restart()
    onKittyWantedChanged: settling.restart()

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
            done`, "sh", Quickshell.shellPath("extras/discord/unfold.theme.css"), names.map(name => `s/--unfold-${name}: #[0-9A-Fa-f]*;/--unfold-${name}: ${c[name]};/`).join(";")];
        dressing.running = true;
    }
    Process {
        id: dressing
    }
    // Zen's colours, for the theme at github.com/ItsXyzzy/Unfold-Zen. Only goes in profiles that have it.
    function browse(): void {
        const c = Theme.picked;
        const lines = ["pink", "orange", "yellow", "green", "blue", "violet"].map(name => `  --unfold-${name}: ${c[name]};`);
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
        painting.command = [Quickshell.shellPath("extras/thunar/dress"), ...["pink", "orange", "yellow", "green", "blue", "violet"].map(name => c[name].replace("#", "").toUpperCase())];
        painting.running = true;
    }
    Process {
        id: painting
    }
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
            root.dress();
            root.paint();
            root.browse();
        }
    }
    Process {
        id: telling
        command: ["hyprctl", "reload", "config-only"]
    }
    // Every kitty that's open reads its settings again, once both files are down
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
