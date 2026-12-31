import QtQuick
import qs.core

// Icons that show how much of something there is: battery, volume or wifi.
// They're on the same 20x20 grid as Icon.qml. Parts that aren't in use stay, only fainter.
Item {
    id: root

    property string kind
    // How full, loud or strong, from 0 to 1
    property real level: 0
    property bool muted: false
    // Fills up over and over
    property bool charging: false
    property color color: Theme.paper
    property real size: 20
    // As in Icon.qml, for the lock screen
    property bool steady: false

    implicitWidth: size
    implicitHeight: size

    // Each part lights up once the level is past `over`
    readonly property var parts: ({
            volume: [
                { fill: "M1 7h3l5-4v14l-5-4H1z", line: "", over: -1 },
                { fill: "", line: "M12.500 8v4", over: 0 },
                { fill: "", line: "M15.500 5.500v9", over: 0.34 },
                { fill: "", line: "M18.500 3v14", over: 0.67 }
            ],
            muted: [
                { fill: "M1 7h3l5-4v14l-5-4H1z", line: "M12 7l6 6M18 7l-6 6", over: -1 }
            ],
            wifi: [
                { fill: "M10 14l3 3-3 3-3-3z", line: "", over: 0 },
                { fill: "", line: "M5 13.500l5-5 5 5", over: 0.25 },
                { fill: "", line: "M2.500 10l7.500-7 7.500 7", over: 0.5 }
            ]
        })

    Repeater {
        model: root.parts[root.kind === "volume" && root.muted ? "muted" : root.kind] ?? []
        Icon {
            required property var modelData
            glyph: modelData
            size: root.size
            steady: root.steady
            color: root.color
            opacity: root.level > modelData.over ? 1 : 0.28
            Behavior on opacity { NumberAnimation { duration: 160 * Theme.pace } }
        }
    }

    // The battery is made of blocks, so its charge can be any amount
    Item {
        id: battery
        visible: root.kind === "battery"
        width: 20
        height: 20
        scale: root.size / 20
        transformOrigin: Item.TopLeft

        // While charging it climbs a quarter at a time, then drops back to where it really is
        property int climb: 0
        readonly property real charge: Math.max(0, Math.min(1, root.level))
        readonly property bool climbing: root.charging && charge < 1 && Theme.lively && visible
        onClimbingChanged: climb = 0
        Timer {
            running: battery.climbing
            interval: 900
            repeat: true
            onTriggered: battery.climb = battery.charge + battery.climb * 0.25 >= 1 ? 0 : battery.climb + 1
        }

        Rectangle {
            y: 4
            width: 18
            height: 12
            color: "transparent"
            border.width: 2
            border.color: root.color
        }
        Rectangle {
            x: 18
            y: 8
            width: 2
            height: 4
            color: root.color
        }
        Rectangle {
            x: 3
            y: 7
            // A sliver always shows, so it never looks missing
            width: Math.max(1, 12 * Math.min(1, battery.charge + battery.climb * 0.25))
            height: 6
            color: root.color
            Behavior on width { NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic } }
        }
    }
}
