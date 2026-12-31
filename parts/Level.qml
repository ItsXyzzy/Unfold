import QtQuick
import qs.core

// A vertical meter you can drag, scroll or middle click to mute.
Item {
    id: root

    property real value: 0
    property bool muted: false
    property real landed: 1
    property color color: Theme.blue
    property string name
    property bool big: false
    property bool interactive: true

    signal moved(value: real)
    signal muteToggled

    readonly property real shownValue: muted ? 0 : Math.min(1, value)
    readonly property int percent: Math.round(value * 100)

    Rectangle {
        anchors.fill: parent
        color: Theme.smoke
    }

    // The words are drawn twice, light on the empty part and dark on the fill,
    // so they stay readable wherever the level sits.
    Words { color: Theme.paper }

    Item {
        anchors.bottom: parent.bottom
        width: parent.width
        height: parent.height * root.shownValue * root.landed
        clip: true

        Rectangle {
            anchors.fill: parent
            color: root.value > 1.005 ? Theme.red : root.color
        }
        Words {
            anchors.bottom: parent.bottom
            color: Theme.ink
        }
    }

    component Words: Item {
        id: words
        property color color

        width: root.width
        height: root.height

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.big ? 8 : 10
            text: root.muted ? "off" : root.percent
            color: words.color
            font.pixelSize: root.big ? 46 : 16
            weight: 700
        }
        Label {
            visible: !root.big
            x: (parent.width - height) / 2
            y: parent.height - 44
            width: parent.height - 60
            transformOrigin: Item.TopLeft
            rotation: -90
            text: root.name
            color: words.color
            font.pixelSize: 15
            elide: Text.ElideRight
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.SizeVerCursor
        preventStealing: true

        function set(y: real): void {
            root.moved(Math.max(0, Math.min(1, 1 - y / height)));
        }

        onPressed: mouse => mouse.button === Qt.MiddleButton ? root.muteToggled() : set(mouse.y)
        onPositionChanged: mouse => {
            if (mouse.buttons & Qt.LeftButton)
                set(mouse.y);
        }
        onWheel: wheel => root.moved(root.value + wheel.angleDelta.y / 120 * 0.05)
    }
}
