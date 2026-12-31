import QtQuick
import qs.core
import qs.parts

// The clock while something's running: the time, and what's left as a wall of little blocks.
// The wall comes apart from its open end. In the last column the bottom block always goes first,
// so each one has nothing under it and falls straight down out of the gap it leaves.
// The stopwatch does the opposite: blocks drop in and stack up, then the floor gives way each minute.
Item {
    id: root

    // One of Chrono.live, or null
    property var item: null
    // Whatever else is running
    property var others: []
    property string time
    // The menu's open underneath, so nothing should fall over it
    property bool covered: false

    readonly property int unit: 8
    readonly property int rows: 5
    readonly property int across: 16
    readonly property int most: rows * across
    readonly property int wall: 56

    readonly property color color: Theme[item?.hue ?? "pink"]
    readonly property bool rises: item?.rises ?? false
    readonly property int wanted: !item ? 0 : rises ? Math.floor(item.share * most) : Math.ceil(item.share * most)
    // How many are up, and which run that's for
    property int lit: 0
    // How many are up or on their way
    property int sent: 0
    property string run: ""
    readonly property int full: Math.floor(lit / rows)
    readonly property int spare: lit % rows

    // Column from the left, and row from the top, of the nth block
    function columnOf(n: int): int {
        return Math.floor(n / rows);
    }
    function rowOf(n: int): int {
        return rises ? rows - 1 - n % rows : n % rows;
    }

    function sync(): void {
        const now = item ? item.key + item.hue : "";
        if (now !== run || !visible) {
            // Something else has taken over, so build its wall from scratch
            run = now;
            sent = wanted;
            building.stop();
            lit = 0;
            if (now !== "" && visible)
                building.restart();
            else
                lit = wanted;
            return;
        }
        if (building.running || wanted === lit)
            return;
        if (rises) {
            if (wanted < lit) {
                floor.restart();
                lit = 0;
                sent = 0;
            }
            if (wanted - lit > rows) {
                lit = wanted;
                sent = wanted;
            } else {
                for (let n = Math.max(lit, sent); n < wanted; n++)
                    brick.createObject(inside, { x: wall + columnOf(n) * unit, from: -unit, to: rowOf(n) * unit, lands: true, wait: (n - Math.max(lit, sent)) * 70, colour: color });
                sent = wanted;
            }
        } else if (wanted > lit) {
            // More time, or it's done
            building.restart();
        } else {
            // Skipping ahead takes the whole end off, but only so many need to fall
            for (let n = lit - 1; n >= Math.max(wanted, lit - 15); n--)
                brick.createObject(covered ? inside : outside, { x: wall + columnOf(n) * unit, from: rowOf(n) * unit, to: height + 44, wait: (lit - 1 - n) * 26, colour: color });
            lit = wanted;
        }
    }
    onWantedChanged: sync()
    onItemChanged: if ((item ? item.key + item.hue : "") !== run) sync()
    onVisibleChanged: sync()

    NumberAnimation {
        id: building
        target: root
        property: "lit"
        to: root.wanted
        duration: 520 * Theme.pace
        easing.type: Easing.OutCubic
        onFinished: {
            root.sent = root.lit;
            root.sync();
        }
    }

    Component {
        id: brick
        Rectangle {
            id: one
            property real from
            property real to
            property bool lands: false
            property int wait: 0
            property color colour
            width: root.unit
            height: root.unit
            y: from
            color: colour
            // Lets go slowly, then speeds up. Landing ones become part of the wall.
            SequentialAnimation {
                running: true
                PauseAnimation { duration: one.wait * Theme.pace }
                ParallelAnimation {
                    NumberAnimation { target: one; property: "y"; to: one.to; duration: (one.lands ? 240 : 620) * Theme.pace; easing.type: Easing.InQuad }
                    NumberAnimation { target: one; property: "rotation"; to: one.lands ? 0 : 35; duration: 620 * Theme.pace; easing.type: Easing.InQuad }
                    SequentialAnimation {
                        PauseAnimation { duration: (one.lands ? 240 : 380) * Theme.pace }
                        NumberAnimation { target: one; property: "opacity"; to: one.lands ? 1 : 0; duration: one.lands ? 0 : 240 * Theme.pace }
                    }
                }
                ScriptAction {
                    script: {
                        if (one.lands && root.lit < root.wanted && root.rises)
                            root.lit++;
                        one.destroy();
                    }
                }
            }
        }
    }

    Item {
        width: parent.width
        height: parent.height
        // Done hops until you've seen it
        SequentialAnimation on y {
            running: root.item?.done === true && root.visible
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { to: -6; duration: 130; easing.type: Easing.OutQuad }
            NumberAnimation { to: 0; duration: 130; easing.type: Easing.InQuad }
            NumberAnimation { to: -3; duration: 80; easing.type: Easing.OutQuad }
            NumberAnimation { to: 0; duration: 80; easing.type: Easing.InQuad }
            PauseAnimation { duration: 700 }
        }

        Rectangle {
            x: root.wall
            width: parent.width - root.wall
            height: parent.height
            color: Prefs.strip ? "transparent" : Theme.smoke
        }
        // Blocks on their way out. Under the words, so you can always read them.
        Item {
            id: outside
            width: parent.width
            height: parent.height
        }
        // Blocks on their way in, and the floor giving way
        Item {
            id: inside
            width: parent.width
            height: parent.height
            clip: true
            Repeater {
                model: root.across
                Rectangle {
                    required property int index
                    x: root.wall + index * root.unit
                    y: Math.max(0, floor.at * 1.6 - index / root.across * 0.6) * height
                    width: root.unit
                    height: root.height
                    visible: floor.running
                    color: root.color
                }
            }
        }
        Rolling {
            x: root.wall + (root.across * root.unit - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            text: root.item?.text ?? ""
        }

        // The wall: whole columns, then what's left of the last one.
        // Each has its own dark copy of the text, so it changes colour exactly at the edge.
        component Bit: Item {
            id: bit
            clip: true
            visible: width > 0 && height > 0
            opacity: root.item?.running ?? true ? 1 : 0.6
            Rectangle {
                anchors.fill: parent
                color: root.color
            }
            Rolling {
                x: root.wall + (root.across * root.unit - width) / 2 - bit.x
                y: (root.height - height) / 2 - bit.y
                text: root.item?.text ?? ""
                color: Theme.ink
            }
        }
        Bit {
            x: root.wall
            width: root.full * root.unit
            height: root.height
        }
        Bit {
            x: root.wall + root.full * root.unit
            y: root.rises ? root.height - height : 0
            width: root.unit
            height: root.spare * root.unit
        }

        NumberAnimation {
            id: floor
            property real at: 0
            target: floor
            property: "at"
            from: 0
            to: 1
            duration: 460 * Theme.pace
            easing.type: Easing.InQuad
        }

        Rectangle {
            width: root.wall
            height: parent.height
            color: Theme.paper
        }
        Label {
            width: root.wall
            y: root.item?.key === "focus" ? 5 : 0
            height: root.item?.key === "focus" ? 22 : parent.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.time
            color: Theme.reverse
            font.pixelSize: 16
        }
        // Rounds
        Row {
            x: 10
            y: 29
            spacing: 4
            visible: root.item?.key === "focus"
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    width: 6
                    height: 5
                    color: index < Chrono.round ? Theme.reverse : index === Chrono.round && Chrono.phase === "focus" ? root.color : Qt.alpha(Theme.reverse, 0.3)
                }
            }
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: -3
        y: -3
        spacing: 0
        Repeater {
            model: root.others.map(other => other.hue)
            Rectangle {
                required property string modelData
                width: 13
                height: 13
                color: Theme.ink
                Rectangle {
                    anchors.centerIn: parent
                    width: 9
                    height: 9
                    color: Theme[parent.modelData]
                }
            }
        }
    }
}
