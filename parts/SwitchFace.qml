import QtQuick
import qs.core

// The face of a tile that's simply on or off.
// Off stays grey even while hovered, so colour always means on.
Item {
    id: root

    required property Section section
    property string icon
    // Draws one of the icons that change with a level instead
    property string live: ""
    property real level: 1
    property color color: Theme.green
    property bool on: false
    property int pips: 0

    anchors.fill: parent

    Rectangle {
        anchors.fill: parent
        color: root.on ? root.color : Qt.alpha(root.color, 0)
        border.width: root.on ? 0 : Theme.stroke
        border.color: Theme.idle
        Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
    }
    Rectangle {
        width: parent.width
        height: root.section.open && !root.on ? parent.height : 0
        color: Theme.idle
        Behavior on height {
            NumberAnimation { duration: 120 * Theme.pace; easing.type: Easing.OutQuad }
        }
    }
    Icon {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.pips > 0 ? -4 : 0
        visible: root.live === ""
        name: root.icon
        color: root.on ? Theme.ink : Theme.paper
    }
    LiveIcon {
        anchors.centerIn: parent
        visible: root.live !== ""
        kind: root.live
        level: root.level
        color: root.on ? Theme.ink : Theme.paper
    }
    // One small square each, up to four
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        spacing: 3
        Repeater {
            model: Math.min(4, root.pips)
            Rectangle {
                width: 5
                height: 5
                color: root.on ? Theme.ink : Theme.paper
            }
        }
    }
}
