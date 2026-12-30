import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// Where the overview sits: over every window, but not the bar.
PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "unfold-overview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "transparent"
    // Something full screen hides the bar, so there's nothing to leave room for
    exclusionMode: covered ? ExclusionMode.Ignore : ExclusionMode.Auto
    property bool covered: false
    readonly property bool filled: {
        const here = Hyprland.monitors?.values.find(one => one.name === Overview.screen)?.activeWorkspace;
        return Hyprland.toplevels.values.some(one => one.lastIpcObject?.fullscreen >= 2 && one.lastIpcObject.workspace?.id === here?.id);
    }
    // Settled before it's shown, so it can't change size while you're using it
    onFilledChanged: settle()
    Connections {
        target: Overview
        function onOpenChanged(): void { root.settle(); }
    }
    function settle(): void {
        if (Overview.open && !(view.item?.started ?? false))
            covered = filled;
    }

    screen: Quickshell.screens.find(one => one.name === Overview.screen) ?? Quickshell.screens[0]
    visible: Overview.open

    // Only there while it's up, so nothing's being drawn the rest of the time
    Loader {
        id: view
        anchors.fill: parent
        active: Overview.open && root.backingWindowVisible
        focus: true
        sourceComponent: OverviewView {
            focus: true
            tall: root.screen?.height ?? height
        }
    }
    // If it couldn't be shown, give the keyboard back
    Timer {
        interval: 1500
        running: Overview.open && !(view.item?.started ?? false)
        onTriggered: {
            console.warn("Couldn't open the overview:", root.width, root.height, view.status, root.screen?.name);
            Overview.finished();
        }
    }
}
