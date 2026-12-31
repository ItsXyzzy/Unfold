import QtQuick

// The weather as a pattern: squares spreading out from the sun, bars drifting past, streaks falling.
// Clear, night, some cloud, cloudy, fog, rain, snow or storm. Some cloud and fog have a night one too.
// The colours are fixed, not the theme's. Some themes have a green yellow, and the sun isn't green.
Item {
    id: root

    property string kind: "cloud"
    property bool playing: true
    // Where the sun or moon goes, from the left
    property real middle: width * 0.72

    // The one on a day is shorter, so everything on it is too
    readonly property bool small: height < 100

    clip: true

    // The same numbers every time, so it doesn't jump about. Each is 0 to 1.
    function dice(seed: int): var {
        let n = seed * 7919 + 13;
        return () => {
            n = (n * 1103515245 + 12345) % 2147483648;
            return Math.floor(n / 65536) / 32768;
        };
    }

    Loader {
        anchors.fill: parent
        sourceComponent: ({ sun: clear, night: night, partly: partly, partlyNight: partlyNight, fog: fog, fogNight: fogNight, rain: rain, snow: snow, storm: storm })[root.kind] ?? cloudy
    }

    // Squares inside squares, growing out from the middle for as long as you look
    component Rings: Item {
        id: rings
        property var colors: []
        // How long each takes to become the next one out
        property int time: 3000
        property color core
        property real size: root.small ? 20 : 60

        readonly property int gap: root.small ? 12 : 26
        readonly property real down: root.small ? height / 2 : height * 0.4
        property real t: 0
        readonly property int turns: Math.floor(t)

        anchors.fill: parent

        NumberAnimation on t {
            running: root.playing && root.visible
            from: 0
            to: rings.colors.length
            duration: rings.time * rings.colors.length
            loops: Animation.Infinite
        }
        Repeater {
            model: Math.ceil(Math.max(rings.width, rings.height) / rings.gap) + 1
            Rectangle {
                required property int index
                // The furthest out goes underneath
                readonly property int far: Math.ceil(Math.max(rings.width, rings.height) / rings.gap) - index
                readonly property real reach: (far + rings.t - rings.turns) * rings.gap
                x: root.middle - reach
                y: rings.down - reach
                width: reach * 2
                height: reach * 2
                color: rings.colors[(far - rings.turns + rings.colors.length) % rings.colors.length]
            }
        }
        Rectangle {
            x: root.middle - width / 2
            y: rings.down - height / 2
            z: 2
            width: rings.size
            height: rings.size
            color: rings.core
        }
    }

    // Long things going down, some faster than others. Each is drawn twice, so there's never a gap.
    component Falling: Item {
        id: falling
        property int seed: 1
        property var colors: []
        // How tall they are, out of the whole tile
        property real least: 0.1
        property real most: 0.3
        property int wide: lane
        property int time: 2000

        readonly property int lane: root.small ? 5 : 10
        readonly property real loop: height * (1 + most)

        anchors.fill: parent

        Repeater {
            model: 3
            Item {
                id: group
                required property int index
                property real t: 0
                y: t * falling.loop - falling.loop - falling.height * falling.most

                NumberAnimation on t {
                    running: root.playing && root.visible
                    from: 0
                    to: 1
                    duration: falling.time * (1 + group.index * 0.35)
                    loops: Animation.Infinite
                }
                Repeater {
                    model: {
                        const roll = root.dice(falling.seed + group.index);
                        const lanes = Math.ceil(falling.width / falling.lane);
                        const all = [];
                        for (let i = 0; i < lanes; i++) {
                            const [at, tall] = [roll(), roll()];
                            // Every lane goes to one of the three
                            if (Math.floor(root.dice(falling.seed * 31 + i)() * 3) === group.index)
                                all.push([i, at, falling.least + (falling.most - falling.least) * tall]);
                        }
                        return [...all, ...all.map(one => [one[0], one[1] + 1, one[2]])];
                    }
                    Rectangle {
                        required property var modelData
                        x: modelData[0] * falling.lane + Math.floor((falling.lane - width) / 2)
                        y: modelData[1] * falling.loop
                        width: falling.wide
                        height: modelData[2] * falling.height
                        color: falling.colors[modelData[0] % falling.colors.length]
                    }
                }
            }
        }
    }

    // One bar crossing, then coming round again
    component Passing: Item {
        id: passing
        property color tint
        property real long: 100
        property real start: 0
        property int time: 30000
        property bool back: false
        property real t: 0
        readonly property real loop: root.width + long

        NumberAnimation on t {
            running: root.playing && root.visible
            from: 0
            to: 1
            duration: passing.time
            loops: Animation.Infinite
        }
        Repeater {
            model: 2
            Rectangle {
                required property int index
                readonly property real gone: passing.start + (passing.back ? 1 - passing.t : passing.t) - index
                x: gone * passing.loop - passing.long
                width: passing.long
                height: passing.height
                color: passing.tint
            }
        }
    }

    // One that only goes a little way, and comes back
    component Swaying: Rectangle {
        id: swaying
        property real from: 0
        property real sway: 20
        property int time: 9000
        property real t: 0
        x: from + sway * t

        SequentialAnimation on t {
            running: root.playing && root.visible
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: 1; duration: swaying.time; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1; to: 0; duration: swaying.time; easing.type: Easing.InOutSine }
        }
    }

    // The moon, and stars behind it
    component Dark: Rings {
        colors: ["#2B1B63", "#251757", "#1F134B", "#251757"]
        core: "#FFF1B8"
        time: 5500

        // Stars, in three lots so they don't all blink at once
        Repeater {
            model: 3
            Item {
                id: stars
                required property int index
                z: 1
                width: root.width
                height: root.height
                Repeater {
                    model: {
                        const roll = root.dice(5 + stars.index);
                        return Array.from({ length: Math.ceil(root.width * root.height / 9000) + 2 }, () => [roll(), roll(), roll()]);
                    }
                    Rectangle {
                        required property var modelData
                        x: Math.round(modelData[0] * root.width)
                        y: Math.round(modelData[1] * root.height)
                        width: root.small ? 2 : modelData[2] > 0.7 ? 5 : 3
                        height: width
                        color: "#FFFFFF"
                    }
                }
                SequentialAnimation on opacity {
                    running: root.playing && root.visible
                    loops: Animation.Infinite
                    NumberAnimation { from: 1; to: 0.25; duration: 1500 + stars.index * 700; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.25; to: 1; duration: 1500 + stars.index * 700; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    // Clouds across the bottom half of the sun or moon, whichever way they've gone
    component Across: Repeater {
        id: across
        property var colors: []
        property real size
        property real down
        model: [[-0.95, 2.1, 0.5], [-0.8, 2.5, -0.45], [-0.45, 1.8, 0.4], [-0.6, 1.5, -0.35]]
        Swaying {
            required property int index
            required property var modelData
            z: 3
            from: root.middle + modelData[0] * across.size
            sway: modelData[2] * across.size
            time: 7000 + index * 1700
            y: across.down + index * height
            width: modelData[1] * across.size
            height: root.small ? 6 : 18
            color: across.colors[index]
        }
    }

    // Thin bars, drifting past each other
    component Haze: Rectangle {
        id: haze
        property color light
        property color dark
        readonly property int rows: root.small ? 11 : 18
        Repeater {
            model: {
                const roll = root.dice(9);
                return Array.from({ length: haze.rows }, () => [roll(), roll(), roll()]);
            }
            Swaying {
                required property int index
                required property var modelData
                readonly property bool pale: index % 2 === 0
                from: pale ? -0.4 * root.width : (0.1 + 0.3 * modelData[0]) * root.width
                sway: (pale ? 0.35 : -0.3) * root.width
                time: 7000 + 7000 * modelData[1]
                y: Math.round(index * root.height / haze.rows)
                width: root.width * (pale ? 0.75 + 0.3 * modelData[0] : 1.4)
                height: Math.max(2, Math.round(root.height / haze.rows * (0.35 + 0.4 * modelData[2])))
                color: pale ? haze.light : haze.dark
            }
        }
    }

    Component {
        id: clear
        Rings {
            colors: ["#FFD23F", "#FFC234", "#FFB13A", "#FFA043", "#FF8F4A", "#FFA043", "#FFB13A", "#FFC234"]
            core: "#FFFFFF"
        }
    }

    Component {
        id: night
        Dark {}
    }

    Component {
        id: partly
        Rings {
            id: day
            colors: ["#58B4FF", "#6ABDFF", "#7CC6FF", "#6ABDFF"]
            core: "#FFD23F"
            size: root.small ? 24 : 76
            time: 3400
            Across { size: day.size; down: day.down; colors: ["#FFFFFF", "#D5ECFF", "#FFFFFF", "#B4DDFF"] }
        }
    }

    Component {
        id: partlyNight
        Dark {
            id: late
            size: root.small ? 24 : 76
            Across { size: late.size; down: late.down; colors: ["#A79FDE", "#7E75BC", "#968DD0", "#5F559C"] }
        }
    }

    Component {
        id: cloudy
        Rectangle {
            id: overcast
            readonly property int rows: root.small ? 7 : 9
            color: "#B08CFF"
            Repeater {
                model: {
                    const roll = root.dice(4);
                    return Array.from({ length: overcast.rows }, () => [roll(), roll(), roll()]);
                }
                Passing {
                    required property int index
                    required property var modelData
                    // Whole pixels, so there's no line between them
                    y: Math.round(index * root.height / overcast.rows)
                    height: Math.round((index + 1) * root.height / overcast.rows) - y
                    tint: ["#C6ABFF", "#9C78F0", "#DCCBFF", "#8A66E0", "#FFFFFF"][index % 5]
                    long: root.width * (0.45 + 0.45 * modelData[0])
                    start: modelData[1]
                    time: 26000 + 26000 * modelData[2]
                    back: index % 2 === 1
                }
            }
        }
    }

    Component {
        id: fog
        Haze { color: "#C9CDE2"; light: "#E9EBF5"; dark: "#B3B8D4" }
    }

    Component {
        id: fogNight
        Haze { color: "#37305F"; light: "#5A5288"; dark: "#292249" }
    }

    Component {
        id: rain
        Rectangle {
            color: "#2F6FD6"
            Falling { seed: 3; least: 0.3; most: 0.8; time: 4200; colors: ["#58B4FF", "#4590EA", "#1F55B8"] }
            Falling { seed: 23; least: 0.08; most: 0.25; time: 1500; wide: root.small ? 2 : 4; colors: ["#FFFFFF", "#BFE2FF", "#9AD3FF"] }
        }
    }

    // Three lots of squares, the bigger ones nearer and faster
    Component {
        id: snow
        Rectangle {
            id: snowing
            color: "#A9C4FF"
            Repeater {
                model: 3
                Item {
                    id: flakes
                    required property int index
                    readonly property int size: (root.small ? [3, 4, 6] : [5, 8, 12])[index]
                    readonly property real loop: root.height + size * 2
                    property real t: 0
                    y: (t - 1) * loop - size
                    NumberAnimation on t {
                        running: root.playing && root.visible
                        from: 0
                        to: 1
                        duration: [26000, 18000, 13000][flakes.index]
                        loops: Animation.Infinite
                    }
                    Repeater {
                        model: {
                            // One somewhere in each square of a grid, so they're even without being in rows
                            const roll = root.dice(17 + flakes.index);
                            const gap = flakes.size * 5;
                            const [across, down] = [Math.ceil(root.width / gap), Math.max(1, Math.round(flakes.loop / gap))];
                            const all = [];
                            for (let i = 0; i < across * down; i++)
                                all.push([(i % across + roll()) * gap, (Math.floor(i / across) + roll()) / down, roll()]);
                            return [...all, ...all.map(one => [one[0], one[1] + 1, one[2]])];
                        }
                        Rectangle {
                            required property var modelData
                            x: modelData[0] - width / 2
                            y: modelData[1] * flakes.loop
                            width: flakes.size
                            height: flakes.size
                            // A quarter turn looks the same as none, so it can do any number of them
                            rotation: modelData[2] * 90 + flakes.t * (modelData[2] > 0.5 ? 270 : -270)
                            antialiasing: true
                            color: flakes.index === 0 ? "#D6E3FF" : "#FFFFFF"
                        }
                    }
                }
            }
        }
    }

    // Lightning turns the whole thing yellow. Not on the small ones, a row of them going off is a lot.
    Component {
        id: storm
        Rectangle {
            id: storming
            property bool lit: false
            color: lit ? "#FFD23F" : "#2A1A5E"
            Falling { seed: 3; least: 0.3; most: 0.8; time: 2700; colors: storming.lit ? ["#FFC234", "#FFB13A", "#FFDF70"] : ["#4A2F96", "#6A45C4", "#1D1040"] }
            Falling { seed: 23; least: 0.08; most: 0.25; time: 950; wide: root.small ? 2 : 4; colors: storming.lit ? ["#120C20"] : ["#B08CFF", "#DCCBFF", "#FFD23F"] }
            SequentialAnimation on lit {
                running: root.playing && root.visible && !root.small
                loops: Animation.Infinite
                PauseAnimation { duration: 5200 }
                PropertyAction { value: true }
                PauseAnimation { duration: 90 }
                PropertyAction { value: false }
                PauseAnimation { duration: 110 }
                PropertyAction { value: true }
                PauseAnimation { duration: 140 }
                PropertyAction { value: false }
            }
        }
    }
}
