import QtQuick
import qs.core

// A small pixel sky: sun, night, partly, cloud, fog, rain, snow or storm.
Item {
    id: root

    property string kind: "cloud"
    property bool playing: true
    readonly property int px: 8
    readonly property int across: Math.ceil(width / px)
    readonly property int down: Math.ceil(height / px)

    readonly property var shades: ({
            sun: ["#2F7FE0", "#58B4FF", "#8FD0FF", "#FFE79A"],
            partly: ["#2F7FE0", "#58B4FF", "#8FD0FF", "#D3ECFF"],
            cloud: ["#5B5A9E", "#7C7FBF", "#A3A9DA", "#C9CDEE"],
            fog: ["#7C7FA8", "#9A9EC2", "#B9BDD8", "#D9DCEC"],
            rain: ["#2A2560", "#3F3C8A", "#5557AA", "#7579C4"],
            snow: ["#6E78B8", "#939DD3", "#BCC5EA", "#E4E9FA"],
            storm: ["#1A1238", "#2C1F5C", "#46307F", "#6A4499"],
            night: ["#120C20", "#1D1440", "#2F1F66", "#4B2F8C"]
        })

    // The same sky every time, so it doesn't jump about
    function dice(seed: int): var {
        let n = seed;
        return below => {
            n = (n * 1103515245 + 12345) % 2147483648;
            return Math.floor(n / 65536) % below;
        };
    }
    function scatter(seed: int, count: int): var {
        const roll = dice(seed);
        return Array.from({ length: count }, () => [roll(Math.max(1, across)), roll(Math.max(1, down))]);
    }

    clip: true

    Canvas {
        id: canvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: root
            function onKindChanged(): void { canvas.requestPaint(); }
        }
        onPaint: {
            const c = getContext("2d");
            const colors = root.shades[root.kind] ?? root.shades.cloud;
            const p = root.px;
            const bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]];
            for (let y = 0; y < root.down; y++) {
                const v = (y + 0.5) / root.down * (colors.length - 1);
                const band = Math.min(colors.length - 2, Math.floor(v));
                c.fillStyle = colors[band];
                c.fillRect(0, y * p, root.across * p, p);
                c.fillStyle = colors[band + 1];
                for (let x = 0; x < root.across; x++) {
                    if (v - band > (bayer[y % 4][x % 4] + 0.5) / 16)
                        c.fillRect(x * p, y * p, p, p);
                }
            }
        }
    }

    component Pixel: Rectangle {
        required property var modelData
        x: modelData[0] * root.px
        y: modelData[1] * root.px
        width: (modelData[2] ?? 1) * root.px
        height: (modelData[3] ?? 1) * root.px
    }

    // Stars
    Repeater {
        model: root.kind === "night" ? 3 : 0
        Item {
            id: stars
            required property int index
            Repeater {
                model: root.scatter(7 + stars.index * 5, Math.max(2, Math.round(root.across / 7)))
                Pixel {
                    color: Theme.white
                    opacity: 0.8
                    visible: modelData[1] < root.down * 0.65
                }
            }
            SequentialAnimation on opacity {
                running: root.playing && root.visible
                loops: Animation.Infinite
                PauseAnimation { duration: 1700 + stars.index * 900 }
                PropertyAction { value: 0.25 }
                PauseAnimation { duration: 260 }
                PropertyAction { value: 1 }
            }
        }
    }

    // Sun or moon
    Item {
        id: disc
        readonly property int u: Math.max(1, Math.floor(root.across / 20))
        visible: ["sun", "partly", "night"].includes(root.kind)
        x: Math.floor(root.across * 0.64) * root.px
        y: Math.max(1, Math.floor(root.down * 0.17)) * root.px

        Repeater {
            model: root.kind === "night" ? [[0, 0, 2, 4], [0, 2, 4, 2]] : [[0, 0, 5, 5], [1, -1, 3, 7], [-1, 1, 7, 3]]
            Pixel {
                x: modelData[0] * root.px * disc.u
                y: modelData[1] * root.px * disc.u
                width: modelData[2] * root.px * disc.u
                height: modelData[3] * root.px * disc.u
                color: root.kind === "night" ? "#FFF1B8" : Theme.yellow
            }
        }
        Item {
            id: rays
            property bool turned: false
            visible: root.kind === "sun"
            Timer {
                running: root.playing && rays.visible
                interval: 1100
                repeat: true
                onTriggered: rays.turned = !rays.turned
            }
            Repeater {
                model: rays.turned ? [[-2, -2], [6, -2], [-2, 6], [6, 6]] : [[2, -3], [2, 7], [-3, 2], [7, 2]]
                Rectangle {
                    required property var modelData
                    x: modelData[0] * root.px * disc.u
                    y: modelData[1] * root.px * disc.u
                    width: root.px * disc.u
                    height: width
                    color: "#FFF1B8"
                }
            }
        }
    }

    // Hills
    Repeater {
        model: {
            const roll = root.dice(29);
            const bars = [];
            const [back, front] = ({ snow: ["#8E97CC", "#FFFFFF"], sun: ["#2E9E78", "#1F6E5E"], partly: ["#2E9E78", "#1F6E5E"] })[root.kind] ?? ["#3A2380", "#1C1236"];
            let far = Math.round(root.down * 0.8);
            let near = Math.round(root.down * 0.89);
            for (let x = 0; x < root.across; x += 2) {
                far = Math.max(Math.round(root.down * 0.72), Math.min(Math.round(root.down * 0.86), far + roll(3) - 1));
                near = Math.max(Math.round(root.down * 0.84), Math.min(root.down - 1, near + roll(3) - 1));
                bars.push([x, far, 2, root.down - far, back], [x, near, 2, root.down - near, front]);
            }
            return bars;
        }
        Pixel {
            color: modelData[4]
            z: modelData[1] > root.down * 0.835 ? 1 : 0
        }
    }

    // Clouds
    Item {
        id: clouds
        property int step: 0
        readonly property int s: root.across >= 36 ? 2 : 1
        readonly property var tones: ({ partly: ["#E8F4FF", "#FFFFFF"], cloud: ["#DDE0F6", "#FFFFFF"], rain: ["#8C90D2", "#B4B8E8"], snow: ["#D5DBF5", "#FFFFFF"], storm: ["#4B3A7E", "#6E5AA6"] })[root.kind] ?? null
        visible: tones !== null
        x: step * root.px
        z: 2

        Timer {
            property int way: 1
            running: root.playing && clouds.visible
            interval: 2600
            repeat: true
            onTriggered: {
                clouds.step += way;
                if (clouds.step >= 3 || clouds.step <= 0)
                    way = -way;
            }
        }
        Repeater {
            model: {
                const puff = (x, y, tone) => [[2, 0, 4, 1], [1, 1, 8, 1], [0, 2, 11, 2]].map(r => [x + r[0] * clouds.s, y + r[1] * clouds.s, r[2] * clouds.s, r[3] * clouds.s, tone]);
                const low = puff(Math.floor(root.across * 0.06), Math.round(root.down * 0.22), 1);
                return root.kind === "partly" ? low : [...puff(Math.floor(root.across * 0.46), Math.round(root.down * 0.1), 0), ...low];
            }
            Pixel { color: clouds.tones?.[modelData[4]] ?? "transparent" }
        }
    }

    // Fog rolls past in bands
    Repeater {
        model: root.kind === "fog" ? 5 : 0
        Rectangle {
            id: bank
            required property int index
            property int step: 0
            x: (((step + index * 11) % (root.across + 16)) - 16) * root.px
            y: Math.round(root.down * (0.15 + index * 0.16)) * root.px
            z: 2
            width: (12 + index % 3 * 5) * root.px
            height: root.px * 2
            color: Theme.white
            opacity: 0.45
            Timer {
                running: root.playing && root.visible
                interval: 420 + bank.index * 90
                repeat: true
                onTriggered: bank.step++
            }
        }
    }

    // Rain and snow fall one square at a time. Two copies, so the loop has no seam.
    component Falling: Item {
        id: falling
        property int seed: 1
        property real density: 20
        property int tall: 1
        property int time: 1300
        property color tint: "#9AD3FF"
        property real t: 0

        z: 3
        width: root.width
        height: root.height
        y: Math.floor(t) * root.px - height

        NumberAnimation on t {
            running: root.playing && root.visible
            from: 0
            to: root.down
            duration: falling.time
            loops: Animation.Infinite
        }
        Repeater {
            model: root.scatter(falling.seed, Math.round(falling.density * root.across * root.down / 1000) + 3)
            Item {
                required property var modelData
                Rectangle {
                    x: modelData[0] * root.px
                    y: modelData[1] * root.px
                    width: root.px
                    height: root.px * falling.tall
                    color: falling.tint
                }
                Rectangle {
                    x: modelData[0] * root.px
                    y: (modelData[1] + root.down) * root.px
                    width: root.px
                    height: root.px * falling.tall
                    color: falling.tint
                }
            }
        }
    }
    Loader {
        active: root.kind === "rain" || root.kind === "storm"
        z: 3
        sourceComponent: Item {
            Falling { seed: 3; density: 20; time: root.kind === "storm" ? 1000 : 2200; tint: "#58B4FF"; opacity: 0.8 }
            Falling { seed: 11; density: 20; tall: 2; time: root.kind === "storm" ? 750 : 1300 }
        }
    }
    Loader {
        active: root.kind === "snow"
        z: 3
        sourceComponent: Item {
            Falling { seed: 3; density: 22; time: 7000; tint: "#FFFFFF" }
            Falling { seed: 11; density: 12; time: 11000; tint: "#FFFFFF"; opacity: 0.7 }
        }
    }

    // Lightning
    Item {
        id: bolt
        opacity: 0
        visible: root.kind === "storm"
        z: 4
        x: Math.floor(root.across * 0.55) * root.px
        y: Math.round(root.down * 0.34) * root.px
        Repeater {
            model: [[2, 0], [1, 2], [0, 4], [2, 5], [1, 7], [0, 9]]
            Pixel { width: 2 * root.px; height: 3 * root.px; color: Theme.yellow }
        }
        SequentialAnimation on opacity {
            running: root.playing && bolt.visible
            loops: Animation.Infinite
            PauseAnimation { duration: 3800 }
            PropertyAction { value: 1 }
            PauseAnimation { duration: 90 }
            PropertyAction { value: 0 }
            PauseAnimation { duration: 80 }
            PropertyAction { value: 1 }
            PauseAnimation { duration: 140 }
            PropertyAction { value: 0 }
        }
    }
}
