import QtQuick
import qs.core
import qs.lock
import qs.parts

// Folds out in the bar while the screen's being recorded. Click it to stop.
Item {
    id: root

    readonly property bool shown: Capture.recording && !Locker.away
    property real fold: 0

    width: 104
    height: Theme.tile
    visible: fold > 0
    onShownChanged: swing()
    Component.onCompleted: if (shown) swing()
    function swing(): void {
        swinging.stop();
        swinging.to = shown ? 1 : 0;
        swinging.start();
    }
    NumberAnimation {
        id: swinging
        target: root
        property: "fold"
        duration: root.shown ? Theme.swingTime : Theme.closeTime
        easing.type: Easing.BezierSpline
        easing.bezierCurve: root.shown ? Theme.swingCurve : Theme.inCurve
    }
    transform: Rotation {
        origin.x: root.width
        axis { x: 0; y: 1; z: 0 }
        angle: (1 - root.fold) * -90
    }

    Rectangle {
        anchors.fill: parent
        color: press.containsMouse ? Qt.lighter(Theme.red, 1.15) : Theme.red
    }
    Icon {
        x: 10
        y: 10
        name: "square"
        color: Theme.ink
        SequentialAnimation on opacity {
            running: root.shown && !Capture.stopping
            loops: Animation.Infinite
            alwaysRunToEnd: true
            PauseAnimation { duration: 700 }
            NumberAnimation { to: 0.35; duration: 150 }
            NumberAnimation { to: 1; duration: 150 }
        }
    }
    Label {
        x: 38
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        text: Capture.stopping ? "Saving" : Capture.length(Capture.seconds)
        color: Theme.ink
        weight: 700
    }
    MouseArea {
        id: press
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Capture.stop()
    }
}
