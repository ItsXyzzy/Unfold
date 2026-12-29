import Quickshell
import Quickshell.Wayland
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
