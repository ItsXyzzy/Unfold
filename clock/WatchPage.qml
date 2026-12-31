import QtQuick
import qs.core
import qs.parts

// The stopwatch. A block for every second, and your laps underneath.
Item {
    id: root

    required property Section section
    property bool on: false
    // Read from the top, even when the bar's at the bottom
    readonly property bool upright: true
    readonly property int pitch: Theme.tile + Theme.gap

    property real elapsed: 0
    readonly property int hundredths: Math.floor(elapsed / 10)
    readonly property int seconds: Math.floor(elapsed / 1000)
    // Hours push the hundredths off the end
    readonly property string digits: {
        const two = n => String(n).padStart(2, "0");
        const minutes = Math.floor(seconds / 60);
        return minutes < 100 ? two(minutes) + two(seconds % 60) + two(hundredths % 100) : two(Math.floor(minutes / 60) % 100) + two(minutes % 60) + two(seconds % 60);
    }
    function update(): void {
        elapsed = Chrono.elapsed();
    }
    // Only as fast as the screen while you're looking at it
    FrameAnimation {
        running: root.on && root.section.open && Chrono.watching
        onTriggered: root.update()
    }
    onOnChanged: update()
    Connections {
        target: Chrono
        function onWatchingChanged(): void { root.update(); }
        function onBankedChanged(): void { root.update(); }
    }
    Connections {
        target: root.section
        function onOpenChanged(): void { root.update(); }
    }

    Repeater {
        model: 6

        Block {
            id: digit
            required property int index
            section: root.section
            held: !root.on
            step: index
            x: index * 56
            y: root.pitch
            width: 48
            height: 136

            Flap {
                width: parent.width
                height: parent.height
                size: 72
                still: digit.index > 3
                text: root.digits[digit.index]
                color: digit.index < 2 ? Theme.blue : digit.index < 4 ? Theme.paper : Theme.smoke
                ink: digit.index < 2 ? Theme.ink : digit.index < 4 ? Theme.reverse : Theme.paper
            }
        }
    }

    Block {
        section: root.section
        held: !root.on
        step: 4
        y: 4 * root.pitch
        width: 328
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Grid {
            anchors.centerIn: parent
            columns: 30
            spacing: 2
            Repeater {
                model: 60
                Rectangle {
                    required property int index
                    width: 8.5
                    height: 12
                    color: index < root.seconds % 60 ? Theme.blue : Qt.alpha(Theme.paper, 0.16)
                    Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
                }
            }
        }
    }

    // ---- Laps, newest first. Scroll for older ones.
    readonly property var laps: Chrono.laps.map((at, i) => ({ number: i + 1, time: at - (Chrono.laps[i - 1] ?? 0) }))
    readonly property real fastest: Math.min(...laps.map(lap => lap.time))
    readonly property real slowest: Math.max(...laps.map(lap => lap.time))
    property int from: 0
    onLapsChanged: from = 0
    readonly property var showing: [...laps].reverse().slice(from, from + 3)
    function say(ms: real): string {
        const two = n => String(n).padStart(2, "0");
        return `${two(Math.floor(ms / 60000))}:${two(Math.floor(ms / 1000) % 60)}.${two(Math.floor(ms / 10) % 100)}`;
    }

    Repeater {
        model: 3

        Press {
            id: row
            required property int index
            readonly property var lap: root.showing[index] ?? null
            readonly property bool several: root.laps.length > 1
            readonly property bool quick: several && lap?.time === root.fastest
            readonly property bool slow: several && lap?.time === root.slowest
            readonly property color hue: quick ? Theme.green : slow ? Theme.orange : Theme.paper
            section: root.section
            held: !root.on || (!lap && !(index === 0 && root.laps.length === 0))
            step: 5 + index
            y: (5 + index) * root.pitch
            width: 328
            pressable: false
            onRolled: by => root.from = Math.max(0, Math.min(root.laps.length - 3, root.from - by))

            Rectangle {
                x: Theme.tile
                width: row.lap ? (parent.width - x) * row.lap.time / root.slowest * row.landed : 0
                height: parent.height
                color: Qt.alpha(row.hue, 0.28)
            }
            Rectangle {
                width: Theme.tile
                height: Theme.tile
                visible: row.lap !== null
                color: row.hue
                Label {
                    anchors.centerIn: parent
                    text: row.lap?.number ?? ""
                    color: row.quick || row.slow ? Theme.ink : Theme.reverse
                }
            }
            Label {
                x: row.lap ? 52 : 12
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: !row.lap ? "Laps land here" : row.quick ? "Fastest" : row.slow ? "Slowest" : ""
                font.pixelSize: 15
            }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: 12
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: row.lap ? root.say(row.lap.time) : ""
            }
        }
    }

    Press {
        section: root.section
        held: !root.on
        step: 8
        y: 8 * root.pitch
        width: 88
        edged: true
        icon: Chrono.watching ? "flag" : "restart"
        label: Chrono.watching ? "Lap" : ""
        onPressed: Chrono.watching ? Chrono.lap() : Chrono.clearWatch()
    }
    Press {
        section: root.section
        held: !root.on
        step: 9
        x: 96
        y: 8 * root.pitch
        width: 232
        on: true
        color: Theme.blue
        icon: Chrono.watching ? "pause" : "play"
        onPressed: Chrono.toggleWatch()
    }
}
