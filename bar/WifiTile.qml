import Quickshell
import Quickshell.Networking
import QtQuick
import qs.core
import qs.parts
import qs.services

Section {
    id: root

    readonly property var shownNetworks: Wifi.wifiOn ? Wifi.networks.slice(0, 7) : []
    readonly property int rows: Math.max(1, shownNetworks.length)

    // The network waiting for a password
    property var asking: null
    property string again: ""
    readonly property bool typing: asking !== null

    function ask(network: var, why: string): void {
        again = why;
        asking = network;
        // Stays put while you reach for the keyboard, and while it's trying
        gate.pinned = true;
    }
    function done(): void {
        asking = null;
        again = "";
        if (gate.open === key)
            gate.pinned = false;
    }

    Connections {
        target: Wifi
        function onJoined(): void {
            if (root.open)
                root.done();
        }
        function onRefused(network: var, password: bool, why: string): void {
            if (!root.open)
                return;
            if (password)
                root.ask(network, why);
            else
                root.done();
        }
    }

    key: "wifi"
    width: Theme.tile
    spill: "mirror"
    steps: rows + 1
    spanWidth: 296
    spanHeight: Theme.tile + rows * 48

    onClicked: Wifi.toggle()
    onOpenChanged: {
        if (!open && typing)
            done();
        if (Wifi.wifi)
            Wifi.wifi.scannerEnabled = open;
    }

    face: SwitchFace {
        section: root
        live: "wifi"
        // All faint means it's on, but not connected to anything
        level: !Wifi.wifiOn ? 1 : Wifi.connected ? Wifi.bars(Wifi.connected) / 4 : 0
        color: Theme.green
        on: Wifi.wifiOn
    }

    Stem {
        section: root
        height: root.rows * 48
        color: Theme.green
        on: Wifi.wifiOn
    }

    Entry {
        section: root
        hinge: "left"
        step: 1
        held: root.shownNetworks.length > 0
        x: 48
        y: 48
        width: 248
        pressable: !Wifi.wifiOn
        icon: "wifi"
        label: Wifi.wifiOn ? "Looking around" : "Wi-Fi is off"
        busy: Wifi.wifiOn
        onPressed: Wifi.toggle()
    }

    Repeater {
        model: ScriptModel { values: root.shownNetworks }

        Entry {
            id: entry
            required property var modelData
            required property int index
            property string trouble

            readonly property bool asked: root.asking !== null && root.asking === modelData

            section: root
            hinge: index === 0 ? "left" : "top"
            step: 1 + index
            x: 48
            y: 48 + index * 48
            width: 248
            bars: Wifi.bars(modelData)
            label: modelData?.name ?? ""
            on: modelData?.connected ?? false
            busy: Wifi.joining === modelData || (modelData?.stateChanging ?? false)
            note: trouble || (Wifi.joining === modelData ? "Joining" : "")
            noteIcon: modelData && !modelData.known && !Wifi.open(modelData) ? "lock" : ""
            showField: asked
            removable: (modelData?.known ?? false) && Wifi.joining !== modelData
            onRemoved: Wifi.forget(modelData)

            Behavior on y {
                NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic }
            }

            onAskedChanged: {
                password.text = "";
                password.plain = false;
                // Once it's on screen, or it won't take the keyboard
                if (asked)
                    Qt.callLater(() => password.forceActiveFocus());
            }
            onPressed: {
                trouble = "";
                if (modelData.connected)
                    modelData.disconnect();
                else if (modelData.known || Wifi.open(modelData))
                    Wifi.join(modelData, "");
                else if (Wifi.takesPassword(modelData))
                    root.ask(modelData, "");
                else
                    complain("Needs setup");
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
            Connections {
                target: Wifi
                function onRefused(network: var, password: bool, why: string): void {
                    if (network === entry.modelData && !password)
                        entry.complain(why);
                }
            }

            field: [
                Label {
                    height: parent.height
                    visible: password.text === ""
                    verticalAlignment: Text.AlignVCenter
                    text: root.again ? `${root.again}. Try again` : "Password"
                    color: root.again ? Theme.red : Theme.paper
                    opacity: root.again ? 1 : 0.6
                    font.pixelSize: 16
                },
                TextInput {
                    id: password
                    property bool plain: false
                    width: parent.width - 34
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: plain ? TextInput.Normal : TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    color: Theme.paper
                    selectionColor: Theme.green
                    font.family: Theme.font
                    font.pixelSize: 16
                    clip: true
                    onVisibleChanged: if (visible && entry.asked) forceActiveFocus()
                    onAccepted: {
                        // Every Wi-Fi password is at least eight long
                        if (text.length < 8) {
                            root.again = "Too short";
                            text = "";
                            return;
                        }
                        const secret = text;
                        const network = entry.modelData;
                        root.asking = null;
                        root.again = "";
                        Wifi.join(network, secret);
                    }
                    Keys.onEscapePressed: root.done()
                },
                // Hold to see what you've typed
                Item {
                    anchors.right: parent.right
                    width: 28
                    height: parent.height
                    visible: password.text !== ""
                    Icon {
                        anchors.centerIn: parent
                        size: 18
                        name: "eye"
                        opacity: password.plain ? 1 : 0.6
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressedChanged: password.plain = pressed
                    }
                }
            ]
        }
    }
}
