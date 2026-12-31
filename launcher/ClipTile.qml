import Quickshell.Io
import QtQuick
import qs.core
import qs.parts

// One thing you've copied, in the launcher. Pictures get two rows, the rest get one.
Block {
    id: root

    required property var item
    // Where it goes, in 48px steps: [down, tall]. Null folds it away.
    property var slot: null
    property bool selected: false

    signal pressed
    signal pointed

    // Stays put while it folds away
    property var last: [0, 1]
    onSlotChanged: if (slot) last = slot
    readonly property bool moving: fold > 0
    readonly property bool picture: item?.kind === "picture"

    held: slot === null
    hinge: "left"
    y: 96 + last[0] * 48
    width: 472
    height: last[1] * 48 - 8

    Behavior on y {
        enabled: root.moving
        NumberAnimation {
            duration: 260 * Theme.pace
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.outCurve
        }
    }

    // Only the ones on show
    Loader {
        anchors.fill: parent
        active: (root.fold > 0 || root.shown) && root.item !== null
        sourceComponent: Item {
            id: face
            readonly property var item: root.item
            property string ready: ""

            clip: true

            // Written out first, because it's only in the clipboard history until then
            Process {
                running: root.picture
                command: ["sh", "-c", 'umask 077; mkdir -p "$1"; [ -s "$2" ] || { cliphist decode "$3" > "$2.part" && mv "$2.part" "$2"; }', "sh", Clips.folder, Clips.file(face.item), face.item.id]
                onExited: code => {
                    if (code === 0)
                        face.ready = "file://" + Clips.file(face.item);
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.smoke
            }
            Rectangle {
                id: badge
                width: root.picture ? 136 : Theme.tile
                height: parent.height
                color: face.item.kind === "color" ? face.item.words : ({ picture: Theme.violet, link: Theme.blue })[face.item.kind] ?? Theme.yellow

                Icon {
                    anchors.centerIn: parent
                    visible: face.item.kind !== "color" && shot.status !== Image.Ready
                    color: Theme.ink
                    glyph: ({
                            picture: { fill: "M12 6h3v3h-3z", line: "M2 3h16v14H2zM2 15l5-5 4 4 2-2 5 4" },
                            link: { fill: "", line: "M4 16L15 5M6 4h10v10" }
                        })[face.item.kind] ?? { fill: "M3 4h14v3H3zM3 9h10v3H3zM3 14h12v3H3z", line: "" }
                }
                Image {
                    id: shot
                    anchors.fill: parent
                    source: face.ready
                    sourceSize: Qt.size(272, 0)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    mipmap: true
                }
            }
            Label {
                x: badge.width + 12
                y: root.picture ? 18 : 0
                width: parent.width - x - 12
                height: root.picture ? implicitHeight : parent.height
                verticalAlignment: Text.AlignVCenter
                text: face.item.words
                font.pixelSize: 16
                elide: Text.ElideRight
            }
            Label {
                x: badge.width + 12
                y: 44
                visible: root.picture
                text: `${face.item.format.toUpperCase()}, ${face.item.size}`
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
                // Only a real move counts, not a row sliding under a still mouse
                onEntered: seen = mapToItem(null, mouseX, mouseY)
                onPositionChanged: mouse => {
                    const now = mapToItem(null, mouse.x, mouse.y);
                    if (Math.abs(now.x - seen.x) + Math.abs(now.y - seen.y) > 1 && !root.selected && !settling.running)
                        root.pointed();
                    seen = now;
                }
                Timer {
                    id: settling
                    interval: 280 * Theme.pace
                }
                Connections {
                    target: root
                    function onLastChanged(): void { settling.restart(); }
                }
            }
        }
    }
}
