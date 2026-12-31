import QtQuick
import qs.core
import qs.parts

// One digit on a split board. The top half drops over the old one, and settles.
Item {
    id: root

    property string text
    property color color: Theme.paper
    property color ink: Theme.reverse
    property int size: 112
    // Changes too fast to be worth folding
    property bool still: false

    property string before: text
    // 0 to 1 is the top half falling, 1 to 2 the bottom half landing
    property real turn: 2
    property string shown: text

    onTextChanged: {
        if (still || !visible) {
            drop.stop();
            before = text;
            shown = text;
            turn = 2;
            return;
        }
        before = shown;
        shown = text;
        drop.restart();
    }

    component Half: Item {
        id: half
        property bool upper: true
        property string digit
        width: root.width
        height: root.height / 2
        y: upper ? 0 : height
        clip: true
        Rectangle {
            anchors.fill: parent
            color: root.color
        }
        Label {
            y: half.upper ? 0 : -half.height
            width: root.width
            height: root.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: half.digit
            color: root.ink
            font.pixelSize: root.size
            weight: 700
        }
    }

    Half { digit: root.shown }
    Half {
        upper: false
        digit: root.turn < 2 ? root.before : root.shown
    }
    Half {
        digit: root.before
        visible: root.turn < 1
        antialiasing: true
        transform: Rotation {
            origin.x: root.width / 2
            origin.y: root.height / 2
            axis { x: 1; y: 0; z: 0 }
            angle: -90 * root.turn
        }
    }
    Half {
        upper: false
        digit: root.shown
        visible: root.turn >= 1 && root.turn !== 2
        antialiasing: true
        transform: Rotation {
            origin.x: root.width / 2
            origin.y: 0
            axis { x: 1; y: 0; z: 0 }
            angle: 90 * (2 - root.turn)
        }
    }
    // The crease
    Rectangle {
        y: root.height / 2 - 1
        width: root.width
        height: 2
        color: Qt.alpha(Theme.light ? Theme.white : Theme.ink, 0.5)
    }

    SequentialAnimation {
        id: drop
        NumberAnimation { target: root; property: "turn"; from: 0; to: 1; duration: 150 * Theme.pace; easing.type: Easing.InQuad }
        NumberAnimation { target: root; property: "turn"; from: 1; to: 2; duration: 280 * Theme.pace; easing.type: Easing.OutBack }
    }
}
