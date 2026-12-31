import QtQuick
import qs.core
import qs.parts

// Scroll the digits or pick a length, then watch it run out.
Item {
    id: root

    required property Section section
    property bool on: false
    // Read from the top, even when the bar's at the bottom
    readonly property bool upright: true
    readonly property int pitch: Theme.tile + Theme.gap
    readonly property var run: Chrono.timer
    readonly property bool busy: run.started || Chrono.done
    readonly property string digits: Chrono.digits(Chrono.done ? 0 : run.left)

    Repeater {
        model: 4

        Block {
            id: digit
            required property int index
            section: root.section
            held: !root.on
            step: index
            x: index * 84
            y: root.pitch
            width: 76
            height: 136

            Flap {
                width: parent.width
                height: parent.height
                text: root.digits[digit.index]
                color: digit.index < 2 ? Theme.paper : Theme.smoke
                ink: digit.index < 2 ? Theme.reverse : Theme.paper
            }
            Roller {
                id: roller
                onStepped: by => Chrono.setTimer(Math.min(99 * 60000, root.run.length + by * (digit.index < 2 ? 60000 : 5000)))
            }
            MouseArea {
                anchors.fill: parent
                onWheel: event => roller.roll(event.angleDelta.y / 120)
            }
        }
    }

    Block {
        section: root.section
        held: !root.on
        step: 3
        y: 4 * root.pitch
        width: 328
        height: 136

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Sand {
            anchors.fill: parent
            share: Chrono.done ? 0 : root.run.share
            label: Chrono.done ? "Time's up" : root.run.running ? "Ends " + Prefs.timeOf(new Date(root.run.ends), false) : root.run.started ? "Paused" : "Scroll to set"
            note: Chrono.clock(root.run.length)
        }
    }

    Repeater {
        model: [1, 3, 5, 10, 15, 30, 60]

        Press {
            required property int modelData
            required property int index
            section: root.section
            held: !root.on
            hinge: "left"
            step: 5 + Math.floor(index / 2)
            x: index * root.pitch
            y: 7 * root.pitch
            label: modelData
            color: Theme.pink
            on: root.run.length === modelData * 60000
            onPressed: {
                Chrono.clearTimer();
                Chrono.setTimer(modelData * 60000);
            }
        }
    }

    component Control: Press {
        section: root.section
        held: !root.on
        y: 8 * root.pitch
    }
    Control {
        step: 8
        edged: true
        icon: root.busy ? "restart" : ""
        label: root.busy ? "" : "-1"
        onPressed: root.busy ? Chrono.clearTimer() : Chrono.setTimer(root.run.length - 60000)
    }
    Control {
        step: 9
        x: root.pitch
        width: 232
        on: true
        color: Theme.pink
        icon: root.run.running ? "pause" : "play"
        onPressed: Chrono.toggleTimer()
    }
    Control {
        step: 10
        x: 288
        edged: true
        label: "+1"
        onPressed: Chrono.addMinute()
    }
}
