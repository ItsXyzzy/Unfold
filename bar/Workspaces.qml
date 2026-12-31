import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.core
import qs.parts
import qs.services

Item {
    id: root

    required property HoverGate gate
    required property var screen

    // Each screen shows its own workspace as the active one
    readonly property int active: Hyprland.monitorFor(screen)?.activeWorkspace?.id ?? Hyprland.focusedWorkspace?.id ?? 0
    property int last: 0

    // Special Workspaces 
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)
    readonly property var specials: Hyprland.workspaces.values.map(w => w.name).filter(n => n.startsWith("special:"))
    property string openSpecial: ""
    readonly property int openIndex: specials.indexOf(openSpecial)

    // Which one is unfolded, so the bar knows where clicks should land
    property Section unfolded: null

    // Dots are closer together, apart from the long one
    readonly property int pitch: (Prefs.dots ? 14 : Theme.tile) + Theme.gap
    readonly property int long: Prefs.dots && active >= 1 && active <= Desktop.count ? 24 : 0
    readonly property int specialStart: Desktop.count * pitch + long + Theme.gap
    readonly property int specialLong: Prefs.dots && openIndex >= 0 ? 24 : 0
    width : specials.length ? specialStart + specials.length * pitch - Theme.gap + specialLong : Desktop.count * pitch - Theme.gap + long
    height: Theme.tile
    z: unfolded ? 2 : 1

    onActiveChanged: {
        const forwards = active > last;
        for (let i = 0; i < list.count; i++)
            list.itemAt(i)?.turn(i + 1 === active, forwards);
        last = active;
    }

    function syncSpecial(): void {
    const s = monitor?.lastIpcObject?.specialWorkspace;
    if (s)
        openSpecial = s.name;
    }

    function toggleSpecial(full: string): void {
        const name = full.replace(/^special:/, "");
        // The toggle acts on the focused monitor, so focus this one first
        if (Hyprland.usingLua) {
            Hyprland.dispatch(`hl.dsp.focus({ monitor = ${JSON.stringify(monitor.name)} })`);
            Hyprland.dispatch(`hl.dsp.workspace.toggle_special(${JSON.stringify(name)})`);
        } else {
            Hyprland.dispatch(`focusmonitor ${monitor.name}`);
            Hyprland.dispatch(`togglespecialworkspace ${name}`);
        }
    }
    
    Component.onCompleted: {
        Hyprland.refreshMonitors();
        syncSpecial();
    }

    Connections {
        target: root.monitor
        function onLastIpcObjectChanged(): void { root.syncSpecial(); }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event: var): void {
            if (event.name !== "activespecial")
                return;
            const [name, monitorName] = event.parse(2);
            if (monitorName === root.monitor?.name)
                root.openSpecial = name;
        }
    }

    Roller {
        id: roller
        onStepped: by => {
            const next = Math.max(1, Math.min(Desktop.count, root.active - by));
            if (next !== root.active)
                Desktop.show(next);
        }
    }

    Repeater {
        id: list
        model: Desktop.count

        Workspace {
            id: tile
            required property int index

            gate: root.gate
            key: "workspace" + number
            number: index + 1
            x: index * root.pitch + (number > root.active ? root.long : 0)
            Behavior on x {
                enabled: Prefs.dots || Prefs.moving
                NumberAnimation {
                    duration: 300 * Theme.pace
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.swingCurve
                }
            }

            onScrolled: steps => roller.roll(steps)
            onOpenChanged: {
                if (open)
                    root.unfolded = tile;
                else if (root.unfolded === tile)
                    root.unfolded = null;
            }
            Component.onCompleted: {
                settle(number === root.active);
                root.last = root.active;
            }
        }
    }

    Repeater {
        model: ScriptModel { values: root.specials }
    
        Workspace {
            id: extra
            required property int index
            required property string modelData
            readonly property bool shown: modelData === root.openSpecial
    
            gate: root.gate
            key: modelData
            number: 0
            special: modelData
            x: root.specialStart + index * root.pitch + (root.openIndex >= 0 && index > root.openIndex ? root.specialLong : 0)
    
            onChosen: root.toggleSpecial(modelData)
            onShownChanged: turn(shown, true)
            onOpenChanged: {
                if (open)
                    root.unfolded = extra;
                else if (root.unfolded === extra)
                    root.unfolded = null;
            }
            Component.onCompleted: settle(shown)
            Component.onDestruction: {
                if (root.unfolded === extra)
                    root.unfolded = null;
            }
        }
    }
}
