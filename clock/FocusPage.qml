import QtQuick
import qs.core
import qs.parts

// Four rounds with breaks between. The strip is the whole thing at a glance.
Item {
    id: root

    required property Section section
    property bool on: false
    // Read from the top, even when the bar's at the bottom
    readonly property bool upright: true
    // Your history instead
    property bool stats: false
    // Neither, while one folds away for the other
    property bool turning: false
    readonly property bool here: on && !stats && !turning
    readonly property int pitch: Theme.tile + Theme.gap
    readonly property var run: Chrono.session
    readonly property color color: Chrono.phase === "focus" ? Theme.violet : Theme.green
    readonly property string digits: Chrono.digits(run.left)

    function show(what: bool): void {
        turning = true;
        swap.wants = what;
        swap.restart();
    }
    function reset(): void {
        swap.stop();
        turning = false;
        stats = false;
    }
    Timer {
        id: swap
        property bool wants
        interval: Theme.closeTime + root.section.steps * Theme.closeStep + 20
        onTriggered: {
            root.stats = wants;
            root.turning = false;
        }
    }

    Repeater {
        model: 4

        Block {
            id: digit
            required property int index
            section: root.section
            held: !root.here
            step: index
            x: index * 84
            y: root.pitch
            width: 76
            height: 136

            Flap {
                width: parent.width
                height: parent.height
                text: root.digits[digit.index]
                color: digit.index < 2 ? root.color : Theme.smoke
                ink: digit.index < 2 ? Theme.ink : Theme.paper
            }
        }
    }

    readonly property int whole: Chrono.parts.reduce((sum, part) => sum + Chrono.minutes[part], 0)
    Repeater {
        model: Chrono.parts

        Block {
            id: part
            required property string modelData
            required property int index
            // 28 is the gaps
            readonly property real room: (328 - 28) / root.whole
            section: root.section
            held: !root.here
            hinge: "left"
            step: 3 + Math.floor(index / 2)
            x: Chrono.parts.slice(0, index).reduce((sum, one) => sum + Chrono.minutes[one] * room + 4, 0)
            y: 4 * root.pitch
            width: Chrono.minutes[modelData] * room
            height: Theme.tile

            Rectangle {
                anchors.fill: parent
                color: Theme.smoke
            }
            Rectangle {
                width: parent.width * (!Chrono.focusing || part.index > Chrono.part ? 0 : part.index < Chrono.part ? 1 : 1 - root.run.share)
                height: parent.height
                color: part.modelData === "focus" ? Theme.violet : Theme.green
            }
            // Which is which, before you start
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 4
                color: part.modelData === "focus" ? Theme.violet : Theme.green
            }
        }
    }

    // How long each part is, or a few words once it's going
    Repeater {
        model: [["focus", "Focus"], ["short", "Break"], ["long", "Long"]]

        Press {
            required property var modelData
            required property int index
            section: root.section
            held: !root.here || Chrono.focusing
            step: 5 + index
            x: index * 112
            y: 5 * root.pitch
            width: 104
            aligned: true
            size: 16
            label: modelData[1]
            note: Chrono.minutes[modelData[0]]
            noteColor: Theme.light ? Theme.paper : index === 0 ? Theme.violet : Theme.green
            onRolled: by => Chrono.setMinutes(modelData[0], Chrono.minutes[modelData[0]] + by)
            // For touchpads without the patience
            onPressed: Chrono.setMinutes(modelData[0], Chrono.minutes[modelData[0]] % 60 + 5)
        }
    }
    Block {
        section: root.section
        held: !root.here || !Chrono.focusing
        step: 5
        y: 5 * root.pitch
        width: 328
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Label {
            x: 12
            width: parent.width - 24
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: Chrono.line
            font.pixelSize: 16
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 12
        }
    }

    Repeater {
        model: [["hush", "bell", "Quiet"], ["flows", "skip", "Auto"], ["chimes", "volume", "Sound"]]

        Press {
            required property var modelData
            required property int index
            section: root.section
            held: !root.here
            step: 6 + index
            x: index * 112
            y: 6 * root.pitch
            width: 104
            aligned: true
            icon: modelData[1]
            label: modelData[2]
            size: 16
            on: Chrono[modelData[0]]
            onPressed: {
                Chrono[modelData[0]] = !Chrono[modelData[0]];
                Chrono.save();
            }
        }
    }

    // The last seven days. Press for the rest.
    Repeater {
        model: 7

        Press {
            id: day
            required property int index
            readonly property var was: History.week[index]
            readonly property real share: Math.min(1, was.minutes / 150)
            section: root.section
            held: !root.here
            step: 7 + Math.floor(index / 2)
            x: index * root.pitch
            y: 7 * root.pitch
            label: was.letter
            onPressed: root.show(true)

            // Its own dark letter, so it changes colour where the fill does
            Item {
                y: parent.height - height
                width: parent.width
                height: parent.height * day.share * day.landed
                clip: true
                Rectangle {
                    anchors.fill: parent
                    color: Theme.violet
                }
                Label {
                    y: parent.height - Theme.tile
                    width: Theme.tile
                    height: Theme.tile
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: day.was.letter
                    color: Theme.ink
                }
            }
        }
    }

    component Control: Press {
        section: root.section
        held: !root.here
        y: 8 * root.pitch
    }
    Control {
        step: 9
        edged: true
        icon: "square"
        onPressed: Chrono.stopFocus()
    }
    Control {
        step: 10
        x: root.pitch
        width: 232
        on: true
        color: root.color
        icon: root.run.running ? "pause" : "play"
        onPressed: Chrono.toggleFocus()
    }
    Control {
        step: 11
        x: 288
        edged: true
        icon: "skip"
        onPressed: if (Chrono.focusing) Chrono.nextPart(false)
    }

    // ---- History
    component Stat: Block {
        id: stat
        property string value
        property string words
        section: root.section
        held: !root.on || !root.stats || root.turning
        x: 168
        width: 160
        height: Theme.tile
        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Row {
            x: 12
            height: parent.height
            spacing: 8
            Label {
                anchors.baseline: words.baseline
                text: stat.value
                font.pixelSize: 22
                weight: 700
            }
            Label {
                id: words
                y: 12
                text: stat.words
                font.pixelSize: 14
            }
        }
    }
    Block {
        section: root.section
        held: !root.on || !root.stats || root.turning
        y: root.pitch
        width: 160
        height: 136
        Rectangle {
            anchors.fill: parent
            color: Theme.violet
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 2
            text: History.streak
            color: Theme.ink
            font.pixelSize: 84
            weight: 700
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            text: History.streak === 1 ? "day in a row" : "days in a row"
            color: Theme.ink
            font.pixelSize: 14
        }
    }
    Stat {
        step: 1
        y: root.pitch
        value: History.rounds
        words: History.rounds === 1 ? "round today" : "rounds today"
    }
    Stat {
        step: 2
        y: 2 * root.pitch
        value: History.best
        words: "best streak"
    }
    Stat {
        step: 3
        y: 3 * root.pitch
        value: History.total < 60 ? History.total + "m" : Math.floor(History.total / 60) + "h"
        words: "in total"
    }
    readonly property int busiest: Math.max(60, ...History.week.map(day => day.minutes))
    Repeater {
        model: 7

        Block {
            id: bar
            required property int index
            readonly property var was: History.week[index]
            section: root.section
            held: !root.on || !root.stats || root.turning
            step: 3 + Math.floor(index / 2)
            x: index * root.pitch
            y: 4 * root.pitch
            width: Theme.tile
            height: 184

            Rectangle {
                anchors.fill: parent
                color: Theme.smoke
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                visible: bar.was.minutes > 0
                text: bar.was.minutes
                font.pixelSize: 14
            }
            Rectangle {
                y: parent.height - height
                width: parent.width
                // Leaves room for the number, and always fits the letter
                height: bar.was.minutes === 0 ? 0 : (36 + 112 * bar.was.minutes / root.busiest) * bar.landed
                color: Theme.violet
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                text: bar.was.letter
                color: bar.was.minutes > 0 ? Theme.ink : Theme.paper
            }
        }
    }
    Press {
        section: root.section
        held: !root.on || !root.stats || root.turning
        step: 8
        y: 8 * root.pitch
        width: 328
        aligned: true
        icon: "previous"
        label: "Back"
        onPressed: root.show(false)
    }
}
