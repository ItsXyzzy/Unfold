import Quickshell
import QtQuick
import qs.core
import qs.parts
import qs.services

// A map of what's running. The more an app uses, the more room it gets.
Item {
    id: root

    property bool byLoad: false
    property real landed: 1

    function weight(app: var): real {
        return byLoad ? app.load : app.memory;
    }

    // The biggest few, and one block for all the rest
    readonly property var shown: {
        const sorted = [...Vitals.apps].filter(app => weight(app) > 0).sort((a, b) => weight(b) - weight(a));
        const sum = sorted.reduce((all, app) => all + weight(app), 0);
        const big = sorted.filter((app, i) => i < 10 && weight(app) > sum * 0.018);
        const rest = sorted.slice(big.length);
        if (rest.length > 0)
            big.push({ raw: "", name: `${rest.length} others`, memory: rest.reduce((n, a) => n + a.memory, 0), load: rest.reduce((n, a) => n + a.load, 0), closable: false });
        return big;
    }
    readonly property var byName: {
        const all = {};
        for (const app of shown)
            all[app.raw] = app;
        return all;
    }
    readonly property var places: squarify(shown.map(app => ({ key: app.raw, size: weight(app) })), width + Theme.gap, height + Theme.gap)

    readonly property bool empty: shown.length === 0

    // Lays blocks out in rows, starting a new one whenever they'd get too thin
    function squarify(items: var, wide: real, tall: real): var {
        const total = items.reduce((sum, item) => sum + item.size, 0);
        const out = {};
        if (total <= 0)
            return out;
        // Even the smallest needs to be big enough to see
        const least = total * 0.028;
        const sizes = items.map(item => Math.max(least, item.size));
        const scale = wide * tall / sizes.reduce((a, b) => a + b, 0);
        let left = items.map((item, i) => ({ key: item.key, area: sizes[i] * scale }));
        let box = { x: 0, y: 0, w: wide, h: tall };
        const worst = (row, side) => {
            const sum = row.reduce((a, b) => a + b.area, 0);
            return Math.max(...row.map(item => Math.max(side * side * item.area / (sum * sum), sum * sum / (side * side * item.area))));
        };
        while (left.length > 0) {
            const side = Math.min(box.w, box.h);
            const row = [left[0]];
            left = left.slice(1);
            while (left.length > 0 && worst([...row, left[0]], side) <= worst(row, side)) {
                row.push(left[0]);
                left = left.slice(1);
            }
            const sum = row.reduce((a, b) => a + b.area, 0);
            const thick = left.length === 0 ? (box.w >= box.h ? box.w : box.h) : sum / side;
            let at = 0;
            for (const item of row) {
                const long = item.area / sum * side;
                out[item.key] = box.w >= box.h ? { x: box.x, y: box.y + at, w: thick, h: long } : { x: box.x + at, y: box.y, w: long, h: thick };
                at += long;
            }
            box = box.w >= box.h ? { x: box.x + thick, y: box.y, w: box.w - thick, h: box.h } : { x: box.x, y: box.y + thick, w: box.w, h: box.h - thick };
        }
        return out;
    }

    // An app keeps its colour for as long as it's running
    property var colors: ({})
    function colorOf(raw: string): color {
        // Kept by name, so they follow when the colours are changed
        if (!colors[raw]) {
            const all = ["violet", "orange", "blue", "pink", "green", "yellow"];
            const inUse = shown.map(app => colors[app.raw]).filter(c => c);
            colors[raw] = all.sort((a, b) => inUse.filter(c => c === a).length - inUse.filter(c => c === b).length)[0];
        }
        return Theme[colors[raw]];
    }

    // The app you've asked to close, waiting for a second click
    property string ending: ""
    Timer {
        id: calm
        interval: 4000
        onTriggered: root.ending = ""
    }

    Repeater {
        model: ScriptModel { values: root.shown.map(app => app.raw) }

        Item {
            id: block
            required property string modelData
            readonly property var app: root.byName[modelData] ?? held
            readonly property var place: root.places[modelData] ?? null
            property var held: ({ name: "", memory: 0, load: 0, closable: false })
            property var last: ({ x: 0, y: 0, w: 1, h: 1 })
            readonly property bool rest: modelData === ""
            readonly property bool narrow: last.w - Theme.gap < 64
            readonly property bool ending: root.ending === modelData && !rest
            property bool settled: false

            onPlaceChanged: if (place) last = place
            Component.onCompleted: {
                if (place)
                    last = place;
                held = app;
                Qt.callLater(() => settled = true);
            }

            component Glide: NumberAnimation {
                duration: 520 * Theme.pace
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.outCurve
            }

            // Whole pixels, so the gaps all match
            x: Math.round(last.x)
            y: Math.round(last.y)
            width: Math.round(last.x + last.w) - Math.round(last.x) - Theme.gap
            height: Math.round(last.y + last.h) - Math.round(last.y) - Theme.gap
            Behavior on x { enabled: block.settled; Glide {} }
            Behavior on y { enabled: block.settled; Glide {} }
            Behavior on width { enabled: block.settled; Glide {} }
            Behavior on height { enabled: block.settled; Glide {} }

            clip: true
            transform: Scale {
                origin.x: block.width / 2
                origin.y: block.height / 2
                xScale: root.landed
                yScale: root.landed
            }

            Rectangle {
                anchors.fill: parent
                color: block.ending ? Theme.red : block.rest ? Theme.smoke : root.colorOf(block.modelData)
                Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
            }
            // Too thin to read across, so it reads upwards
            Label {
                visible: block.narrow && parent.height > 50 && !block.ending
                x: (parent.width - height) / 2
                y: parent.height - 8
                width: parent.height - 16
                transformOrigin: Item.TopLeft
                rotation: -90
                text: block.app.name
                color: block.rest ? Theme.paper : Theme.ink
                font.pixelSize: 15
                weight: 700
                elide: Text.ElideRight
            }
            Label {
                x: 11
                y: 8
                width: parent.width - 16 - (cross.visible ? 26 : 0)
                visible: !block.narrow && parent.height > 28
                wrapMode: text.includes(" ") && parent.height > 90 ? Text.WordWrap : Text.NoWrap
                maximumLineCount: 2
                lineHeight: 0.95
                text: block.ending ? "Close it?" : block.app.name
                color: block.rest ? Theme.paper : Theme.ink
                font.pixelSize: parent.width > 150 && parent.height > 90 ? 22 : 15
                weight: 700
                elide: Text.ElideRight
            }
            Label {
                x: 11
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                width: parent.width - 16
                visible: !block.narrow && parent.height > 54
                text: root.byLoad ? `${(block.app.load * 100).toFixed(block.app.load < 0.1 ? 1 : 0)}%` : Vitals.size(block.app.memory)
                color: block.rest ? Theme.paper : Theme.ink
                font.pixelSize: 15
                elide: Text.ElideRight
            }

            HoverHandler { id: over }
            MouseArea {
                anchors.fill: parent
                enabled: block.ending
                onClicked: root.ending = ""
            }
            Rectangle {
                id: cross
                anchors.right: parent.right
                width: 32
                height: 32
                visible: block.app.closable && (over.hovered || block.ending) && parent.width > 40
                color: Theme.ink
                Icon {
                    anchors.centerIn: parent
                    size: 13
                    name: "clear"
                    color: Theme.paper
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (block.ending) {
                            root.ending = "";
                            Vitals.end(block.app);
                        } else {
                            root.ending = block.modelData;
                            calm.restart();
                        }
                    }
                }
            }
        }
    }
}
