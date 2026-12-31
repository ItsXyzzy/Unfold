import QtQuick
import qs.core

// A block you can press, with an icon, a few words or both.
Block {
    id: root

    property string icon
    property string label
    property string note
    property color color: Theme.paper
    // Filled in, rather than see-through
    property bool on: false
    property bool edged: false
    property bool pressable: true
    // Starts from the left instead of the middle
    property bool aligned: false
    property int size: 17
    property color noteColor: ink
    readonly property color ink: !on ? Theme.paper : Qt.colorEqual(color, Theme.paper) ? Theme.reverse : Theme.ink
    // Sits under the words
    property alias under: underSlot.data
    readonly property alias hovered: hover.hovered

    signal pressed
    signal rolled(by: int)

    width: Theme.tile
    height: Theme.tile

    Rectangle {
        anchors.fill: parent
        color: Theme.smoke
    }
    Rectangle {
        anchors.fill: parent
        color: root.on ? root.color : Qt.alpha(root.color, 0)
        Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
    }
    Item {
        id: underSlot
        anchors.fill: parent
    }
    Rectangle {
        anchors.fill: parent
        visible: root.edged && !root.on
        color: "transparent"
        border.width: Theme.stroke
        border.color: Theme.idle
    }
    Rectangle {
        anchors.fill: parent
        visible: hover.hovered && root.pressable
        color: Qt.alpha(root.ink, 0.12)
    }
    Row {
        x: root.aligned ? 12 : (parent.width - width) / 2
        height: parent.height
        spacing: 8
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            name: root.icon
            color: root.ink
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.label !== ""
            width: Math.min(implicitWidth, root.width - (root.aligned ? 24 : 4) - (root.icon === "" ? 0 : 28) - (root.note === "" ? 0 : noteLabel.width + 8))
            text: root.label
            color: root.ink
            font.pixelSize: root.size
            elide: Text.ElideRight
        }
    }
    Label {
        id: noteLabel
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: root.note
        color: root.noteColor
    }

    HoverHandler { id: hover }
    Roller {
        id: roller
        onStepped: by => root.rolled(by)
    }
    MouseArea {
        anchors.fill: parent
        enabled: root.pressable
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pressed()
        onWheel: event => roller.roll(event.angleDelta.y / 120)
    }
}
