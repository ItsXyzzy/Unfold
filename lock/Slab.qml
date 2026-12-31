import QtQuick
import qs.core

// One block on the lock screen, placed in 48px steps.
// They fold in as a wave from the top, and out again from the bottom.
Item {
    id: root

    required property bool open
    required property int column
    required property int row
    required property int across
    required property int down

    // 0 folded away, 1 flat
    property real fold: 0
    readonly property real middle: Math.abs(column + across / 2 - 11)
    readonly property real turn: row * 0.62 + middle * 0.12
    readonly property real distance: Math.max(0, middle * 0.32 + (11 - row - down / 2) * 0.8)

    default property alias content: body.data

    // Red spreads out from the password
    function flash(): void {
        ripple.restart();
    }

    x: column * 48
    y: row * 48
    width: across * 48 - Theme.gap
    height: down * 48 - Theme.gap
    visible: fold > 0
    enabled: open
    antialiasing: true
    layer.enabled: fold > 0 && fold !== 1
    layer.smooth: true
    layer.samples: 4

    onOpenChanged: swing()
    Component.onCompleted: if (open) swing()
    function swing(): void {
        folding.stop();
        folding.start();
    }

    SequentialAnimation {
        id: folding
        PauseAnimation {
            duration: (root.open ? 120 + root.turn * 58 : (9 - root.turn) * 42) * Theme.pace
        }
        NumberAnimation {
            target: root
            property: "fold"
            to: root.open ? 1 : 0
            duration: root.open ? 460 * Theme.pace : 240 * Theme.pace
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.open ? Theme.swingCurve : Theme.inCurve
        }
    }

    transform: Rotation {
        origin.x: root.width / 2
        axis { x: 1; y: 0; z: 0 }
        angle: (1 - root.fold) * -90
    }

    Item {
        id: body
        anchors.fill: parent
        clip: true
    }
    Rectangle {
        id: red
        anchors.fill: parent
        color: Theme.red
        opacity: 0

        SequentialAnimation {
            id: ripple
            PauseAnimation { duration: root.distance * 52 * Theme.pace }
            NumberAnimation { target: red; property: "opacity"; to: 0.9; duration: 140 * Theme.pace; easing.type: Easing.OutQuad }
            NumberAnimation { target: red; property: "opacity"; to: 0; duration: 420 * Theme.pace; easing.type: Easing.OutQuad }
        }
    }
}
