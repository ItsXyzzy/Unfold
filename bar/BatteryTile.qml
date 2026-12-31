import Quickshell
import Quickshell.Services.UPower
import QtQuick
import qs.core
import qs.parts

Section {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property real charge: device?.percentage ?? 0
    readonly property bool charging: device?.state === UPowerDeviceState.Charging
    readonly property bool pluggedIn: !UPower.onBattery
    readonly property bool low: UPower.onBattery && charge <= 0.15
    readonly property color accent: low ? Theme.red : pluggedIn ? Theme.green : Theme.yellow
    readonly property string percent: Math.round(charge * 100)

    readonly property string time: {
        const seconds = charging ? device.timeToFull : UPower.onBattery ? device?.timeToEmpty ?? 0 : 0;
        if (seconds <= 0)
            return "";
        const minutes = Math.round(seconds / 60);
        return minutes < 60 ? `${minutes}m` : `${Math.floor(minutes / 60)}h ${minutes % 60}m`;
    }

    key: "battery"
    width: 104
    // False on desktops, or if UPower isn't running
    readonly property bool fitted: device?.isLaptopBattery ?? false
    upright: true
    steps: 4
    spanLeft: -96
    spanWidth: 200
    spanHeight: 7 * 48

    face: MeterFace {
        section: root
        live: "battery"
        charging: root.charging
        text: root.percent
        value: root.charge
        color: root.accent
        alert: root.low
    }

    Block {
        id: tank
        section: root
        hinge: "stretch"
        y: Theme.tile
        width: root.width
        height: 192

        Level {
            anchors.fill: parent
            big: true
            interactive: false
            value: root.charge
            landed: tank.landed
            color: root.accent
        }
    }

    Block {
        section: root
        step: 2
        y: 5 * 48
        width: root.width
        height: 88

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Label {
            x: 12
            y: 16
            text: root.time || (root.pluggedIn ? "Plugged in" : "On battery")
            font.pixelSize: root.time ? 20 : 16
            weight: 700
        }
        Label {
            x: 12
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            text: {
                const watts = `${Math.abs(root.device?.changeRate ?? 0).toFixed(1)} W`;
                return root.time ? `${root.charging ? "to full" : "left"}, ${watts}` : watts;
            }
            font.pixelSize: 13
        }
    }

    Repeater {
        model: [
            { name: "Saver", icon: "moon", profile: PowerProfile.PowerSaver },
            { name: "Normal", icon: "square", profile: PowerProfile.Balanced },
            ...(PowerProfiles.hasPerformanceProfile ? [{ name: "Fast", icon: "bolt", profile: PowerProfile.Performance }] : [])
        ]

        Block {
            id: mode
            required property var modelData
            required property int index
            readonly property bool on: PowerProfiles.profile === modelData.profile
            readonly property color ink: on ? Theme.ink : Theme.paper

            section: root
            hinge: index === 0 ? "right" : "top"
            step: 1 + index
            x: -96
            y: 48 + index * 96
            width: 88
            height: 88

            Rectangle {
                anchors.fill: parent
                color: mode.on ? Theme.yellow : Theme.smoke
                border.width: mode.on ? 0 : Theme.stroke
                border.color: Theme.idle
                Behavior on color { ColorAnimation { duration: 120 * Theme.pace } }
            }
            Icon {
                x: 12
                y: 12
                size: 26
                name: mode.modelData.icon
                color: mode.ink
            }
            Label {
                x: 12
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                text: mode.modelData.name
                color: mode.ink
                font.pixelSize: 15
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: PowerProfiles.profile = mode.modelData.profile
            }
        }
    }
}
