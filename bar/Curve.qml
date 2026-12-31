import QtQuick
import qs.core
import qs.parts
import qs.services

// The equalizer. One bar per band, up from the middle for louder, down for quieter.
// Drag across it to draw a curve.
Block {
    id: root

    readonly property int count: Effects.bands.length
    readonly property int over: draw.pressed ? draw.at : draw.containsMouse && Effects.ready ? draw.bandAt(draw.mouseX) : -1

    // What the band under the mouse is, like "1.2 kHz" and "+3.5 dB"
    readonly property string bandName: {
        const hz = Effects.bands[over]?.hz;
        return hz === undefined ? "" : hz >= 1000 ? `${Number((hz / 1000).toFixed(1))} kHz` : `${Math.round(hz)} Hz`;
    }
    readonly property string bandGain: {
        const db = Effects.gains[over];
        return db === undefined ? "" : `${db > 0 ? "+" : ""}${Number(db.toFixed(1))} dB`;
    }

    width: 472
    height: 136

    Rectangle {
        anchors.fill: parent
        color: Theme.smoke
    }

    Item {
        id: field
        x: 12
        width: parent.width - 24
        height: parent.height
        visible: Effects.ready

        readonly property real pitch: width / Math.max(1, root.count)
        readonly property real reach: 56

        Repeater {
            model: root.count

            Rectangle {
                id: bar
                required property int index
                readonly property real level: (Effects.gains[index] ?? 0) / Effects.range * root.landed
                // Follows the mouse exactly while drawing, and glides the rest of the time
                property real shown: level
                Behavior on shown {
                    enabled: !draw.pressed && root.landed === 1
                    NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic }
                }

                x: Math.round(index * field.pitch)
                width: Math.max(2, Math.round(field.pitch) - 4)
                y: field.height / 2 - 2 - Math.max(0, shown) * field.reach
                height: 4 + Math.abs(shown) * field.reach
                color: Effects.on ? [Theme.pink, Theme.orange, Theme.yellow, Theme.green, Theme.blue, Theme.violet][Math.floor(index * 6 / root.count)] : Theme.idle
                opacity: root.over < 0 || root.over === index ? 1 : 0.65
            }
        }
    }

    MouseArea {
        id: draw
        property int at: -1
        property real db: 0

        function bandAt(x: real): int {
            return Math.max(0, Math.min(root.count - 1, Math.floor((x - field.x) / field.pitch)));
        }
        function paint(mouse: var, first: bool): void {
            const to = bandAt(mouse.x);
            const value = (field.height / 2 - mouse.y) / field.reach * Effects.range;
            // Fast drags skip bands, so fill in the ones between
            const from = first ? to : at;
            for (let i = from; ; i += Math.sign(to - from)) {
                const along = to === from ? 1 : (i - from) / (to - from);
                if (i !== from || to === from)
                    Effects.setGain(i, db * (1 - along) + value * along);
                if (i === to)
                    break;
            }
            at = to;
            db = value;
        }

        anchors.fill: parent
        enabled: Effects.ready
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.CrossCursor
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                at = bandAt(mouse.x);
                Effects.setGain(at, 0);
            } else {
                paint(mouse, true);
            }
        }
        onPositionChanged: mouse => {
            if (mouse.buttons & Qt.LeftButton)
                paint(mouse, false);
        }
    }

    Label {
        anchors.centerIn: parent
        visible: !Effects.ready && text !== ""
        text: ({
            away: "Easy Effects isn't running. Click to start it",
            missing: "No equalizer in this preset. Click to use a built-in one",
            old: "Needs Easy Effects 8.2.8 or newer"
        })[Effects.state] ?? ""
        font.pixelSize: 16
    }
    MouseArea {
        anchors.fill: parent
        enabled: Effects.state === "away" || Effects.state === "missing"
        cursorShape: Qt.PointingHandCursor
        onClicked: Effects.open()
    }
}
