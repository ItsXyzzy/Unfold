import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.core
import qs.launcher
import qs.services

// The workspace you're on shrinks into a card, and the others fold out around it.
// Everything's placed from three numbers: `out`, how far yours has shrunk, `clock`, which
// deals the others out one by one, and `going`, which puts it all away again.
Item {
    id: root

    // How tall the whole screen is. The bar's outside of this.
    property int tall: height
    readonly property int above: Prefs.low ? 0 : tall - height

    // ---- What's here. Workspaces go by name: "1", or "special:music".

    readonly property var monitor: Hyprland.monitors?.values.find(one => one.name === Overview.screen) ?? Hyprland.focusedMonitor
    // The one you came from. If a special one's open that's it, and `under` is what's behind it.
    property string home: ""
    readonly property string raised: monitor?.lastIpcObject?.specialWorkspace?.name ?? ""
    readonly property string under: {
        const now = monitor?.activeWorkspace?.name ?? String(monitor?.activeWorkspace?.id ?? 1);
        return now.startsWith("special") ? "1" : now;
    }
    // What `under` was when this opened
    property string began: ""
    // The one that fills the screen when this goes away
    property string hero: ""
    property var places: []
    readonly property var rects: arrange(places.length, width, height)

    readonly property var windows: Hyprland.toplevels.values.filter(one => one.lastIpcObject?.size && !one.lastIpcObject.hidden)
    function nameOf(window: var): string {
        return window?.lastIpcObject?.workspace?.name ?? "";
    }
    function gather(): void {
        const names = windows.map(nameOf);
        const busy = names.map(Number).filter(id => id > 0 && id <= 10);
        // With something in all of them, there's a spare one at the end. Nothing's added or taken away
        // once it's up unless it has to be, or it'd all move while you're aiming at it.
        let count = Math.max(Desktop.count, Number(under) || 0, ...busy, ...places.map(Number).filter(id => id > 0));
        if (!started && count < 10 && Array.from({ length: count }, (_, i) => i + 1).every(id => busy.includes(id)))
            count++;
        const plain = Array.from({ length: count }, (_, i) => String(i + 1));
        const specials = [...new Set([...places, ...names].filter(name => name.startsWith("special") && name !== home))].sort();
        const next = [home, ...plain.filter(name => name !== home), ...specials];
        if (next.join() !== places.join())
            places = next;
    }
    onWindowsChanged: {
        // It might have closed while you had hold of it
        if (carried && !windows.includes(carried))
            carried = null;
        if (home !== "")
            gather();
    }

    // Keeps up with windows opening, closing and moving
    Connections {
        target: Hyprland
        function onRawEvent(event: var): void {
            if (event.name === "activespecial")
                Hyprland.refreshMonitors();
            if (/^(openwindow|closewindow|movewindow|changefloatingmode|fullscreen)/.test(event.name)) {
                soon.restart();
                later.restart();
            }
        }
        // Changed from somewhere else, like the bar or a key. Moving to another screen isn't that.
        function onFocusedWorkspaceChanged(): void {
            const to = Hyprland.focusedWorkspace;
            const now = to?.name ?? "";
            if (root.steady && now !== "" && now !== root.began && !now.startsWith("special") && (to.monitor?.name ?? Overview.screen) === Overview.screen)
                root.leave(now, false);
        }
    }
    Timer { id: soon; interval: 40; onTriggered: Desktop.refresh() }
    Timer { id: later; interval: 300; onTriggered: Desktop.refresh() }

    // ---- Where the cards go: yours big, some beside it, the rest underneath

    readonly property int space: 16
    readonly property int spine: 44
    readonly property int edge: 8
    readonly property int bigSpine: 58
    function arrange(count: int, wide: real, high: real): var {
        if (count === 0 || wide < 200 || high < 200)
            return [];
        const shape = wide / high;
        const [roomX, roomY] = [wide - 120, high - 88];
        const across = tall => spine + edge + (tall - edge * 2) * shape;
        const others = count - 1;
        let best = null;
        for (let side = Math.min(2, others); side <= Math.min(4, others); side++) {
            for (let lines = side === others ? 0 : 1; lines <= (side === others ? 0 : 2); lines++) {
                const left = others - side;
                const first = lines === 2 ? Math.floor(left / 2) : left;
                const split = lines === 0 ? [] : lines === 1 ? [left] : [first, left - first];
                if (split.includes(0))
                    continue;
                for (let big = roomY; big > 120; big -= 4) {
                    const small = (big - space * (side - 1)) / side;
                    const main = bigSpine + edge + (big - edge * 2) * shape;
                    const total = main + space + across(small);
                    const tops = split.map(n => ((total - space * (n - 1)) / n - spine - edge) / shape + edge * 2);
                    const used = tops.reduce((sum, one) => sum + one + space, big);
                    if (total > roomX || used > roomY)
                        continue;
                    const score = Math.min(small, ...tops) + big * 0.35;
                    if (!best || score > best.score)
                        best = { score, side, split, big, small, main, total, tops, used };
                    break;
                }
            }
        }
        if (!best)
            return [];
        const x = (wide - best.total) / 2;
        let y = (high - best.used) / 2;
        const found = [{ x, y, w: best.main, h: best.big, hinge: "top" }];
        for (let i = 0; i < best.side; i++)
            found.push({ x: x + best.main + space, y: y + i * (best.small + space), w: best.total - best.main - space, h: best.small, hinge: "left" });
        y += best.big + space;
        best.split.forEach((n, line) => {
            const w = (best.total - space * (n - 1)) / n;
            for (let i = 0; i < n; i++)
                found.push({ x: x + i * (w + space), y, w, h: best.tops[line], hinge: "top" });
            y += best.tops[line] + space;
        });
        // Whole pixels, so everything's sharp
        return found.map(one => {
            const [left, top] = [Math.round(one.x), Math.round(one.y)];
            return { x: left, y: top, w: Math.round(one.x + one.w) - left, h: Math.round(one.y + one.h) - top, hinge: one.hinge };
        });
    }

    // A card as it is right now: where it is, and where the windows go in it
    function card(name: string): var {
        const at = places.indexOf(name);
        const one = rects[at];
        if (!one)
            return null;
        const back = at === 0 ? bigSpine : spine;
        const area = { x: one.x + back, y: one.y + edge, w: one.w - back - edge, h: one.h - edge * 2 };
        if (name !== hero || out >= 1)
            return { x: one.x, y: one.y, w: one.w, h: one.h, area, back };
        // At the start, what's in it is exactly where it really is
        const mix = (from, to) => from + (to - from) * out;
        const now = { x: mix(0, area.x), y: mix(0, area.y), w: mix(width, area.w), h: mix(height, area.h) };
        return { x: now.x - back, y: now.y - edge, w: now.w + back + edge, h: now.h + edge * 2, area: now, back };
    }
    // How a card's folded. The windows in it fold round the same edge, so it all moves as one.
    function fold(name: string): real {
        const at = places.indexOf(name);
        if (name === hero)
            return 1;
        const t = Math.max(0, Math.min(1, (clock * dealing - 90 - at * 42) / 400)) - 1;
        // Goes slightly past flat
        return Math.max(0, (1 + 2.1 * t * t * t + 1.1 * t * t) * (1 - Math.min(1, going * 1.7)));
    }
    function hinge(name: string): string {
        return rects[places.indexOf(name)]?.hinge ?? "top";
    }

    // Where a window is on its workspace, as parts of it. Other screens can be other sizes.
    function part(window: var): var {
        const o = window?.lastIpcObject;
        if (!o?.size)
            return null;
        const owner = Hyprland.monitors?.values.find(one => one.id === o.monitor);
        const info = owner?.lastIpcObject;
        let screen = { x: monitor?.x ?? 0, y: (monitor?.y ?? 0) + above, w: width, h: height };
        if (owner && owner.name !== Overview.screen && info?.width) {
            const [left, top, right, bottom] = info.reserved ?? [0, 0, 0, 0];
            const turned = (info.transform ?? 0) % 2 === 1;
            const scale = info.scale || 1;
            const [w, h] = [(turned ? info.height : info.width) / scale, (turned ? info.width : info.height) / scale];
            screen = { x: info.x + left, y: info.y + top, w: w - left - right, h: h - top - bottom };
        }
        return { x: (o.at[0] - screen.x) / screen.w, y: (o.at[1] - screen.y) / screen.h, w: o.size[0] / screen.w, h: o.size[1] / screen.h };
    }

    // ---- Coming and going

    property real clock: 0
    property real shrink: 0
    property real going: 0
    readonly property real out: shrink * (1 - going)
    readonly property real dealing: 90 + places.length * 42 + 400
    // Out, and not on its way anywhere
    readonly property bool steady: started && !parting && shrink === 1
    property bool started: false
    property bool parting: false
    Binding { target: Overview; property: "amount"; value: root.out }

    Component.onCompleted: {
        settle();
        ready.restart();
    }
    function settle(): void {
        home = raised || under;
        began = under;
        hero = home;
        gather();
    }
    // Waits for pictures of the windows, so nothing flickers. Not for long, though.
    property int waited: 0
    Timer {
        id: ready
        interval: 16
        repeat: true
        onTriggered: {
            root.waited += interval;
            // Hyprland might only have said just now
            root.settle();
            let all = true;
            for (let i = 0; i < shots.count; i++) {
                const shot = shots.itemAt(i);
                if (shot && shot.place === root.home && !shot.ready)
                    all = false;
            }
            if (root.waited < 48 || root.rects.length === 0 || !all && root.waited < 320)
                return;
            stop();
            root.started = true;
            arriving.start();
        }
    }
    ParallelAnimation {
        id: arriving
        NumberAnimation { target: root; property: "shrink"; to: 1; duration: 440 * Theme.pace; easing.type: Easing.InOutCubic }
        NumberAnimation { target: root; property: "clock"; to: 1; duration: root.dealing * Theme.pace }
    }
    SequentialAnimation {
        id: putting
        property int linger: 0
        NumberAnimation { target: root; property: "going"; to: 1; duration: 360 * Theme.pace; easing.type: Easing.InOutCubic }
        // Hyprland slides the workspace in behind this, so let it get there
        PauseAnimation { duration: putting.linger }
        ScriptAction { script: Overview.finished() }
    }

    function leave(to: string, slides: bool): void {
        if (parting)
            return;
        if (!started) {
            Overview.finished();
            return;
        }
        parting = true;
        carried = null;
        // A special one closes by itself once it's empty
        if (to === home && home.startsWith("special") && raised === "")
            to = under;
        hero = places.includes(to) ? to : "";
        putting.linger = to !== home ? 140 : 0;
        putting.start();
    }
    function go(name: string, window: var): void {
        if (parting)
            return;
        const inside = windows.filter(one => nameOf(one) === name);
        // Special ones stay open over whatever you go to, so put it away
        if (raised !== "" && raised !== name && !name.startsWith("special"))
            Desktop.toggleSpecial(raised);
        if (window)
            Desktop.jumpTo(window);
        else if (name.startsWith("special") && inside.length > 0)
            Desktop.jumpTo(inside[0]);
        else if (name !== under && !name.startsWith("special"))
            Desktop.show(Number(name));
        leave(name.startsWith("special") && inside.length === 0 ? home : name, true);
    }
    Connections {
        target: Overview
        function onLeaving(): void { root.leave(root.home, false); }
    }

    // ---- Keys

    property string pick: ""
    function step(dx: int, dy: int): void {
        const from = rects[Math.max(0, places.indexOf(pick || home))];
        if (!from)
            return;
        const [x, y] = [from.x + from.w / 2, from.y + from.h / 2];
        // How far a spot is from something, or 0 if it's level with it
        const past = (spot, start, size) => Math.max(0, start - spot, spot - start - size);
        let best = null;
        rects.forEach((one, i) => {
            // Along the way you pressed, and as little to the side as possible
            const along = (one.x + one.w / 2 - x) * dx + (one.y + one.h / 2 - y) * dy;
            const near = dx !== 0 ? past(x, one.x, one.w) : past(y, one.y, one.h);
            const aside = dx !== 0 ? past(y, one.y, one.h) : past(x, one.x, one.w);
            if (one !== from && along > 0 && near > 0 && (!best || near + aside * 3 < best.far))
                best = { far: near + aside * 3, name: places[i] };
        });
        pick = best?.name ?? (pick || home);
    }
    Keys.onPressed: event => {
        event.accepted = true;
        const digit = event.key - Qt.Key_0;
        if (event.key === Qt.Key_Escape && carried)
            carried = null;
        else if (event.key === Qt.Key_Escape)
            leave(home, false);
        else if (event.key === Qt.Key_Left)
            step(-1, 0);
        else if (event.key === Qt.Key_Right)
            step(1, 0);
        else if (event.key === Qt.Key_Up)
            step(0, -1);
        else if (event.key === Qt.Key_Down)
            step(0, 1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
            go(pick || home, null);
        else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
            pick = places[(places.indexOf(pick || home) + (event.key === Qt.Key_Tab ? 1 : places.length - 1)) % places.length];
        else if (digit >= 0 && digit <= 9 && event.modifiers === Qt.NoModifier)
            go(String(digit || 10), null);
        else
            event.accepted = false;
    }

    // ---- Carrying a window

    property var carried: null
    property point pointer: Qt.point(0, 0)
    readonly property string aim: {
        if (!carried)
            return "";
        const at = rects.findIndex(one => pointer.x >= one.x && pointer.x < one.x + one.w && pointer.y >= one.y && pointer.y < one.y + one.h);
        return places[at] ?? "";
    }

    // ---- What you see

    // The real windows are still there underneath, so this covers them up
    Item {
        anchors.fill: parent
        clip: true
        opacity: Math.min(1, root.out * 8)
        Image {
            y: -root.above
            width: root.width
            height: root.tall
            source: Wallpapers.look(Wallpapers.picture)
            sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
            fillMode: Image.PreserveAspectCrop
        }
        Rectangle {
            anchors.fill: parent
            color: Theme.ink
            opacity: (Wallpapers.picture === "" ? 1 : 0.62) * root.out
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: root.started
        onClicked: root.leave(root.home, false)
    }

    Repeater {
        model: ScriptModel { values: root.places }

        OverviewCard {
            required property string modelData
            name: modelData
            view: root
        }
    }
    Repeater {
        id: shots
        model: ScriptModel { values: root.windows }

        OverviewShot {
            required property var modelData
            window: modelData
            view: root
        }
    }
}
