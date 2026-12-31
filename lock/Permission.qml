import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import Quickshell.Wayland
import QtQuick

// Pops up when an app needs your password to change something on the system.
// Polkit checks it. This only asks, and passes on what you type.
PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "unfold-permission"
    WlrLayershell.keyboardFocus: card.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    // Waits for you to unlock first. Opening afresh gets it the keyboard back.
    visible: card.busy && !Locker.away

    // On the screen you're using when it's asked for
    Connections {
        target: card
        function onStarting(): void {
            const name = Hyprland.focusedMonitor?.name ?? "";
            root.screen = Quickshell.screens.find(screen => screen.name === name) ?? Quickshell.screens[0];
        }
    }

    PolkitAgent {
        id: polkit
    }
    Timer {
        running: true
        interval: 3000
        onTriggered: if (!polkit.isRegistered) console.warn("Password prompts are off. Something else may already be showing them.")
    }

    PermissionCard {
        id: card
        anchors.fill: parent
        agent: polkit
    }
}
