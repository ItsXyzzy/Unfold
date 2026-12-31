import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.services

// Where the volume and brightness strip sits: halfway up the right hand side,
// on whichever screen you're using.
PanelWindow {
    id: root

    readonly property string using: Hyprland.focusedMonitor?.name ?? ""

    anchors.right: true
    margins.right: Theme.gap
    implicitWidth: strip.implicitWidth
    implicitHeight: strip.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "unfold-levels"
    color: "transparent"

    // Gone completely when it's not needed, so it never gets in the way of a game
    visible: strip.busy
    // Clicks beside the blocks go to whatever's underneath
    mask: Region {
        x: strip.width - Theme.tile
        width: strip.open ? Theme.tile : 0
        height: strip.height
    }

    Strip {
        id: strip
        anchors.fill: parent
        open: Levels.shown && (root.using === "" || root.using === root.screen?.name)
    }
}
