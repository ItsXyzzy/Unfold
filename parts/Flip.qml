import QtQuick
import qs.core

// A line of text that folds over when it changes.
Item {
    id: root

    property string text
    property color color: Theme.paper
    property real size: 17
    property int weight: 600
    // Turns the first time too, rather than just appearing
    property bool eager: false

    Component.onCompleted: if (!eager) label.text = text
    onTextChanged: {
        if (label.text !== text)
            turn.restart();
    }

    Label {
        id: label
        property real lean: 0

        width: parent.width
        height: parent.height
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: root.color
        font.pixelSize: root.size
        weight: root.weight
        elide: Text.ElideRight
        opacity: 1 - Math.abs(lean) / 90
        transform: Rotation {
            origin.x: label.width / 2
            origin.y: label.height / 2
            axis { x: 1; y: 0; z: 0 }
            angle: label.lean
        }
    }
    SequentialAnimation {
        id: turn
        NumberAnimation { target: label; property: "lean"; to: 90; duration: 130 * Theme.pace; easing.type: Easing.InQuad }
        ScriptAction { script: { label.text = root.text; label.lean = -90; } }
        NumberAnimation { target: label; property: "lean"; to: 0; duration: 260 * Theme.pace; easing.type: Easing.OutBack }
    }
}
