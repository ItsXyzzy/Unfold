import QtQuick
import qs.core
import qs.parts
import qs.services

// Ten blocks up the side of the screen for volume and brightness.
// They fold out from the edge, and flip over as the level passes them.
Item {
    id: root

    property bool open: false
    // Still true while the last blocks fold away
    readonly property bool busy: open || folding.running
    onOpenChanged: if (!open) folding.restart()
    Timer {
        id: folding
        interval: 420 * Theme.pace
    }

    readonly property int pitch: Theme.tile + Theme.gap
    readonly property int count: 10
    readonly property real tiles: Levels.lit * count

    // Room for the number, a gap, and the blocks
    implicitWidth: 56 + Theme.gap + Theme.tile
    implicitHeight: (count + 1) * pitch - Theme.gap

    // Swings out from the right hand edge
    component Leaf: Item {
        id: leaf
        property int openWait: 0
        property int closeWait: 0
        property real fold: 0

        visible: fold > 0
        antialiasing: true
        layer.enabled: fold > 0 && fold !== 1
        layer.smooth: true
        layer.samples: 4
        transform: Rotation {
            origin.x: leaf.width
            axis { x: 0; y: 1; z: 0 }
            angle: (1 - leaf.fold) * -90
        }

        Connections {
            target: root
            function onOpenChanged(): void { swinging.restart(); }
        }
        SequentialAnimation {
            id: swinging
            PauseAnimation { duration: (root.open ? leaf.openWait : leaf.closeWait) * Theme.pace }
            NumberAnimation {
                target: leaf
                property: "fold"
                to: root.open ? 1 : 0
                duration: root.open ? Theme.swingTime : 160 * Theme.pace
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.open ? Theme.swingCurve : Theme.inCurve
            }
        }
    }

    Repeater {
        model: root.count

        Leaf {
            id: block
            // Counted from the bottom
            required property int index
            readonly property real part: Math.max(0, Math.min(1, root.tiles - index))
            readonly property color color: Levels.color

            // What's on it now, which only changes while it's edge on
            property real shownPart: 0
            property color shownColor: Theme.blue
            property real lean: 0

            openWait: index * 34
            closeWait: (root.count - index) * 14
            x: root.width - width
            y: root.height - root.pitch - (index + 1) * root.pitch + Theme.gap
            width: Theme.tile
            height: Theme.tile

            function settle(): void {
                shownPart = part;
                shownColor = color;
            }
            function turn(): void {
                // Not worth a flip if you can't see the difference
                if (fold < 1 || Math.abs(part - shownPart) < 0.005 && (part === 0 || Qt.colorEqual(color, shownColor))) {
                    if (!flipping.running)
                        settle();
                    return;
                }
                flipping.restart();
            }
            onPartChanged: turn()
            onColorChanged: turn()
            Component.onCompleted: settle()

            SequentialAnimation {
                id: flipping
                PauseAnimation { duration: Math.abs(block.index + 0.5 - root.tiles) * 20 * Theme.pace }
                NumberAnimation { target: block; property: "lean"; to: 90; duration: 80 * Theme.pace; easing.type: Easing.InQuad }
                ScriptAction {
                    script: {
                        block.settle();
                        block.lean = -90;
                    }
                }
                NumberAnimation {
                    target: block
                    property: "lean"
                    to: 0
                    duration: 260 * Theme.pace
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.swingCurve
                }
            }

            Item {
                anchors.fill: parent
                transform: Rotation {
                    origin.y: block.height / 2
                    axis { x: 1; y: 0; z: 0 }
                    angle: block.lean
                }
                Rectangle {
                    anchors.fill: parent
                    color: Theme.smoke
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Math.round(parent.height * block.shownPart)
                    color: block.shownColor
                }
            }
        }
    }

    component Sign: Rectangle {
        anchors.fill: parent
        color: Levels.off ? Theme.smoke : Levels.color
        border.width: Levels.off ? Theme.stroke : 0
        border.color: Theme.idle
        Behavior on color { ColorAnimation { duration: 180 * Theme.pace } }
    }

    // Which one it is
    Leaf {
        closeWait: 160
        x: root.width - width
        y: root.height - height
        width: Theme.tile
        height: Theme.tile

        Sign {}
        Icon {
            anchors.centerIn: parent
            visible: !Levels.sound
            name: "sun"
            color: Theme.ink
        }
        LiveIcon {
            anchors.centerIn: parent
            visible: Levels.sound
            kind: "volume"
            level: Levels.lit
            muted: Levels.off
            color: Levels.off ? Theme.paper : Theme.ink
        }
    }

    // The number rides up and down beside the top lit block
    Leaf {
        id: flag
        openWait: 200
        width: 56
        height: Theme.tile
        y: root.height - root.pitch - Theme.tile - Math.max(0, Math.min(root.count, root.tiles) - 1) * root.pitch
        Behavior on y {
            enabled: flag.fold > 0
            NumberAnimation {
                duration: 280 * Theme.pace
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.swingCurve
            }
        }

        Sign {}
        Label {
            anchors.centerIn: parent
            text: Levels.text
            color: Levels.off ? Theme.paper : Theme.ink
            font.pixelSize: 22
            weight: 700
        }
    }

    MouseArea {
        x: root.width - width
        width: Theme.tile
        height: root.count * root.pitch - Theme.gap
        enabled: root.open
        cursorShape: Qt.SizeVerCursor
        preventStealing: true

        function set(y: real): void {
            Levels.set(Math.max(0, Math.min(1, 1 - y / height)));
        }
        onPressed: mouse => set(mouse.y)
        onPositionChanged: mouse => set(mouse.y)
        onPressedChanged: Levels.held = pressed
        onWheel: wheel => Levels.set(Math.max(0, Math.min(1, Levels.value + wheel.angleDelta.y / 120 * 0.05)))
    }
}
