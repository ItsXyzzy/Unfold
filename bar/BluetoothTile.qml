import Quickshell
import Quickshell.Bluetooth
import QtQuick
import qs.core
import qs.parts

Section {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false

    // Yours, then anything nearby while you're adding one
    readonly property var paired: on ? [...Bluetooth.devices.values].filter(d => d.paired || d.connected).sort((a, b) => {
        return b.connected - a.connected || a.name.localeCompare(b.name);
    }).slice(0, 6) : []
    // Nameless ones are only an address, which is no use to anyone
    readonly property var nearby: on && looking ? [...Bluetooth.devices.values].filter(d => !d.paired && !d.connected && d.deviceName !== "").sort((a, b) => {
        return a.name.localeCompare(b.name);
    }).slice(0, 5) : []
    readonly property int rows: on ? paired.length + 1 + nearby.length : 1

    property bool looking: false

    function toggle(): void {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }
    function look(yes: bool): void {
        looking = yes && on;
        if (!adapter || !on)
            return;
        if (looking)
            adapter.pairable = true;
        if (adapter.discovering !== looking)
            adapter.discovering = looking;
    }

    // The one being added. Kept up here because its row goes as soon as it's paired.
    property var adding: null
    function add(device: var): void {
        if (device.pairing)
            return;
        adding = device;
        device.pair();
    }
    Connections {
        target: root.adding
        function onPairedChanged(): void {
            const device = root.adding;
            if (!device?.paired)
                return;
            root.adding = null;
            // Trusted lets it come back by itself next time
            device.trusted = true;
            root.look(false);
            if (!device.connected)
                device.connect();
        }
    }

    key: "bluetooth"
    width: Theme.tile
    spill: "mirror"
    steps: rows + 1
    spanWidth: 248
    spanHeight: reach

    // Never shrinks while it's open, so it can't close under the mouse
    readonly property int depth: Theme.tile + rows * 48
    property int reach: depth
    onDepthChanged: reach = open ? Math.max(reach, depth) : depth
    onOpenChanged: {
        reach = depth;
        if (!open)
            look(false);
    }
    onOnChanged: if (!on) looking = false

    onClicked: toggle()

    face: SwitchFace {
        section: root
        icon: "bluetooth"
        color: Theme.blue
        on: root.on
        // A square for each thing that's connected
        pips: root.paired.filter(d => d.connected).length
    }

    Stem {
        section: root
        height: root.rows * 48
        color: Theme.blue
        on: root.on
        Behavior on height { NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic } }
    }

    Entry {
        section: root
        hinge: "left"
        step: 1
        held: root.on
        x: 48
        y: 48
        width: 200
        icon: "bluetooth"
        label: root.adapter ? "Bluetooth is off" : "No Bluetooth"
        pressable: root.adapter !== null
        onPressed: root.toggle()
    }

    component Row: Entry {
        id: entry
        required property var modelData
        required property int index
        property string trouble
        readonly property bool fresh: !(modelData?.paired ?? true)

        section: root
        x: 48
        width: 200
        color: Theme.blue
        icon: {
            const kind = modelData?.icon ?? "";
            if (/head|audio-card|speaker/.test(kind))
                return /speaker|audio-card/.test(kind) ? "speaker" : "headphones";
            if (/mouse|tablet/.test(kind))
                return "mouse";
            if (/keyboard/.test(kind))
                return "keyboard";
            if (/gaming|joystick/.test(kind))
                return "gamepad";
            if (/phone/.test(kind))
                return "phone";
            return "bluetooth";
        }
        label: modelData?.name ?? ""
        on: modelData?.connected ?? false
        busy: (modelData?.pairing ?? false) || modelData?.state === BluetoothDeviceState.Connecting || modelData?.state === BluetoothDeviceState.Disconnecting
        note: trouble || (modelData?.pairing ? "Pairing" : on && modelData.batteryAvailable ? Math.round(modelData.battery * 100) : "")

        Behavior on y {
            NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic }
        }
        function complain(what: string): void {
            trouble = what;
            forgive.restart();
        }
        Timer {
            id: forgive
            interval: 4000
            onTriggered: entry.trouble = ""
        }
    }

    Repeater {
        model: ScriptModel { values: root.paired }

        Row {
            id: mine
            hinge: index === 0 ? "left" : "top"
            step: 1 + index
            y: 48 + index * 48
            removable: true
            onRemoved: modelData.forget()
            onPressed: modelData.connected ? modelData.disconnect() : modelData.connect()

            property bool tried: false
            Connections {
                target: mine.modelData
                function onStateChanged(): void {
                    if (mine.modelData.state === BluetoothDeviceState.Connecting)
                        mine.tried = true;
                    else if (mine.tried) {
                        mine.tried = false;
                        if (!mine.modelData.connected)
                            mine.complain("No answer");
                    }
                }
            }
        }
    }

    // Looking takes the radio away from your headphones a little, so it waits to be asked
    Entry {
        section: root
        hinge: root.paired.length === 0 ? "left" : "top"
        step: 1 + root.paired.length
        held: !root.on
        x: 48
        y: 48 + root.paired.length * 48
        width: 200
        color: Theme.blue
        icon: "plus"
        busy: root.looking
        label: !root.looking ? "Add a device" : root.nearby.length === 0 ? "Looking around" : "Pick one"
        onPressed: root.look(!root.looking)
        Behavior on y { NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic } }
    }

    Repeater {
        model: ScriptModel { values: root.nearby }

        Row {
            id: found
            step: 0
            y: 48 + (root.paired.length + 1 + index) * 48
            onPressed: root.add(modelData)

            Connections {
                target: found.modelData
                function onPairingChanged(): void {
                    if (!found.modelData.pairing && !found.modelData.paired)
                        found.complain("Couldn't pair");
                }
            }
        }
    }
}
