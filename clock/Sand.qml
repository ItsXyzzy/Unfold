import QtQuick
import qs.core
import qs.parts

// An hourglass made of blocks. Every grain that leaves the top goes through the hole
// and lands on the pile, so the two halves always add up.
Item {
    id: root

    // What's left, from 1 to 0
    property real share: 1
    property color color: Theme.pink
    property string label
    property string note

    readonly property int unit: 8
    readonly property int across: 41
    readonly property int rows: 7
    readonly property int hole: 20
    readonly property int most: across * rows
    readonly property int middle: rows * unit
    readonly property int floor: height - middle

    // The top sinks around the hole, and the pile grows up under it
    readonly property var going: order((c, r) => r - 6 * Math.exp(-Math.pow((c - hole) / 7, 2)) + (c * 7 + r * 13) % 5 * 0.2)
    readonly property var landing: order((c, r) => rows - 1 - r + Math.abs(c - hole) * 0.3 + (c * 5 + r * 11) % 5 * 0.12)
    function order(weigh: var): var {
        const all = [];
        for (let r = 0; r < rows; r++)
            for (let c = 0; c < across; c++)
                all.push([weigh(c, r), c, r]);
        return all.sort((a, b) => a[0] - b[0]);
    }

    readonly property int wanted: Math.floor((1 - share) * most)
    // How many have left the top, and how many have landed
    property int gone: 0
    property int landed: 0
    property int falling: 0

    onWantedChanged: {
        if (!visible || wanted < gone || wanted - gone > 12) {
            gone = wanted;
            landed = wanted;
            falling = 0;
            batch++;
        } else {
            for (let i = 0; i < wanted - gone; i++) {
                falling++;
                grain.createObject(root, { wait: i * 60, batch });
            }
            gone = wanted;
        }
        canvas.requestPaint();
    }
    // Grains from before a jump don't count when they land
    property int batch: 0
    onVisibleChanged: {
        if (visible) {
            gone = wanted;
            landed = wanted;
            batch++;
            canvas.requestPaint();
        }
    }
    onColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            const pen = getContext("2d");
            pen.reset();
            pen.fillStyle = root.color;
            for (let i = root.gone; i < root.most; i++)
                pen.fillRect(root.going[i][1] * root.unit, root.going[i][2] * root.unit, root.unit - 1, root.unit - 1);
            for (let i = 0; i < root.landed; i++)
                pen.fillRect(root.landing[i][1] * root.unit, root.floor + root.landing[i][2] * root.unit, root.unit - 1, root.unit - 1);
        }
    }

    Component {
        id: grain
        Rectangle {
            id: one
            property int wait: 0
            property int batch: 0
            // The top of the pile, right under the hole
            readonly property real rest: {
                let top = root.rows;
                for (let i = 0; i < root.landed; i++)
                    if (root.landing[i][1] === root.hole)
                        top = Math.min(top, root.landing[i][2]);
                return root.floor + (top - 1) * root.unit;
            }
            x: root.hole * root.unit
            y: root.middle - root.unit
            z: -1
            width: root.unit - 1
            height: root.unit - 1
            color: root.color
            SequentialAnimation {
                running: true
                PauseAnimation { duration: one.wait }
                NumberAnimation { target: one; property: "y"; to: one.rest; duration: 180 + (one.rest - root.middle) * 2.4; easing.type: Easing.InQuad }
                ScriptAction {
                    script: {
                        if (one.batch === root.batch) {
                            root.landed = Math.min(root.gone, root.landed + 1);
                            canvas.requestPaint();
                        }
                        one.destroy();
                    }
                }
            }
        }
    }

    // The floor between the halves, with a hole in it
    component Shelf: Rectangle {
        y: root.middle
        height: root.floor - root.middle
        color: Theme.paper
    }
    Shelf { width: root.hole * root.unit - 2 }
    Shelf {
        x: (root.hole + 1) * root.unit + 1
        width: root.width - x
    }
    Label {
        x: 12
        y: root.middle
        height: root.floor - root.middle
        verticalAlignment: Text.AlignVCenter
        text: root.label
        color: Theme.reverse
        font.pixelSize: 15
    }
    Label {
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: root.middle
        height: root.floor - root.middle
        verticalAlignment: Text.AlignVCenter
        text: root.note
        color: Theme.reverse
        font.pixelSize: 15
    }
}
