import QtQuick
import qs.core
import qs.parts
import qs.services

// One day of the week: its sky, its name, and a square for every degree it covers.
Block {
    id: root

    required property var day
    property bool chosen: false
    property int coldest: 0
    property int hottest: 10

    signal picked

    readonly property real unit: Math.max(3, Math.min(12, Math.floor(92 / Math.max(1, hottest - coldest))))
    readonly property int rise: 104

    height: 208

    Behavior on x { enabled: root.fold > 0; Slide {} }
    Behavior on width { enabled: root.fold > 0; Slide {} }
    component Slide: NumberAnimation {
        duration: 260 * Theme.pace
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.outCurve
    }

    Item {
        anchors.fill: parent
        clip: true

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Sky {
            width: 184
            height: 64
            // The sun stays in view whether it's narrow or not
            middle: root.width / 2
            kind: root.day.kind
            playing: root.section.open
        }
        Rectangle {
            y: 64
            width: parent.width
            height: 28
            color: root.chosen ? Theme.blue : "transparent"
            Behavior on color { ColorAnimation { duration: 120 * Theme.pace } }
        }
        Label {
            y: 64
            width: 48
            height: 28
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.day.name
            color: root.chosen ? Theme.ink : Theme.paper
            font.pixelSize: 15
        }

        Repeater {
            model: Math.max(1, root.day.high - root.day.low)
            Rectangle {
                required property int index
                x: 7
                y: root.rise + (root.hottest - root.day.high + index) * root.unit
                width: 10
                height: Math.max(1, root.unit - 2)
                color: Weather.heat(root.day.high - index)
            }
        }
        Label {
            x: 22
            y: root.rise + (root.hottest - root.day.high) * root.unit - 6
            text: Weather.degrees(root.day.highest)
            font.pixelSize: 15
            weight: 700
        }
        Label {
            x: 22
            // Never on top of the high, on days that barely change
            y: Math.max(root.rise + (root.hottest - root.day.low) * root.unit - 14, root.rise + (root.hottest - root.day.high) * root.unit + 10)
            text: Weather.degrees(root.day.lowest)
            font.pixelSize: 14
            opacity: 0.75
        }

        Column {
            x: 64
            y: root.rise - 4
            spacing: 4
            opacity: root.chosen ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 * Theme.pace } }
            Label { text: Weather.words(root.day.kind); font.pixelSize: 16 }
            Label { text: Weather.rainfall(root.day.rain); font.pixelSize: 16 }
            Label { text: Weather.speed(root.day.wind); font.pixelSize: 16 }
        }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.picked()
        onClicked: root.picked()
    }
}
