pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// Whether the welcome's up, and which keys it says. It opens by itself the first time,
// and when you type !welcome in the launcher.
Singleton {
    id: root

    property bool open: false
    // The screen it's on. Empty is the first one.
    property string screen: ""

    // What setup gave a key: { "launcher toggle": "Tap Super" }. Empty if you did it by hand.
    readonly property var keys: {
        const found = {};
        for (const line of said.text().split("\n")) {
            const [call, name] = line.split("|");
            if (name)
                found[call] = name;
        }
        return found;
    }

    function show(): void {
        screen = Hyprland.focusedMonitor?.name ?? "";
        // Once the launcher's out of the way
        soon.interval = 300;
        soon.restart();
    }
    // Only counts as seen once you've said so
    function shut(): void {
        soon.stop();
        open = false;
        seen.setText("yes\n");
    }

    Timer {
        id: soon
        // Lets the bar unfold first
        interval: 1200
        onTriggered: root.open = true
    }

    FileView {
        id: said
        path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/unfold/keys`
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
    FileView {
        id: seen
        path: Quickshell.statePath("welcomed")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: if (seen.text() === "") soon.start()
}
