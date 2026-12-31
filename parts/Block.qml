import QtQuick
import qs.core

// One square that unfolds from its neighbour.
//
// hinge: the edge it hangs from. "stretch" slides out of the tile instead.
// step:  its place in the queue. Lower opens first and closes last.
Item {
    id: root

    required property Section section
    property int step: 0
    property string hinge: "top"

    // 0 folded away, 1 flat. Goes slightly past 1 on the way in.
    property real fold: 0
    // 0 to 1 once the block has landed. Levels use this to fill up.
    property real landed: 0

    // Keeps a block folded while its section is open, so its contents can be swapped
    property bool held: false
    // With the bar at the bottom, everything opens upwards. Most blocks are flipped, so what was
    // nearest the bar still is. Upright ones just move above it, for things that are read from the
    // top down. Set it on a section, on a block, or on whatever it's in. `over` is how much is between it and the bar.
    property bool upright: parent?.upright ?? false
    property int over: 0
    // How far down whatever it's in is, when that's not at the top of the section
    readonly property real deep: parent?.deep ?? 0
    readonly property real wantedLift: !Prefs.low ? 0 : upright ? -section.spanHeight - Theme.gap - over : section.height - height - 2 * (y + deep)
    // Stays put while it folds away, even if the section's changing size
    property real lift: 0
    onWantedLiftChanged: if (shown || fold === 0 || !upright) lift = wantedLift
    // The section's got taller, so it all moves up together
    Behavior on lift {
        enabled: Prefs.low && root.section.upright && root.shown && root.landed > 0
        NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic }
    }

    // Unfolds a block on its own, while the rest of its section stays closed
    property bool pop: false

    default property alias content: body.data

    readonly property bool shown: (section.open || pop) && !held
    readonly property bool stretches: hinge === "stretch" && !(Prefs.low && upright)
    readonly property bool vertical: hinge === "top" || hinge === "bottom" || hinge === "stretch" && !stretches
    // From the bar outwards, whichever way up it is
    readonly property int turn: Prefs.low && upright && over === 0 ? Math.max(0, section.steps - step) : step
    readonly property int closeWait: Math.max(0, section.steps - turn) * Theme.closeStep

    visible: fold > 0
    enabled: shown

    // Smooth edges while it swings, sharp text once it's flat
    antialiasing: true
    layer.enabled: !stretches && fold > 0 && fold !== 1
    layer.smooth: true
    layer.samples: 4

    function sync(): void {
        if (shown) {
            closing.stop();
            opening.restart();
        } else {
            opening.stop();
            closing.restart();
        }
    }

    onShownChanged: {
        if (shown)
            lift = wantedLift;
        sync();
    }
    // Blocks can turn up while the section is already open, like a new app playing sound
    Component.onCompleted: {
        lift = wantedLift;
        if (shown)
            sync();
    }

    Item {
        id: clipper

        width: parent.width
        y: Prefs.low ? parent.height - height : 0
        height: root.stretches ? parent.height * Math.min(1, root.fold) : parent.height
        clip: root.stretches

        Item {
            id: body
            y: -clipper.y
            width: root.width
            height: root.height
        }
    }

    // Swaps sides when its section opens the other way
    readonly property string side: {
        if (vertical)
            return !Prefs.low ? hinge : hinge === "bottom" ? "top" : "bottom";
        return !section.mirrored ? hinge : ({ left: "right", right: "left" })[hinge] ?? hinge;
    }

    transform: [
        Rotation {
            origin.x: root.side === "right" ? root.width : root.side === "left" ? 0 : root.width / 2
            origin.y: root.side === "bottom" ? root.height : root.side === "top" ? 0 : root.height / 2
            axis {
                x: root.vertical ? 1 : 0
                y: root.vertical ? 0 : 1
                z: 0
            }
            angle: root.stretches ? 0 : (1 - root.fold) * (root.side === "top" || root.side === "right" ? -90 : 90)
        },
        Translate {
            x: root.section.mirrored ? root.section.width - root.width - 2 * root.x : root.section.slide
            y: root.lift
        }
    ]

    ParallelAnimation {
        id: opening

        SequentialAnimation {
            PauseAnimation { duration: root.stretches ? 0 : 60 * Theme.pace + root.turn * Theme.openStep }
            NumberAnimation {
                target: root
                property: "fold"
                to: 1
                duration: root.stretches ? Theme.stretchTime : Theme.swingTime
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.stretches ? Theme.outCurve : Theme.swingCurve
            }
        }
        SequentialAnimation {
            PauseAnimation { duration: 180 * Theme.pace + root.turn * Theme.openStep }
            NumberAnimation {
                target: root
                property: "landed"
                to: 1
                duration: Theme.fillTime
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.outCurve
            }
        }
    }

    SequentialAnimation {
        id: closing

        PauseAnimation { duration: root.closeWait }
        NumberAnimation {
            target: root
            property: "fold"
            to: 0
            duration: Theme.closeTime
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.inCurve
        }
        PropertyAction { target: root; property: "landed"; value: 0 }
    }
}
