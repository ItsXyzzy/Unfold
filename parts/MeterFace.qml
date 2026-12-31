import QtQuick
import qs.core

// The face of a tile that shows a level: icon, number, and a tint behind it.
Item {
    id: root

    required property Section section
    property string icon
    // Draws one of the icons that change with the value instead
    property string live: ""
    property bool charging: false
    property string text
    property real value: 0
    property color color: Theme.blue
    // Off drops back to a frame. Alert lights the whole tile.
    property bool off: false
    property bool alert: false

    readonly property bool lit: section.open || alert

    anchors.fill: parent

    Rectangle {
        x: Theme.tile
        width: (parent.width - Theme.tile) * (root.off ? 0 : Math.max(0, Math.min(1, root.value)))
        height: parent.height
        color: root.color
        opacity: Theme.tint
    }
    Rectangle {
        anchors.fill: parent
        visible: root.off
        color: "transparent"
        border.width: Theme.stroke
        border.color: Theme.idle
    }
    Rectangle {
        width: Theme.tile
        height: Theme.tile
        visible: !root.off
        color: root.color
    }
    // Colour floods down the tile, then carries on into whatever unfolds
    Rectangle {
        width: parent.width
        height: root.lit ? parent.height : 0
        color: root.color
        Behavior on height {
            NumberAnimation { duration: 120 * Theme.pace; easing.type: Easing.OutQuad }
        }
    }
    Icon {
        x: 10
        y: 10
        visible: root.live === ""
        name: root.icon
        color: root.lit || !root.off ? Theme.ink : Theme.paper
    }
    LiveIcon {
        x: 10
        y: 10
        visible: root.live !== ""
        kind: root.live
        level: root.value
        charging: root.charging
        color: root.lit || !root.off ? Theme.ink : Theme.paper
    }
    Label {
        x: Theme.tile + 6
        width: parent.width - Theme.tile - 12
        height: parent.height
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: root.text
        color: root.lit ? Theme.ink : Theme.paper
    }
}
