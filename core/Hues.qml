pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.launcher

// Where the six colours come from: the ones in Theme.qml, or the wallpaper.
// Red isn't one of them. It always means something's wrong.
Singleton {
    id: root

    readonly property var ways: ["yours", "distinct", "close"]
    readonly property var names: ["pink", "orange", "yellow", "green", "blue", "violet"]
    property string way: "yours"

    // Six for each way of picking. Keeps the last wallpaper's until the new one's been looked at.
    property var picks: ({})
    function colors(which: string): var {
        return which === "yours" ? Theme.yours : picks[which] ?? Theme.yours;
    }
    readonly property var now: colors(way)
    onNowChanged: Theme.picked = now

    function use(which: string): void {
        if (which === way || !ways.includes(which))
            return;
        way = which;
        save();
    }
    function step(by: int): void {
        use(ways[(ways.indexOf(way) + by + ways.length) % ways.length]);
    }

    // Something has to mention this file for it to start
    function wake(): void {}

    // Remembered, so it starts in the right colours instead of changing to them
    FileView {
        id: store
        path: Quickshell.statePath("colours.json")
        blockLoading: true
        printErrors: false
    }
    function save(): void {
        store.setText(JSON.stringify({ way, picks }));
    }
    Component.onCompleted: {
        try {
            const saved = JSON.parse(store.text());
            picks = saved.picks ?? {};
            way = ways.includes(saved.way) ? saved.way : "yours";
        } catch (e) {}
        Theme.picked = now;
        starting.start();
    }
    Timer {
        id: starting
        interval: 600
        onTriggered: Theme.fading = true
    }

    // 256 colours, each standing for the same amount of the picture
    ColorQuantizer {
        source: Wallpapers.look(Wallpapers.picture)
        depth: 8
        rescaleSize: 128
        onColorsChanged: {
            if (colors.length === 0)
                return;
            const seen = Array.from(colors, c => root.measure(c.r, c.g, c.b));
            root.picks = { distinct: root.six(seen, 40), close: root.six(seen, 24) };
            root.save();
        }
    }

    // ---- Picking
    // Colours are measured as lightness, strength and hue, in a way that matches how they look (OKLCH).
    // Only the hue is taken from the picture. The rest is set here, which is what stops them being dusty.

    function measure(r: real, g: real, b: real): var {
        const flat = c => c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
        r = flat(r);
        g = flat(g);
        b = flat(b);
        const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
        const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
        const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
        const x = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s;
        const y = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
        return {
            light: 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
            strength: Math.hypot(x, y),
            hue: (Math.atan2(y, x) * 180 / Math.PI + 360) % 360
        };
    }
    function mix(light: real, strength: real, hue: real): var {
        const x = strength * Math.cos(hue * Math.PI / 180);
        const y = strength * Math.sin(hue * Math.PI / 180);
        const l = Math.pow(light + 0.3963377774 * x + 0.2158037573 * y, 3);
        const m = Math.pow(light - 0.1055613458 * x - 0.0638541728 * y, 3);
        const s = Math.pow(light - 0.0894841775 * x - 1.291485548 * y, 3);
        return [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s];
    }

    // How light each hue looks its best. Yellow has to be bright, violet doesn't.
    readonly property var best: [[0, 0.73], [50, 0.77], [95, 0.88], [150, 0.83], [200, 0.82], [250, 0.75], [295, 0.71], [340, 0.73], [360, 0.73]]
    function vivid(hue: real): string {
        const at = best.findIndex(b => hue <= b[0]);
        const [from, to] = [best[Math.max(0, at - 1)], best[at]];
        const light = to[0] === from[0] ? to[1] : from[1] + (to[1] - from[1]) * (hue - from[0]) / (to[0] - from[0]);
        // As strong as a screen can show
        let strength = 0;
        for (let step = 0.2; step > 0.0005; step /= 2)
            if (mix(light, strength + step, hue).every(c => c >= -0.0005 && c <= 1.0005))
                strength += step;
        return "#" + mix(light, Math.min(strength * 0.96, 0.175), hue).map(c => {
            c = Math.max(0, Math.min(1, c));
            c = c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
            return Math.round(c * 255).toString(16).padStart(2, "0");
        }).join("");
    }

    function apart(a: real, b: real): real {
        const d = Math.abs(a - b) % 360;
        return Math.min(d, 360 - d);
    }
    // Too close to the warning red
    function barred(hue: real): bool {
        return hue > 5 && hue < 43;
    }

    // Six hues at least `space` degrees apart: the picture's own first, then their neighbours
    function six(seen: var, space: real): var {
        const amount = Array(360).fill(0);
        for (const c of seen) {
            // Greys and near blacks don't really have a hue
            if (c.strength < 0.03 || c.light < 0.12)
                continue;
            for (let d = -30; d <= 30; d++)
                amount[Math.round(c.hue + d + 360) % 360] += c.strength * Math.exp(-d * d / 200);
        }
        const least = Math.max(...amount) * 0.05;
        const hues = [];
        const free = hue => !barred(hue) && hues.every(h => apart(h, hue) >= space);

        while (hues.length < 6) {
            let at = -1;
            for (let h = 0; h < 360; h++)
                if (amount[h] > least && free(h) && (at < 0 || amount[h] > amount[at]))
                    at = h;
            if (at < 0)
                break;
            // Only a real peak counts, not the slope beside one that's taken
            if (hues.length === 0 || [1, 2, 3].every(d => amount[at] >= amount[(at + d) % 360] && amount[at] >= amount[(at - d + 360) % 360]))
                hues.push(at);
            else
                for (let d = -3; d <= 3; d++)
                    amount[(at + d + 360) % 360] = 0;
        }
        if (hues.length === 0)
            hues.push(250);
        while (hues.length < 6) {
            let at = -1;
            let cost = Infinity;
            for (let h = 0; h < 360; h++) {
                if (!free(h))
                    continue;
                const far = Math.min(...hues.map(other => apart(other, h))) + apart(hues[0], h) * 0.6;
                if (far < cost) {
                    cost = far;
                    at = h;
                }
            }
            if (at < 0)
                space -= 2;
            else
                hues.push(at);
        }

        // Whichever is nearest your green becomes the green one, and so on
        const homes = names.map(name => {
            const c = Qt.color(Theme.yours[name]);
            return measure(c.r, c.g, c.b).hue;
        });
        let order = hues;
        let total = Infinity;
        const place = (left, used, sum) => {
            if (sum >= total)
                return;
            if (left.length === 0) {
                total = sum;
                order = used;
                return;
            }
            left.forEach((hue, i) => place(left.filter((_, j) => j !== i), [...used, hue], sum + Math.pow(apart(hue, homes[used.length]), 2)));
        };
        place(hues, [], 0);

        const result = {};
        names.forEach((name, i) => result[name] = vivid(order[i]));
        return result;
    }
}
