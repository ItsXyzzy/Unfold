import QtQuick
import qs.core
import qs.lock
import qs.parts
import qs.services

// Performance. The tile is a live graph, and opens into the processor,
// the graphics, every thread, and a map of what's using it all.
Section {
    id: root

    property bool byLoad: false
    readonly property color hue: Vitals.hue(Vitals.load)

    key: "vitals"
    width: 136
    upright: true
    steps: 12
    spanWidth: 520
    spanHeight: 584

    onOpenChanged: Vitals.opened += open ? 1 : -1
    Component.onDestruction: if (open) Vitals.opened--

    // Mostly the load, with a look at the other numbers now and then
    readonly property var facts: [
        { icon: "chip", text: `${Math.round(Vitals.load * 100)}%`, hue: hue },
        ...(Vitals.heat > 0 ? [{ icon: "thermometer", text: `${Math.round(Vitals.heat)}°`, hue: Vitals.heat < 60 ? Theme.green : Vitals.heat < 80 ? Theme.yellow : Theme.red }] : []),
        { icon: "layers", text: `${(Vitals.used / 1048576).toFixed(1)} GB`, hue: Vitals.hue(Vitals.fullness) }
    ]
    property int fact: 0
    readonly property var showing: facts[fact] ?? facts[0]
    Timer {
        running: Theme.lively && !root.open && root.visible && !Locker.away
        interval: root.fact === 0 ? 20000 : 6000
        repeat: true
        onTriggered: root.fact = (root.fact + 1) % root.facts.length
        onRunningChanged: if (!running) root.fact = 0
    }

    // Bars side by side, one per reading
    component Graph: Row {
        id: graph
        property int count: 20
        property real gap: 1
        property real landed: 1
        property bool flat: false
        readonly property real pitch: width / count
        Repeater {
            model: graph.count
            Item {
                id: slot
                required property int index
                readonly property real level: Vitals.history[Vitals.history.length - graph.count + index] ?? 0
                width: graph.pitch
                height: graph.height
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width - graph.gap
                    height: Math.max(2, slot.level * graph.height * graph.landed)
                    color: graph.flat ? Theme.ink : Vitals.hue(slot.level)
                    Behavior on height { NumberAnimation { duration: 400 * Theme.pace; easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    face: Item {
        anchors.fill: parent

        Graph {
            x: Theme.tile
            width: parent.width - x
            height: parent.height
            count: 24
            opacity: 0.5
        }
        Rectangle {
            width: Theme.tile
            height: Theme.tile
            color: root.showing.hue
            Behavior on color { ColorAnimation { duration: 300 * Theme.pace } }
        }
        Rectangle {
            width: parent.width
            height: root.open ? parent.height : 0
            color: root.showing.hue
            Behavior on height { NumberAnimation { duration: 120 * Theme.pace; easing.type: Easing.OutQuad } }
        }
        Icon {
            x: 10
            y: 10
            name: root.showing.icon
            color: Theme.ink
        }
        // Numbers change too often to fold every time, so only a new subject does
        Item {
            x: Theme.tile
            width: parent.width - x
            height: parent.height
            Label {
                id: words
                property string kind: root.showing.icon
                property real lean: 0
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.showing.text
                color: root.open ? Theme.ink : Theme.paper
                onKindChanged: turn.restart()
                opacity: 1 - Math.abs(lean) / 90
                transform: Rotation {
                    origin.x: words.width / 2
                    origin.y: words.height / 2
                    axis { x: 1; y: 0; z: 0 }
                    angle: words.lean
                }
                NumberAnimation {
                    id: turn
                    target: words
                    property: "lean"
                    from: -90
                    to: 0
                    duration: 320 * Theme.pace
                    easing.type: Easing.OutBack
                }
            }
        }
    }

    // The processor
    Block {
        id: hero
        section: root
        y: 48
        width: 328
        height: 184

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Graph {
            width: parent.width
            height: 150
            anchors.bottom: parent.bottom
            count: Vitals.memory
            gap: 2
            landed: hero.landed
        }
        Label {
            x: 14
            y: 4
            text: `${Math.round(Vitals.load * 100)}%`
            font.pixelSize: 56
            weight: 700
        }
        Column {
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 14
            spacing: 3
            Label {
                anchors.right: parent.right
                text: Vitals.processor
                font.pixelSize: 15
            }
            Label {
                anchors.right: parent.right
                text: [Vitals.heat > 0 ? `${Math.round(Vitals.heat)}°` : "", Vitals.speed > 0 ? `${Vitals.speed.toFixed(1)} GHz` : ""].filter(t => t).join("   ")
                font.pixelSize: 15
                opacity: 0.75
            }
        }
    }

    Tank {
        section: root
        hinge: "left"
        step: 1
        x: 336
        y: 48
        width: 184
        height: 88
        icon: "gamepad"
        title: "Graphics"
        level: Vitals.graphics
        hue: Theme.pink
        big: Vitals.hasGraphics ? `${Math.round(Vitals.graphics * 100)}%` : "None"
        small: Vitals.graphicsHeat > 0 ? `${Math.round(Vitals.graphicsHeat)}°` : ""
    }
    Tank {
        section: root
        hinge: "left"
        step: 2
        x: 336
        y: 144
        width: 184
        height: 88
        icon: "layers"
        title: "Memory"
        level: Vitals.fullness
        hue: Vitals.fullness > 0.88 ? Theme.red : Theme.violet
        big: (Vitals.used / 1048576).toFixed(1)
        small: `of ${Math.round(Vitals.total / 1048576)} GB`
    }

    // Every thread, side by side
    Repeater {
        model: Math.min(32, Vitals.threads.length)
        Block {
            id: thread
            required property int index
            readonly property real level: Vitals.threads[index] ?? 0
            readonly property real pitch: (root.spanWidth + 4) / Math.min(32, Vitals.threads.length)
            section: root
            step: 2 + Math.floor(index * 6 / Vitals.threads.length)
            x: Math.round(index * pitch)
            y: 240
            width: Math.round((index + 1) * pitch) - x - 4
            height: 56
            Rectangle {
                anchors.fill: parent
                color: Theme.smoke
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: Math.max(3, parent.height * thread.level * thread.landed)
                color: Vitals.hue(thread.level)
                Behavior on height { NumberAnimation { duration: 400 * Theme.pace; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 300 * Theme.pace } }
            }
        }
    }

    // What the map is measured by
    component Choice: Block {
        id: choice
        property bool on: false
        property string text
        signal chosen
        section: root
        y: 304
        width: 124
        height: Theme.tile
        Rectangle {
            anchors.fill: parent
            color: choice.on ? Theme.paper : Theme.smoke
            Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
        }
        Label {
            anchors.centerIn: parent
            text: choice.text
            color: choice.on ? Theme.reverse : Theme.paper
            font.pixelSize: 16
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: choice.chosen()
        }
    }
    Choice {
        step: 5
        text: "Memory"
        on: !root.byLoad
        onChosen: root.byLoad = false
    }
    Choice {
        step: 6
        x: 132
        text: "Processor"
        on: root.byLoad
        onChosen: root.byLoad = true
    }
    component Flow: Block {
        id: flow
        property string icon
        property color hue
        property string text
        section: root
        y: 304
        width: 124
        height: Theme.tile
        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Rectangle {
            width: 32
            height: parent.height
            color: flow.hue
        }
        Icon {
            x: 8
            y: 12
            size: 16
            name: flow.icon
            color: Theme.ink
        }
        Label {
            x: 32
            width: parent.width - x
            height: parent.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: flow.text
            font.pixelSize: 14
        }
    }
    Flow {
        step: 7
        x: 264
        icon: "down"
        hue: Theme.green
        text: Vitals.rate(Vitals.down)
    }
    Flow {
        step: 8
        x: 396
        icon: "up"
        hue: Theme.orange
        text: Vitals.rate(Vitals.up)
    }

    Block {
        id: ground
        section: root
        step: 6
        y: 352
        width: 520
        height: 232
        AppMap {
            id: map
            anchors.fill: parent
            byLoad: root.byLoad
            landed: ground.landed
        }
        Rectangle {
            anchors.fill: parent
            visible: map.empty
            color: Theme.smoke
            Label {
                anchors.centerIn: parent
                text: Vitals.apps.length === 0 ? "Counting" : "Nothing's busy"
                font.pixelSize: 16
            }
        }
    }
}
