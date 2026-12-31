import QtQuick
import qs.core

// The strip that runs down from a switch tile, tying its list to it.
Block {
    id: root

    property bool on: false
    property color color: Theme.green

    hinge: "stretch"
    y: Theme.tile
    width: Theme.tile

    Rectangle {
        anchors.fill: parent
        color: Theme.smoke
    }
    Rectangle {
        anchors.fill: parent
        color: root.on ? root.color : Theme.idle
        Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
    }
}
