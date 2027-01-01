import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import qs.clock
import qs.core
import qs.launcher
import qs.lock
import qs.overview
import qs.parts
import qs.services

PanelWindow {
    id: root

    anchors {
        top: !Prefs.low
        bottom: Prefs.low
        left: true
        right: true
    }

    // Where the tiles sit in the window, and where the part along the edge of the screen starts
    readonly property int line: Prefs.low ? height - Theme.tile - Theme.gap : Theme.gap
    function edgeFor(tall: real): real {
        return Prefs.low ? height - tall : 0;
    }

    // The window is taller than the bar so there's room to unfold into.
    // Only the bar's height is reserved, and the mask lets clicks through the rest.
    implicitHeight: Theme.tile + Theme.gap + 640
    // Windows get the space when it tucks away. A strip needs a gap below it as well.
    exclusiveZone: Prefs.tucks ? 0 : Theme.tile + Theme.gap * (Prefs.strip ? 2 : 1)
    WlrLayershell.namespace: "unfold-bar"
    color: "transparent"

    // Only takes the keyboard for the launcher, the clock if you opened it with a key, or while you're typing in a tile
    WlrLayershell.keyboardFocus: menu.open || wifi.typing || clock.typing || notes.typing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        // The strip, or just the edge of the screen to bring the bar back
        Region {
            y: root.edgeFor(height)
            width: Prefs.tucks || Prefs.strip ? root.width : 0
            height: root.out ? Theme.tile + Theme.gap * 2 : 3
        }
        Region {
            x: workspaces.x
            y: workspaces.y
            width: hover.tucked ? 0 : workspaces.width
            height: workspaces.height
        }
        Region {
            readonly property Section open: workspaces.unfolded
            x: workspaces.x + (open?.x ?? 0) + (open?.reachLeft ?? 0)
            y: workspaces.y + (Prefs.low ? -height : Theme.tile)
            width: open?.spanWidth ?? 0
            height: open ? open.spanHeight + open.extra - Theme.tile : 0
        }
        Reach { section: clock }
        Reach { section: media }
        Reach { section: notes }
        Reach { section: volume }
        Reach { section: wifi }
        Reach { section: bluetooth }
        Reach { section: bell }
        Reach { section: battery }
        Reach { section: power }
        Reach { section: menu }
        Reach { section: weather }
        Reach { section: vitals }
        // Only the choices. Clicks go through the labels to whatever's behind.
        Region {
            x: welcome.choicesX
            y: welcome.y + (Prefs.low ? Theme.tile - welcome.choicesY - height : welcome.choicesY)
            width: welcome.open ? welcome.across : 0
            height: welcome.choicesTall
        }
        Region {
            x: recorder.x
            y: recorder.y
            width: recorder.shown ? recorder.width : 0
            height: recorder.height
        }
    }

    HoverGate {
        id: hover
        tucks: Prefs.tucks
        tucked: Prefs.tucks && !root.out
    }

    // Tucked away, it comes back when the mouse touches the edge of the screen. It also looks in
    // when you change workspace, or something pops up from the bell.
    property bool out: true
    readonly property bool needed: edge.hovered || hover.over !== "" || hover.open !== "" || Chrono.done || bell.popHeight > 0 || glance.running || welcome.mine
    onNeededChanged: {
        if (needed) {
            tucking.stop();
            out = true;
        } else {
            tucking.restart();
        }
    }
    Timer {
        id: tucking
        interval: 600
        running: true
        onTriggered: if (!root.needed) root.out = false
    }
    Timer {
        id: glance
        interval: 1300
    }
    Connections {
        target: workspaces
        function onActiveChanged(): void {
            if (Prefs.tucks)
                glance.restart();
        }
    }
    Item {
        y: root.edgeFor(height)
        width: root.width
        height: root.out ? Theme.tile + Theme.gap * 2 : 3
        HoverHandler {
            id: edge
            enabled: Prefs.tucks
        }
    }

    // Goes dark along with everything else when the overview's out
    Rectangle {
        y: Prefs.low ? root.height - height : 0
        width: root.width
        height: Theme.tile + Theme.gap * (Prefs.strip ? 2 : 1)
        visible: !Prefs.tucks && Overview.amount > 0 && Overview.screen === root.screen?.name
        color: Theme.ink
        opacity: 0.62 * Overview.amount
    }

    // One long bar, for if you don't like gaps
    Rectangle {
        property real shown: Prefs.strip && !hover.tucked && !Locker.away ? 1 : 0
        Behavior on shown { NumberAnimation { duration: 240 * Theme.pace; easing.type: Easing.OutCubic } }
        y: root.edgeFor(height)
        width: root.width
        height: (Theme.tile + Theme.gap * 2) * shown
        visible: shown > 0
        color: Theme.smoke
    }

    // Clicking anywhere else puts the launcher away, and the clock.
    // Hyprland ends any grab when a panel takes the keyboard, so this has to start
    // after the launcher has the keyboard, or it shuts as soon as it opens.
    readonly property bool pinnedMenu: (menu.open || clock.open || notes.open) && hover.pinned
    property bool watching: false
    onPinnedMenuChanged: if (!pinnedMenu) watching = false
    Timer {
        interval: 200
        running: root.pinnedMenu && !root.watching
        onTriggered: root.watching = true
    }
    HyprlandFocusGrab {
        active: root.watching
        windows: [root]
        onCleared: if (menu.open || clock.open || notes.open) hover.shut()
    }
    Connections {
        target: Launch
        function onToggled(): void {
            const screen = Hyprland.focusedMonitor?.name ?? "";
            if (screen === "" || screen === root.screen?.name)
                menu.toggle();
        }
    }

    Connections {
        target: Chrono
        function onAsked(page: string): void {
            const screen = Hyprland.focusedMonitor?.name ?? "";
            if (screen === "" || screen === root.screen?.name)
                clock.summon(page);
        }
    }

    Connections {
        target: Notes
        function onAsked(): void {
            const screen = Hyprland.focusedMonitor?.name ?? "";
            if (notes.wanted && (screen === "" || screen === root.screen?.name))
                notes.summon();
        }
    }

    // Everything on the right sits against its neighbour, so hiding one closes the gap
    readonly property int edgeRight: width - Theme.gap
    function before(tile: Item, shown: bool): int {
        return shown ? tile.width + Theme.gap : 0;
    }
    readonly property bool swapped: Prefs.middle === "workspaces"

    LauncherTile {
        id: menu
        gate: hover
        x: Theme.gap
        y: root.line
    }

    Workspaces {
        id: workspaces
        gate: hover
        screen: root.screen
        x: root.swapped ? Math.round((root.width - width) / 2) : 56
        y: root.line
        Behavior on x {
            enabled: Prefs.moving
            NumberAnimation { duration: 320 * Theme.pace; easing.type: Easing.OutCubic }
        }
    }

    // Hides on screens too narrow to fit it beside the workspaces
    WeatherTile {
        id: weather
        gate: hover
        wanted: Prefs.shows("weather")
        visible: there && (root.swapped ? x + width + Theme.gap <= workspaces.x : x > workspaces.x + workspaces.width)
        x: root.swapped ? 56 + clock.width + Theme.gap : clockX - width - Theme.gap
        y: root.line
        // Where the clock's going, not where it's got to
        readonly property int clockX: Math.round((root.width - clock.width) / 2)
    }

    Clock {
        id: clock
        gate: hover
        x: root.swapped ? 56 : Math.round((root.width - width) / 2)
        y: root.line
    }

    // Balances the weather, on the other side of the clock. It gives way to music when there isn't room for both.
    VitalsTile {
        id: vitals
        gate: hover
        wanted: Prefs.shows("vitals")
        visible: there && x + width + Theme.gap <= (root.swapped ? workspaces.x : media.visible ? media.x : notes.at)
        x: root.swapped ? 56 + clock.width + Theme.gap + root.before(weather, weather.wanted) : weather.clockX + clock.width + Theme.gap
        y: root.line
    }

    // Hides on screens too narrow to fit it beside whatever's in the middle
    MediaTile {
        id: media
        gate: hover
        limit: root.edgeRight
        wanted: Prefs.shows("media")
        visible: there && Media.player !== null && x > (root.swapped ? workspaces.x + workspaces.width : clock.x + clock.width)
        // Makes room for the recording tile
        property real aside: recorder.shown ? recorder.width + Theme.gap : 0
        Behavior on aside {
            NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic }
        }
        x: notes.at - width - Theme.gap - aside
        y: root.line
    }

    RecordTile {
        id: recorder
        x: notes.at - width - Theme.gap
        y: root.line
    }

    NotesTile {
        id: notes
        // Where the tiles before it go, whether it's there or not
        readonly property int at: volume.at - (wanted ? width + Theme.gap : 0)
        gate: hover
        limit: root.edgeRight
        wanted: Prefs.shows("notes")
        x: volume.at - width - Theme.gap
        y: root.line
    }

    Volume {
        id: volume
        readonly property int at: wifi.at - Theme.gap - width
        gate: hover
        limit: root.edgeRight
        x: at
        y: root.line
    }

    WifiTile {
        id: wifi
        readonly property int at: bell.at - root.before(bluetooth, bluetooth.wanted) - Theme.gap - width
        gate: hover
        limit: root.edgeRight
        x: at
        y: root.line
    }

    BluetoothTile {
        id: bluetooth
        gate: hover
        limit: root.edgeRight
        wanted: Prefs.shows("bluetooth")
        x: bell.at - Theme.gap - width
        y: root.line
    }

    BellTile {
        id: bell
        readonly property int at: power.x - root.before(battery, battery.wanted) - Theme.gap - width
        gate: hover
        limit: root.edgeRight
        x: at
        y: root.line
    }

    BatteryTile {
        id: battery
        gate: hover
        wanted: fitted && Prefs.shows("battery")
        x: power.x - Theme.gap - width
        y: root.line
    }

    PowerTile {
        id: power
        gate: hover
        x: root.width - 48
        y: root.line
    }

    Welcome {
        id: welcome
        bar: hover
        screen: root.screen?.name ?? ""
        first: root.screen === Quickshell.screens[0]
        room: root.width
        workspacesAt: workspaces.x
        clockAt: clock.x
        bellAt: bell.x
        powerAt: power.x
        crowded: bell.popHeight > 0
        y: root.line
    }
}
