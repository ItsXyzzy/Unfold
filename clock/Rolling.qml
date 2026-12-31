import QtQuick
import qs.core
import qs.parts

// Text where only the characters that change roll over, like a mileage counter.
Row {
    id: root

    property string text
    property color color: Theme.paper
    property int size: 19

    Repeater {
        model: root.text.length

        Item {
            id: slot
            required property int index
            readonly property string now: root.text[index] ?? ""
            property string shown: now
            property string before: ""
            property real at: 1

            width: ruler.width
            height: root.size * 1.25
            clip: at < 1
            onNowChanged: {
                if (now === shown)
                    return;
                before = shown;
                shown = now;
                roll.restart();
            }
            NumberAnimation {
                id: roll
                target: slot
                property: "at"
                from: 0
                to: 1
                duration: 260 * Theme.pace
                easing.type: Easing.OutCubic
            }

            Label {
                id: ruler
                y: (1 - slot.at) * parent.height
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: slot.shown
                color: root.color
                font.pixelSize: root.size
            }
            Label {
                y: -slot.at * parent.height
                height: parent.height
                visible: slot.at < 1
                verticalAlignment: Text.AlignVCenter
                text: slot.before
                color: root.color
                font.pixelSize: root.size
            }
        }
    }
}
