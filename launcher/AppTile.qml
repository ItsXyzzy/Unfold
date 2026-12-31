import QtQuick
import qs.core
import qs.parts

// One tile in the launcher. It keeps its identity while you type,
// so it slides to its new place instead of being swapped out.
Block {
    id: root

    required property var item
    // Where it goes, in 48px steps. Null folds it away.
    property var slot: null
    property bool selected: false
    property bool armed: false
    property bool searching: false

    signal pressed
    signal pointed

    // Stays put while it folds away
    property var last: [0, 0, 1, 1]
    onSlotChanged: if (slot) last = slot

    readonly property bool big: last[2] === 4
    readonly property bool row: last[2] > 1 && last[3] === 1
    readonly property bool moving: fold > 0

    held: slot === null
    hinge: "left"
    x: last[0] * 48
    y: 96 + last[1] * 48
    width: last[2] * 48 - 8
    height: last[3] * 48 - 8

    component Glide: NumberAnimation {
        duration: 260 * Theme.pace
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.outCurve
    }
    Behavior on x { enabled: root.moving; Glide {} }
    Behavior on y { enabled: root.moving; Glide {} }
    Behavior on width { enabled: root.moving; Glide {} }
    Behavior on height { enabled: root.moving; Glide {} }

    // There can be hundreds of apps, so only draw the ones on show
    Loader {
        anchors.fill: parent
        active: root.fold > 0 || root.shown
        sourceComponent: Item {
            clip: true

            Rectangle {
                anchors.fill: parent
                color: root.big ? Theme[root.item.hue] : Theme.smoke
                Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
            }
            Rectangle {
                width: Theme.tile
                height: Theme.tile
                color: Theme[root.item.hue]
            }
            Item {
                id: badge
                x: root.big ? 16 : 0
                y: root.big ? 16 : 0
                width: root.big ? 72 : Theme.tile
                height: width
                Behavior on x { Glide {} }
                Behavior on y { Glide {} }
                Behavior on width { Glide {} }

                Image {
                    id: picture
                    anchors.centerIn: parent
                    // Black ones fill their space, so they're a bit smaller
                    width: root.big ? parent.width - (Marks.on ? 8 : 0) : Marks.on ? 22 : 26
                    height: width
                    sourceSize: Qt.size(144, 144)
                    source: root.item.icon
                    asynchronous: true
                    mipmap: true
                }
                Icon {
                    anchors.centerIn: parent
                    visible: root.item.glyph !== ""
                    size: root.big ? 56 : 20
                    name: root.item.glyph
                    color: Theme.ink
                }
                // For apps with no icon
                Label {
                    anchors.centerIn: parent
                    visible: root.item.glyph === "" && picture.status !== Image.Ready && picture.status !== Image.Loading
                    text: root.item.name.charAt(0).toUpperCase()
                    font.pixelSize: root.big ? 56 : 20
                    weight: 700
                    color: Theme.ink
                }
            }
            Label {
                visible: root.last[2] > 1
                x: root.row ? 52 : root.big ? 14 : 10
                y: root.row ? 9 : root.height - height - (root.big && root.searching ? 32 : 8)
                width: root.width - x - 8
                text: root.item.name
                color: root.big ? Theme.ink : Theme.paper
                font.pixelSize: root.big ? 26 : 16
                weight: root.big ? 700 : 600
                elide: Text.ElideRight
                wrapMode: root.item.name.includes(" ") ? Text.WordWrap : Text.NoWrap
                maximumLineCount: root.row ? 1 : 2
                lineHeight: 0.92
            }
            Label {
                visible: root.big && root.searching
                x: 14
                y: root.height - height - 10
                text: root.armed ? "Enter again to be sure" : root.item.verb
                color: Theme.ink
                font.pixelSize: 15
            }
            Rectangle {
                anchors.fill: parent
                visible: root.selected
                color: "transparent"
                border.width: Theme.stroke
                border.color: Theme.paper
            }
            MouseArea {
                property point seen

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pressed()
                // Only a real move counts, not a tile sliding under a still mouse
                onEntered: seen = mapToItem(null, mouseX, mouseY)
                onPositionChanged: mouse => {
                    const now = mapToItem(null, mouse.x, mouse.y);
                    if (Math.abs(now.x - seen.x) + Math.abs(now.y - seen.y) > 1 && !root.selected && !xMoving.running)
                        root.pointed();
                    seen = now;
                }
                Timer {
                    id: xMoving
                    interval: 280 * Theme.pace
                }
                Connections {
                    target: root
                    function onLastChanged(): void { xMoving.restart(); }
                }
            }
        }
    }
}
