import Quickshell
import QtQuick
import qs.core
import qs.parts

// Your apps, biggest first. Type and they reshuffle around the best match.
Section {
    id: root

    property string query: ""
    property int page: 0
    property int at: 0
    property string armed: ""

    readonly property bool searching: query.trim() !== ""
    readonly property var special: clipping ? null : Launch.special(query)
    readonly property int pages: Math.max(1, 1 + Math.ceil((Launch.ranked.length - mosaic.length) / list.length))

    // Places are [x, y, wide, tall] in 48px steps
    readonly property var mosaic: [[0, 0, 4, 4], [4, 0, 3, 2], [7, 0, 3, 2], [4, 2, 2, 2], [6, 2, 2, 2], [8, 2, 2, 2], [0, 4, 2, 2], [2, 4, 2, 2], [4, 4, 2, 2], [6, 4, 2, 2], [8, 4, 2, 2], ...Array.from({ length: 10 }, (_, i) => [i, 6, 1, 1])]
    readonly property var matches: [[0, 0, 4, 4], [4, 0, 3, 2], [7, 0, 3, 2], [4, 2, 3, 2], [7, 2, 3, 2], [0, 4, 2, 2], [2, 4, 2, 2], [4, 4, 2, 2], [6, 4, 2, 2], [8, 4, 2, 2]]
    // Later pages, for everything else
    readonly property var list: Array.from({ length: 14 }, (_, i) => [(i % 2) * 5, Math.floor(i / 2), 5, 1])

    readonly property var places: searching ? matches : page === 0 ? mosaic : list
    readonly property var found: {
        if (picking || clipping || tuning)
            return [];
        if (query.trim().startsWith(">"))
            return special ? [special] : [];
        if (searching)
            return [...(special ? [special] : []), ...Launch.search(query)].slice(0, matches.length);
        if (page === 0)
            return Launch.ranked.slice(0, mosaic.length);
        const from = mosaic.length + (page - 1) * list.length;
        return Launch.ranked.slice(from, from + list.length);
    }
    readonly property var slots: {
        const where = {};
        found.forEach((item, i) => where[item.key] = i);
        return where;
    }
    // At the bottom, a few results sit down by the search instead of floating above it
    readonly property int spare: Prefs.low && found.length > 0 ? 7 - Math.max(...places.slice(0, found.length).map(at => at[1] + at[3])) : 0
    readonly property var current: found[Math.min(at, found.length - 1)] ?? null

    // Looking through what you've copied. Typing narrows it down.
    property bool clipping: false
    readonly property var clips: clipping ? Clips.search(query) : []
    readonly property var clip: clips[Math.min(at, clips.length - 1)] ?? null
    // The first one on show
    property int clipFrom: 0
    readonly property var clipSlots: {
        const where = {};
        let row = 0;
        for (let i = clipFrom; i < clips.length; i++) {
            const tall = clips[i].kind === "picture" ? 2 : 1;
            if (row + tall > 7)
                break;
            where[clips[i].id] = [row, tall];
            row += tall;
        }
        if (Prefs.low)
            Object.values(where).forEach(slot => slot[0] += 7 - row);
        return where;
    }
    function look(): void {
        input.text = "";
        at = 0;
        clipFrom = 0;
        clipping = true;
        Clips.refresh();
    }
    function step(by: int): void {
        at = Math.max(0, Math.min(clips.length - 1, at + by));
        if (at < clipFrom)
            clipFrom = at;
        while (clip && !clipSlots[clip.id] && clipFrom < at)
            clipFrom++;
    }
    function take(item: var): void {
        if (!item)
            return;
        close();
        Clips.copy(item);
    }

    // Choosing a wallpaper. It changes as you go, so this remembers which one to put back.
    property bool picking: false
    property string before: ""
    property string colorsBefore: ""
    property string paperBefore: ""
    // Pictures open in a wave, but ones that turn up later come straight in
    property bool browsed: false
    // The one that's up is wide, and the rest share what's left of ten steps
    readonly property int beside: Math.min(Wallpapers.files.length, 5) - 1
    readonly property int sliver: beside <= 2 ? 2 : 1
    readonly property int wide: 10 - sliver * beside
    readonly property int firstPicture: Math.max(0, Math.min(Wallpapers.files.length - 1 - beside, Wallpapers.at - Math.ceil(beside / 2)))
    function pictureSlot(index: int): var {
        const place = index - firstPicture;
        if (!picking || place < 0 || place > beside)
            return null;
        const up = Wallpapers.at - firstPicture;
        return [place * sliver + (place > up ? wide - sliver : 0), place === up ? wide : sliver];
    }

    function pick(): void {
        if (Wallpapers.files.length === 0)
            return;
        before = Wallpapers.picture;
        colorsBefore = Hues.way;
        paperBefore = Prefs.paper;
        browsed = false;
        picking = true;
    }
    function browse(by: int): void {
        browsed = true;
        Wallpapers.step(by);
    }
    function putBack(): void {
        Wallpapers.use(before);
        Prefs.put({ paper: paperBefore });
        Hues.use(colorsBefore);
        close();
    }

    // Changing how the bar looks. It changes as you go, like the wallpaper.
    property bool tuning: false
    property var prefsBefore: null
    property int row: 0
    // Only for rows of things to do, or to turn on and off. The others are always on the one in use.
    property int column: 0
    // The page you're on. `leaf` catches up once the old one's folded away.
    property string tab: Prefs.pages[0]
    property string leaf: tab
    readonly property bool leafing: tab !== leaf
    readonly property var rows: Prefs.rows.filter(one => one.page === leaf)
    readonly property var options: rows[row]?.options ?? []
    readonly property int marked: {
        const key = rows[row]?.key ?? "";
        return key === "" || key === "hidden" ? Math.min(column, options.length - 1) : options.findIndex(option => Prefs.on(key, option[0]));
    }
    function tune(to: string): void {
        prefsBefore = Prefs.all();
        before = Wallpapers.picture;
        colorsBefore = Hues.way;
        row = 0;
        column = 0;
        tab = to;
        leaf = to;
        looksFrom = 0;
        chosen = -1;
        input.text = "";
        tuning = true;
    }
    function turnTo(page: string): void {
        if (page === tab)
            return;
        naming = false;
        tab = page;
        leaving.restart();
    }
    Timer {
        id: leaving
        interval: Theme.closeTime + 7 * Theme.closeStep + 20
        onTriggered: {
            root.row = 0;
            root.column = 0;
            root.leaf = root.tab;
        }
    }
    function changeRow(by: int): void {
        if (leaf === "Saved") {
            // Puts them on as you go, like the wallpapers
            const to = Math.max(0, Math.min(Looks.list.length - 1, chosen + by));
            if (to !== chosen && Looks.list.length > 0)
                wearLook(to);
            looksFrom = Math.max(0, chosen - 3, Math.min(looksFrom, chosen));
            return;
        }
        row = (row + by + rows.length) % rows.length;
        column = 0;
    }

    // Saved looks, four at a time. The one you've put on, or -1.
    property int chosen: -1
    property int looksFrom: 0
    readonly property int looksShown: Math.min(4, Looks.list.length)
    // Typing what to call the one you're keeping
    property bool naming: false
    onNamingChanged: if (tuning) input.text = ""
    function keepLook(): void {
        Looks.keep(input.text);
        naming = false;
        chosen = 0;
        looksFrom = 0;
    }
    function dropLook(at: int): void {
        Looks.drop(at);
        chosen = -1;
        looksFrom = Math.max(0, Math.min(looksFrom, Looks.list.length - 4));
    }
    function wearLook(at: int): void {
        chosen = at;
        const look = Looks.list[at];
        if (look)
            Looks.wear(look.code, look.path);
    }
    // Says so for a moment
    property bool copied: false
    function copyLook(): void {
        Quickshell.clipboardText = Looks.code;
        copied = true;
        copying.restart();
    }
    Timer {
        id: copying
        interval: 1600
        onTriggered: root.copied = false
    }
    function changeColumn(by: int): void {
        const to = Math.max(0, Math.min(options.length - 1, marked + by));
        const key = rows[row]?.key ?? "";
        if (key === "" || key === "hidden")
            column = to;
        else if (to !== marked)
            Prefs.choose(key, options[to][0]);
    }
    function untune(): void {
        if (Wallpapers.picture !== before)
            Wallpapers.use(before);
        Hues.use(colorsBefore);
        Prefs.put(prefsBefore);
        close();
    }

    key: "menu"
    width: Theme.tile
    steps: 13
    spanWidth: 472
    // Where the two keys along the bottom go
    readonly property int foot: leaf === "Saved" ? 144 + Math.max(1, looksShown) * 96 + 48 : 144 + rows.length * 48
    spanHeight: tuning ? foot + Theme.tile : 424

    onQueryChanged: {
        at = 0;
        page = 0;
        armed = "";
        clipFrom = 0;
        // Once you've typed, moving the mouse away won't close it
        if (open && query !== "") {
            summoned = true;
            gate.pinned = true;
        }
    }
    onAtChanged: armed = ""

    // Being used from the keyboard, so it stays until you're done with it
    property bool summoned: false
    function toggle(): void {
        if (open && gate.pinned) {
            close();
            return;
        }
        summoned = true;
        gate.show(key);
    }
    function close(): void {
        gate.shut();
    }
    onOpenChanged: {
        if (open) {
            picking = false;
            clipping = false;
            tuning = false;
            naming = false;
            input.forceActiveFocus();
            if (Launch.wants === "clips")
                look();
            else if (Launch.wants === "settings")
                tune("Look");
            else if (Launch.wants === "looks")
                tune("Saved");
            Launch.wants = "";
            return;
        }
        summoned = false;
        gate.pinned = false;
        clearing.restart();
    }
    // Wait for it to fold up before putting everything back
    Timer {
        id: clearing
        interval: 260 * Theme.pace
        onTriggered: {
            if (root.open)
                return;
            picking = false;
            clipping = false;
            tuning = false;
            naming = false;
            input.text = "";
            root.page = 0;
            root.at = 0;
        }
    }
    onClicked: open ? close() : toggle()

    function run(item: var): void {
        if (!item)
            return;
        if (item.opens === "wallpapers") {
            pick();
            return;
        }
        if (item.opens === "clips") {
            look();
            return;
        }
        if (item.opens === "settings" || item.opens === "looks") {
            tune(item.opens === "looks" ? "Saved" : "Look");
            return;
        }
        // On right away, with Escape to go back to yours
        if (item.opens?.startsWith("look:")) {
            tune("Saved");
            Looks.wear(item.opens.slice(5), "");
            return;
        }
        if (item.confirm && armed !== item.key) {
            armed = item.key;
            return;
        }
        close();
        Launch.run(item);
    }

    function turn(by: int): void {
        if (searching || clipping || page + by < 0 || page + by >= pages)
            return;
        page += by;
        at = 0;
    }

    // The nearest tile that way, preferring ones that line up
    function move(dx: int, dy: int): void {
        const from = places[Math.min(at, found.length - 1)];
        if (!from)
            return;
        let best = -1;
        let least = Infinity;
        for (let i = 0; i < found.length; i++) {
            const to = places[i];
            const along = dx !== 0 ? (dx > 0 ? to[0] - (from[0] + from[2]) : from[0] - (to[0] + to[2])) : (dy > 0 ? to[1] - (from[1] + from[3]) : from[1] - (to[1] + to[3]));
            if (along < 0)
                continue;
            const a = dx !== 0 ? 1 : 0;
            const apart = Math.max(0, to[a] - (from[a] + from[a + 2]) + 1, from[a] - (to[a] + to[a + 2]) + 1);
            const cost = along * 4 + apart * 6 + Math.abs(to[a] - from[a]) * 0.1;
            if (cost < least) {
                least = cost;
                best = i;
            }
        }
        if (best >= 0)
            at = best;
        else if (dy !== 0)
            turn(dy);
    }

    face: Item {
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: Theme.stroke
            border.color: Theme.violet
        }
        Rectangle {
            width: parent.width
            height: root.open ? parent.height : 0
            color: Theme.violet
            Behavior on height { NumberAnimation { duration: 120 * Theme.pace; easing.type: Easing.OutQuad } }
        }
        Icon {
            anchors.centerIn: parent
            name: "menu"
            color: root.open ? Theme.ink : Theme.paper
        }
    }

    Block {
        section: root
        hinge: "stretch"
        y: Theme.tile
        width: Theme.tile
        height: 48

        Rectangle {
            anchors.fill: parent
            color: Theme.violet
        }
        Icon {
            x: 10
            y: Prefs.low ? 10 : 18
            name: "find"
            color: Theme.ink
        }
    }
    Block {
        section: root
        hinge: "left"
        step: 1
        x: 48
        y: 48
        width: 424
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        TextInput {
            id: input
            x: 14
            width: parent.width - 28 - hint.width - 12
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.paper
            selectionColor: Theme.violet
            selectedTextColor: Theme.ink
            font.family: Theme.font
            font.pixelSize: 18
            font.weight: 600
            font.variableAxes: Theme.variableFont ? ({ wght: 600 }) : ({})
            clip: true
            readOnly: root.picking || root.tuning && !root.naming
            maximumLength: root.naming ? 24 : 32767
            // Still there underneath, so the tile you pressed can fold away as it was
            opacity: root.picking || root.tuning && !root.naming ? 0 : 1
            onTextChanged: root.query = text

            Keys.onPressed: event => {
                event.accepted = true;
                if (root.picking) {
                    switch (event.key) {
                    case Qt.Key_Left:
                        root.browse(-1);
                        break;
                    case Qt.Key_Right:
                        root.browse(1);
                        break;
                    case Qt.Key_Up:
                        Hues.step(-1);
                        break;
                    case Qt.Key_Down:
                        Hues.step(1);
                        break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        root.close();
                        break;
                    case Qt.Key_Escape:
                        root.putBack();
                        break;
                    default:
                        event.accepted = false;
                    }
                    return;
                }
                if (root.naming) {
                    switch (event.key) {
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        root.keepLook();
                        break;
                    case Qt.Key_Escape:
                        root.naming = false;
                        break;
                    default:
                        event.accepted = false;
                    }
                    return;
                }
                if (root.tuning) {
                    const at = Prefs.pages.indexOf(root.tab);
                    switch (event.key) {
                    case Qt.Key_Tab:
                        root.turnTo(Prefs.pages[(at + 1) % Prefs.pages.length]);
                        break;
                    case Qt.Key_Backtab:
                        root.turnTo(Prefs.pages[(at + Prefs.pages.length - 1) % Prefs.pages.length]);
                        break;
                    case Qt.Key_Up:
                        root.changeRow(-1);
                        break;
                    case Qt.Key_Down:
                        root.changeRow(1);
                        break;
                    case Qt.Key_Left:
                        root.changeColumn(-1);
                        break;
                    case Qt.Key_Right:
                        root.changeColumn(1);
                        break;
                    case Qt.Key_Space:
                        if (root.leaf !== "Saved")
                            Prefs.choose(root.rows[root.row].key, root.options[root.marked][0]);
                        break;
                    case Qt.Key_Delete:
                        if (root.leaf === "Saved" && root.chosen >= 0)
                            root.dropLook(root.chosen);
                        break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        // Surprise and reset are things to do, so Enter does them
                        if (root.rows[root.row]?.key === "")
                            Prefs.choose("", root.options[root.marked][0]);
                        else
                            root.close();
                        break;
                    case Qt.Key_Escape:
                        root.untune();
                        break;
                    default:
                        event.accepted = false;
                    }
                    return;
                }
                if (root.clipping) {
                    switch (event.key) {
                    case Qt.Key_Up:
                        root.step(-1);
                        break;
                    case Qt.Key_Down:
                        root.step(1);
                        break;
                    case Qt.Key_PageUp:
                        root.step(-6);
                        break;
                    case Qt.Key_PageDown:
                        root.step(6);
                        break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        root.take(root.clip);
                        break;
                    case Qt.Key_Delete:
                        if (root.clip) {
                            Clips.remove(root.clip);
                            root.step(0);
                        }
                        break;
                    case Qt.Key_Escape:
                        // Back a step at a time
                        if (text !== "")
                            text = "";
                        else
                            root.clipping = false;
                        break;
                    default:
                        event.accepted = false;
                    }
                    return;
                }
                switch (event.key) {
                case Qt.Key_Left:
                    root.move(-1, 0);
                    break;
                case Qt.Key_Right:
                    root.move(1, 0);
                    break;
                case Qt.Key_Up:
                    root.move(0, -1);
                    break;
                case Qt.Key_Down:
                    root.move(0, 1);
                    break;
                case Qt.Key_PageUp:
                    root.turn(-1);
                    break;
                case Qt.Key_PageDown:
                    root.turn(1);
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    root.run(root.current);
                    break;
                case Qt.Key_Escape:
                    if (text !== "")
                        text = "";
                    else
                        root.close();
                    break;
                default:
                    event.accepted = false;
                }
            }
        }
        Label {
            x: 14
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            visible: input.text === "" || root.picking || root.tuning && !root.naming
            opacity: root.picking || root.tuning && !root.naming ? 1 : 0.7
            text: root.naming ? "What do you want to call it?" : root.tuning ? "Settings" : root.picking ? Wallpapers.title(Wallpapers.picture) : root.clipping ? "Search what you've copied" : "Type to search, or ! for commands"
            width: parent.width - 28 - hint.width - 12
            elide: Text.ElideRight
        }
        // Names the tiles too small to have room for one
        Label {
            id: hint
            anchors.right: parent.right
            anchors.rightMargin: 14
            width: Math.min(implicitWidth, 200)
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: root.naming ? "Enter to save" : root.tuning ? (root.leaf === "Saved" ? Looks.code : root.rows[root.row]?.key === "hidden" ? "Space to turn on or off" : "Tab for more") : root.picking ? `${Wallpapers.at + 1} of ${Wallpapers.files.length}` : root.clipping ? (!Clips.there ? "Needs cliphist" : root.clips.length === 0 ? (root.searching ? "Nothing found" : "Nothing yet") : `${Math.min(root.at, root.clips.length - 1) + 1} of ${root.clips.length}`) : root.searching ? (root.found.length === 0 ? "Nothing found" : "") : root.current?.name ?? ""
            font.pixelSize: 15
            elide: Text.ElideRight
        }
    }

    Item {
        y: Prefs.low ? Theme.tile - height : 0
        width: root.spanWidth
        height: root.spanHeight

        WheelHandler {
            property real turned: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                turned += event.angleDelta.y;
                if (Math.abs(turned) >= 120) {
                    if (root.tuning)
                        root.changeRow(turned > 0 ? -1 : 1);
                    else if (root.picking)
                        root.browse(turned > 0 ? -1 : 1);
                    else if (root.clipping)
                        root.step(turned > 0 ? -1 : 1);
                    else
                        root.turn(turned > 0 ? -1 : 1);
                    turned = 0;
                }
            }
        }
    }
    // At the bottom, the search stays next to the bar and all this goes above it, the right way up
    Item {
        readonly property bool upright: true
        width: root.spanWidth
        height: root.spanHeight

        Repeater {
            model: Launch.everything

            Tile {}
        }
        // The answer to a sum, or a shell command
        Tile {
            modelData: root.special ?? { key: "special", name: "", icon: "", glyph: "calculator", hue: "yellow", verb: "" }
        }

        // By id, so the rest slide up when one goes instead of all being remade
        Repeater {
            model: ScriptModel {
                values: root.clipping || clearing.running ? Clips.items.map(item => item.id) : []
            }

            ClipTile {
                id: copied
                required property int index
                required property string modelData

                // Keeps hold of it while it folds away
                property var kept: null
                readonly property var now: Clips.items.find(item => item.id === modelData) ?? null
                onNowChanged: if (now) kept = now
                Component.onCompleted: kept = now

                item: kept
                section: root
                step: 2 + Math.min(7, Math.max(0, index - root.clipFrom))
                over: 48
                slot: root.clipSlots[modelData] ?? null
                selected: slot !== null && root.clip?.id === modelData
                onPressed: root.take(kept)
                onPointed: root.at = root.clips.indexOf(now)
            }
        }

        Repeater {
            model: Wallpapers.files

            PictureTile {
                required property int index
                required property string modelData

                path: modelData
                section: root
                step: root.browsed ? 0 : 2 + Math.max(0, index - root.firstPicture)
                over: 48
                slot: root.pictureSlot(index)
                selected: index === Wallpapers.at
                widest: root.wide * 48 - 8
                onPressed: {
                    root.browsed = true;
                    Wallpapers.use(modelData);
                }
            }
        }
        // Which colours to use. Up and down move between them.
        Repeater {
            model: Hues.ways

            Block {
                id: choice
                required property int index
                required property string modelData
                readonly property var six: Hues.colors(modelData)

                section: root
                held: !root.picking
                hinge: "left"
                step: 5 + index
                over: 48
                x: index * 160
                y: 288
                width: 152
                height: 88

                Rectangle {
                    anchors.fill: parent
                    color: Theme.smoke
                }
                Label {
                    x: 12
                    height: 48
                    verticalAlignment: Text.AlignVCenter
                    text: ({ yours: "Yours", distinct: "Distinct", close: "Close" })[choice.modelData]
                }
                Repeater {
                    model: Hues.names
                    Rectangle {
                        required property int index
                        required property string modelData
                        readonly property real start: Math.round(index * choice.width / 6)
                        x: start
                        y: 48
                        width: Math.round((index + 1) * choice.width / 6) - start
                        height: Theme.tile
                        color: choice.six[modelData]
                        Behavior on color { ColorAnimation { duration: 300 * Theme.pace } }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    visible: Hues.way === choice.modelData
                    color: "transparent"
                    border.width: Theme.stroke
                    border.color: Theme.paper
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hues.use(choice.modelData)
                }
            }
        }
        // Settings: pages along the top, then a row for each, with what it could be alongside
        Repeater {
            model: Prefs.pages

            Block {
                id: page
                required property int index
                required property string modelData
                readonly property bool on: root.tab === modelData
                // Stays put while you turn between pages
                upright: false

                section: root
                held: !root.tuning
                hinge: "left"
                step: index
                x: index * 120
                y: 96
                width: 112
                height: Theme.tile

                Rectangle {
                    anchors.fill: parent
                    color: page.on ? Theme.violet : onto.containsMouse ? Theme.lift : Theme.smoke
                    Behavior on color { ColorAnimation { duration: 140 * Theme.pace } }
                }
                Label {
                    anchors.centerIn: parent
                    text: page.modelData
                    color: page.on ? Theme.ink : Theme.paper
                    font.pixelSize: 16
                }
                MouseArea {
                    id: onto
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.turnTo(page.modelData)
                }
            }
        }
        Repeater {
            model: Prefs.rows

            Item {
                id: setting
                required property int index
                required property var modelData
                // Its place on its own page
                readonly property int place: index - Prefs.rows.findIndex(one => one.page === modelData.page)
                readonly property bool away: !root.tuning || root.leafing || root.leaf !== modelData.page
                readonly property bool current: root.row === place
                readonly property bool upright: true
                y: 144 + place * 48

                Block {
                    section: root
                    held: setting.away
                    hinge: "left"
                    step: setting.place
                    over: 96
                    width: 136
                    height: Theme.tile

                    Rectangle {
                        anchors.fill: parent
                        color: setting.current ? Theme.paper : Theme.smoke
                    }
                    Label {
                        x: 12
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        text: setting.modelData.name
                        color: setting.current ? Theme.reverse : Theme.paper
                        font.pixelSize: 16
                    }
                }
                Repeater {
                    model: setting.modelData.options

                    Block {
                        id: option
                        required property int index
                        required property var modelData
                        readonly property int many: setting.modelData.options.length
                        readonly property bool on: Prefs.on(setting.modelData.key, modelData[0])

                        section: root
                        held: setting.away
                        hinge: "left"
                        step: setting.place + 1 + index
                        over: 96
                        width: (328 - (many - 1) * Theme.gap) / many
                        x: 144 + index * (width + Theme.gap)
                        height: Theme.tile

                        Rectangle {
                            anchors.fill: parent
                            color: option.on ? Theme.violet : over.containsMouse ? Theme.lift : Theme.smoke
                            Behavior on color { ColorAnimation { duration: 140 * Theme.pace } }
                        }
                        Label {
                            anchors.centerIn: parent
                            text: option.modelData[1]
                            color: option.on ? Theme.ink : Theme.paper
                            font.pixelSize: 16
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: option.modelData.length > 2
                            name: option.modelData[2] ?? ""
                            color: option.on ? Theme.ink : Theme.paper
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: setting.current && root.marked === option.index
                            color: "transparent"
                            border.width: Theme.stroke
                            border.color: Theme.paper
                        }
                        MouseArea {
                            id: over
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.row = setting.place;
                                root.column = option.index;
                                Prefs.choose(setting.modelData.key, option.modelData[0]);
                            }
                        }
                    }
                }
            }
        }
        // Looks you've saved
        Repeater {
            model: 4

            Block {
                id: kept
                required property int index
                readonly property int at: root.looksFrom + index
                readonly property var look: Looks.list[at] ?? null
                // Says so if there aren't any
                readonly property bool none: index === 0 && Looks.list.length === 0

                section: root
                held: !root.tuning || root.leafing || root.leaf !== "Saved" || (!look && !none)
                hinge: "left"
                step: index
                y: 144 + index * 96
                over: 96
                width: 472
                height: 88

                Rectangle {
                    anchors.fill: parent
                    color: kept.look && over.containsMouse ? Theme.lift : Theme.smoke
                    Behavior on color { ColorAnimation { duration: 140 * Theme.pace } }
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    enabled: kept.look !== null
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.wearLook(kept.at)
                }
                Label {
                    x: 14
                    y: kept.none ? 14 : 10
                    text: kept.none ? "Nothing saved yet" : kept.look?.name ?? ""
                    font.pixelSize: 20
                    weight: 700
                }
                Label {
                    x: 14
                    y: 50
                    width: colours.x - x - 12
                    text: kept.none ? "Save how it looks now, or paste someone's code in the launcher" : kept.look?.code ?? ""
                    font.pixelSize: 15
                    opacity: 0.75
                    elide: Text.ElideRight
                }
                Row {
                    id: colours
                    visible: kept.look !== null
                    x: kept.none ? parent.width : parent.width - width - 14
                    y: 48
                    spacing: 4
                    Repeater {
                        model: kept.look?.six ?? []
                        Rectangle {
                            required property string modelData
                            width: 24
                            height: 24
                            color: modelData
                        }
                    }
                }
                Icon {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    y: 12
                    visible: kept.look !== null && (over.containsMouse || bin.containsMouse)
                    name: "clear"
                    opacity: bin.containsMouse ? 1 : 0.6
                    MouseArea {
                        id: bin
                        anchors.fill: parent
                        anchors.margins: -8
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.dropLook(kept.at)
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    visible: kept.look !== null && root.chosen === kept.at
                    color: "transparent"
                    border.width: Theme.stroke
                    border.color: Theme.paper
                }
            }
        }
        Key {
            held: !root.tuning || root.leafing || root.leaf !== "Saved"
            step: 4
            y: root.foot - 48
            width: 232
            ink: Theme.paper
            edged: true
            glyph: "plus"
            name: root.naming ? Prefs.low ? "Name it below" : "Name it up top" : "Save this look"
            onPressed: root.naming = !root.naming
        }
        Key {
            held: !root.tuning || root.leafing || root.leaf !== "Saved"
            step: 5
            x: 240
            y: root.foot - 48
            width: 232
            ink: Theme.paper
            edged: true
            glyph: "clips"
            name: root.copied ? "Copied" : "Copy its code"
            onPressed: root.copyLook()
        }
        Key {
            held: !root.tuning || root.leafing
            step: 8
            y: root.foot
            width: 232
            color: Theme.green
            name: "Enter"
            does: "Keep it"
            onPressed: root.close()
        }
        Key {
            held: !root.tuning || root.leafing
            step: 9
            x: 240
            y: root.foot
            width: 232
            ink: Theme.paper
            name: "Esc"
            does: "Put it back"
            onPressed: root.untune()
        }

        Key {
            step: 7
            width: Theme.tile
            color: Theme.violet
            glyph: "previous"
            onPressed: root.browse(-1)
        }
        Key {
            step: 8
            x: 48
            width: Theme.tile
            color: Theme.violet
            glyph: "next"
            onPressed: root.browse(1)
        }
        Key {
            step: 9
            x: 96
            width: 184
            color: Theme.green
            name: "Enter"
            does: "Keep it"
            onPressed: root.close()
        }
        Key {
            step: 10
            x: 288
            width: 184
            ink: Theme.paper
            name: "Esc"
            does: "Put it back"
            onPressed: root.putBack()
        }
    }

    // Along the bottom of the wallpaper switcher. Shows a key, and works as a button too.
    component Key: Block {
        id: button
        property color color: Theme.smoke
        property color ink: Theme.ink
        property string glyph: ""
        property string name: ""
        property string does: ""
        property bool edged: false
        signal pressed

        section: root
        held: !root.picking
        hinge: "left"
        y: 384
        over: root.tuning ? 96 : 48
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: button.color
        }
        Rectangle {
            anchors.fill: parent
            visible: button.edged
            color: "transparent"
            border.width: Theme.stroke
            border.color: Theme.idle
        }
        // On its own in the middle, or in front of what it says
        Icon {
            x: button.name === "" ? (parent.width - width) / 2 : 12
            y: (parent.height - height) / 2
            visible: button.glyph !== ""
            name: button.glyph
            color: button.ink
        }
        Row {
            x: button.glyph !== "" ? 42 : 12
            height: parent.height
            spacing: 10
            Label {
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: button.name
                color: button.ink
                font.pixelSize: 16
                weight: 700
            }
            Label {
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: button.does
                color: button.ink
                font.pixelSize: 16
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: button.pressed()
        }
    }

    component Tile: AppTile {
        id: tile
        required property var modelData
        readonly property int place: root.slots[modelData.key] ?? -1

        item: modelData
        section: root
        step: root.searching || root.page > 0 ? 0 : 2 + Math.min(8, Math.floor((last[0] + (Prefs.low ? 6 - last[1] : last[1]) * 2) / 2))
        over: 48
        slot: {
            const at = root.places[place];
            return place < 0 ? null : !at || root.spare === 0 ? at : [at[0], at[1] + root.spare, at[2], at[3]];
        }
        selected: place >= 0 && place === Math.min(root.at, root.found.length - 1)
        armed: root.armed === modelData.key
        searching: root.searching
        onPressed: {
            root.at = place;
            root.run(modelData);
        }
        onPointed: if (place >= 0) root.at = place
    }
}
