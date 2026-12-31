import QtQuick
import qs.core
import qs.lock

// A bar tile plus everything that unfolds from it.
//
// Put the tile's face in `face`, and Blocks inside the section.
// Blocks are positioned from the tile's top left corner.
Item {
    id: root

    required property HoverGate gate
    required property string key

    property color color: Theme.blue
    property bool lit: true
    property int steps: 4

    // How far the open blocks reach, from the tile's top left corner
    property int spanLeft: 0
    property int spanWidth: width
    property int spanHeight: height
    // With the bar at the bottom, keeps the blocks in the same order instead of flipping them.
    // Leaves a gap above the tile, so it reaches that much further.
    property bool upright: false
    readonly property int extra: Prefs.low && upright ? Theme.gap : 0

    // Where the screen ends, and what the blocks do if they'd go past it: "mirror" opens the other
    // way, "shift" budges over. Only happens when tiles to the right have been hidden.
    property int limit: 0
    property string spill: "none"
    readonly property int excess: limit > 0 ? Math.max(0, x + spanLeft + spanWidth - limit) : 0
    readonly property bool mirrored: spill === "mirror" && excess > 0
    readonly property int slide: spill === "shift" ? -excess : 0
    readonly property int reachLeft: mirrored ? width - spanLeft - spanWidth : spanLeft + slide

    // Whether you want this tile at all
    property bool wanted: true
    readonly property bool there: wanted || folded < 1
    visible: there
    Behavior on x {
        enabled: Prefs.moving
        NumberAnimation { duration: 320 * Theme.pace; easing.type: Easing.OutCubic }
    }
    // Leaves out its own background
    property bool bare: false

    // The space blocks take up when they've popped out on their own
    property int popWidth: 0
    property int popHeight: 0

    readonly property bool open: gate.open === key
    default property alias blocks: area.data
    property alias face: faceSlot.data

    signal clicked
    signal middleClicked
    signal scrolled(steps: real)

    height: Theme.tile
    z: open ? 2 : 1

    // Folds up while the screen's locked, the bar's tucked away, or you've hidden it,
    // and back down in a wave from the left
    property real folded: 0
    readonly property bool away: Locker.away || gate.tucked || !wanted
    onAwayChanged: {
        returning.stop();
        leaving.stop();
        if (!away)
            returning.start();
        else if (Locker.away)
            folded = 1;
        else
            leaving.start();
    }
    Component.onCompleted: if (away) folded = 1
    NumberAnimation {
        id: leaving
        target: root
        property: "folded"
        to: 1
        duration: 150 * Theme.pace
        easing.type: Easing.InQuad
    }
    SequentialAnimation {
        id: returning
        PauseAnimation { duration: 60 * Theme.pace + root.mapToItem(null, 0, 0).x / (root.gate.tucks ? 14 : 5) * Theme.pace }
        NumberAnimation {
            target: root
            property: "folded"
            to: 0
            duration: Theme.swingTime
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.swingCurve
        }
    }
    transform: Rotation {
        origin.x: root.width / 2
        origin.y: Prefs.low ? root.height : 0
        axis { x: 1; y: 0; z: 0 }
        angle: root.folded * (Prefs.low ? 90 : -90)
    }

    readonly property bool hovered: tileHover.hovered || dropHover.hovered
    onHoveredChanged: hovered ? gate.enter(key) : gate.leave(key)

    // Everything below the tile, or above it. Its gaps count as hovered too, so crossing one
    // doesn't close anything. It starts under the bar, so it never covers other tiles.
    Item {
        id: drop

        x: root.reachLeft
        y: Prefs.low ? root.height - root.spanHeight - root.extra : root.height
        width: root.open ? root.spanWidth : 0
        height: root.open ? root.spanHeight + root.extra - root.height : 0

        HoverHandler { id: dropHover }

        Item {
            id: area
            readonly property bool upright: root.upright
            x: -drop.x
            y: -drop.y
            width: root.width
            height: root.height
        }
    }

    Item {
        anchors.fill: parent

        HoverHandler { id: tileHover }

        Rectangle {
            anchors.fill: parent
            // The strip behind does the same job
            color: root.bare || Prefs.strip ? "transparent" : Theme.smoke
        }

        Item {
            id: faceSlot
            anchors.fill: parent
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: mouse => mouse.button === Qt.MiddleButton ? root.middleClicked() : root.clicked()
            onWheel: wheel => root.scrolled(wheel.angleDelta.y / 120)
        }
    }
}
