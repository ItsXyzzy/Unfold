import QtQuick
import qs.core
import qs.parts

// Fills from the left, with its words drawn twice so they read on both halves.
Block {
    id: tank
    property real level: 0
    property color hue: Theme.blue
    property string icon
    property string title
    property string big
    property string small

    Rectangle {
        anchors.fill: parent
        color: Theme.smoke
    }
    Words { ink: Theme.paper }
    Item {
        width: parent.width * Math.min(1, tank.level) * tank.landed
        height: parent.height
        clip: true
        Behavior on width { NumberAnimation { duration: 500 * Theme.pace; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.fill: parent
            color: tank.hue
            Behavior on color { ColorAnimation { duration: 300 * Theme.pace } }
        }
        Words { ink: Theme.ink }
    }
    component Words: Item {
        id: said
        property color ink
        width: tank.width
        height: tank.height
        Icon {
            x: 12
            y: 12
            name: tank.icon
            color: said.ink
        }
        Label {
            x: 40
            y: 11
            text: tank.title
            color: said.ink
            font.pixelSize: 16
        }
        Label {
            x: 12
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            text: tank.big
            color: said.ink
            font.pixelSize: 34
            weight: 700
        }
        Label {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 11
            text: tank.small
            color: said.ink
            font.pixelSize: 15
        }
    }
}
