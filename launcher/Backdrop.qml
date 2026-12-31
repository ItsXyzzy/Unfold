import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.lock

// The desktop's wallpaper, behind everything
PanelWindow {
    id: root

    readonly property var workspace: Hyprland.monitorFor(screen)?.activeWorkspace ?? null
    readonly property bool bare: (workspace?.toplevels.values.length ?? 0) === 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // Goes under the bar instead of stopping below it
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "unfold-wallpaper"
    color: Theme.ink

    Wallpaper {
        anchors.fill: parent
        source: Wallpapers.look(Wallpapers.picture)
        // Videos cost battery, so unplugged they only play when there's nothing in front.
        // They hold still for anything fullscreen, behind the lock screen, and in power saver mode.
        playing: !Locker.away && !(workspace?.hasFullscreen ?? false) && PowerProfiles.profile !== PowerProfile.PowerSaver && (!UPower.onBattery || bare)
    }
}
