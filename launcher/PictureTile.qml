import QtQuick
import qs.core
import qs.parts

// One picture in the launcher's wallpaper switcher. The one that's up is wide,
// the rest are slivers of the same picture that widen when you get to them.
Block {
    id: root

    required property string path
    // Where it goes, in 48px steps: [across, wide]. Null folds it away.
    property var slot: null
    property bool selected: false
    // How wide the wide one is, so slivers show the middle of the full picture
    property int widest: width

    signal pressed

    // Stays put while it folds away
    property var last: [0, 1]
    onSlotChanged: if (slot) last = slot
    readonly property bool moving: fold > 0

    held: slot === null
    hinge: "left"
    x: last[0] * 48
    y: 96
    width: last[1] * 48 - 8
    height: 4 * 48 - 8

    component Glide: NumberAnimation {
        duration: 260 * Theme.pace
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.outCurve
    }
    Behavior on x { enabled: root.moving; Glide {} }
    Behavior on width { enabled: root.moving; Glide {} }

    // Only load the ones on show
    Loader {
        anchors.fill: parent
        active: root.fold > 0 || root.shown
        sourceComponent: Item {
            clip: true

            Rectangle {
                anchors.fill: parent
                color: Theme.smoke
            }
            Image {
                anchors.centerIn: parent
                width: Math.max(root.widest, Math.ceil(root.height * 16 / 9))
                height: root.height
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(width * 2, height * 2)
                source: Wallpapers.look(root.path)
                asynchronous: true
                mipmap: true
            }
            // It moves
            Rectangle {
                width: Theme.tile
                height: Theme.tile
                visible: Wallpapers.moves(root.path)
                color: Theme.violet
                Icon {
                    anchors.centerIn: parent
                    name: "play"
                    color: Theme.ink
                }
            }
            Rectangle {
                anchors.fill: parent
                visible: root.selected
                color: "transparent"
                border.width: Theme.stroke
                border.color: Theme.paper
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pressed()
            }
        }
    }
}
