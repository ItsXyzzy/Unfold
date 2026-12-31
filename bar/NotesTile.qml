import Quickshell
import QtQuick
import qs.core
import qs.parts
import qs.services

// Your notes, on a wall. A few words get big letters, a list gets boxes to tick.
// Click one and it takes over the wall, so you can write in it.
Section {
    id: root

    key: "notes"
    width: Theme.tile
    steps: 9
    spill: "shift"
    spanWidth: 472
    spanHeight: deepest

    // ---- The wall: three across, five down

    readonly property int most: 5
    // Which note each page starts with
    property var starts: [0]
    readonly property var dealt: deal(starts[starts.length - 1])
    readonly property bool turned: starts.length > 1
    readonly property int rows: Math.max(1, dealt.rows)

    // The shapes a note could be, best first
    function shapes(note: var, first: bool, turn: int): var {
        const length = note.title.length;
        if (note.ticks.length > 1)
            return first ? [[2, 3], [2, 2], [1, 2]] : [[2, 2], [1, 2]];
        if (note.ticks.length === 1)
            return [[1, 2], [2, 1]];
        if (note.link)
            return [[1, 1]];
        if (note.words !== "")
            return note.words.length > 90 ? [[2, 2], [1, 2]] : first ? [[2, 2], [1, 2]] : [[1, 2], [2, 1]];
        if (first)
            return [[2, 2], [2, 1]];
        return length <= 9 ? [[1, 1], [1, 2]] : length > 45 ? [[2, 1], [1, 2], [2, 2]] : turn % 2 ? [[1, 2], [2, 1]] : [[2, 1], [1, 2]];
    }
    function deal(from: int): var {
        const notes = Notes.list.slice(from);
        const paged = lay(notes, from > 0);
        // If they don't all fit, leave the corner free for the way to the rest
        return paged.left === 0 ? paged : lay(notes, true);
    }
    // Goes along each row, and gives the first gap to the next note
    function lay(notes: var, corner: bool): var {
        const taken = Array(most * 3).fill(false);
        const slots = {};
        let next = 0;
        const free = (x, y, w, h) => {
            if (x + w > 3 || y + h > most)
                return false;
            for (let row = y; row < y + h; row++)
                for (let column = x; column < x + w; column++)
                    if (taken[row * 3 + column] || corner && row === most - 1 && column === 2)
                        return false;
            return true;
        };
        const take = ([x, y, w, h]) => {
            for (let row = y; row < y + h; row++)
                for (let column = x; column < x + w; column++)
                    taken[row * 3 + column] = true;
        };
        const placed = [];
        for (let cell = 0; cell < most * 3 && next < notes.length; cell++) {
            const [x, y] = [cell % 3, Math.floor(cell / 3)];
            if (!free(x, y, 1, 1))
                continue;
            const shape = [...shapes(notes[next], next === 0, next), [1, 1]].find(([w, h]) => free(x, y, w, h));
            const slot = [x, y, ...shape];
            take(slot);
            placed.push(slot);
            slots[notes[next].key] = slot;
            next++;
        }
        // Whatever's beside a gap grows into it
        let rows = corner ? most : placed.reduce((deep, slot) => Math.max(deep, slot[1] + slot[3]), 0);
        for (const slot of placed) {
            while (free(slot[0] + slot[2], slot[1], 1, slot[3])) {
                slot[2]++;
                take(slot);
            }
            while (slot[1] + slot[3] < rows && free(slot[0], slot[1] + slot[3], slot[2], 1)) {
                slot[3]++;
                take(slot);
            }
        }
        return { slots, rows, left: notes.length - next, next, corner };
    }

    // Pages fold away before the next one folds in
    property bool turning: false
    property var turnTo: [0]
    function turn(to: var): void {
        if (turning || editing !== "")
            return;
        turnTo = to;
        turning = true;
        turner.restart();
    }
    Timer {
        id: turner
        interval: Theme.closeTime + root.steps * Theme.closeStep + 20
        onTriggered: {
            root.starts = root.turnTo;
            root.turning = false;
        }
    }
    function further(): void {
        if (dealt.left > 0)
            turn([...starts, starts[starts.length - 1] + dealt.next]);
    }
    function nearer(): void {
        if (turned)
            turn(starts.slice(0, -1));
    }

    // Never shrinks while it's open, so it can't close under the mouse
    readonly property int depth: 96 + (editing !== "" ? most : rows) * 80 - 8
    property int deepest: depth
    onDepthChanged: {
        if (!open)
            return; // it might still be folding away, so that waits until it's next opened
        deepest = Math.max(deepest, depth);
        gliding = true;
        drop = Prefs.low ? deepest - depth : 0;
    }
    // With the bar at the bottom, that would leave a gap under the notes, so they come down to fill it
    property real drop: 0
    property bool gliding: false
    Behavior on drop {
        enabled: root.gliding
        NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic }
    }

    // ---- Typing

    // The note you're in: its key, "new" for one that isn't saved yet, or nothing
    property string editing: ""
    property bool writing: false
    property bool summoned: false
    readonly property bool typing: writing || editing !== "" || summoned
    onTypingChanged: {
        if (typing)
            gate.pinned = true;
        else if (gate.open === key)
            gate.pinned = false;
    }

    function summon(): void {
        if (open && summoned) {
            gate.shut();
            return;
        }
        summoned = true;
        gate.show(key);
        write();
    }
    function write(): void {
        writing = true;
        Qt.callLater(() => entry.forceActiveFocus());
    }
    property color paper: Theme.yellow
    property var before: null
    property string tail
    // What goes before the title in the file, or null if it's only in the file's name
    property var mark: ""
    function edit(key: string): void {
        const note = Notes.find(key);
        if (note?.big) {
            Notes.openFile(note);
            gate.shut();
            return;
        }
        Notes.held = key;
        before = note;
        mark = note ? note.mark : "";
        paper = note ? Notes.paint(key) : Theme.yellow;
        heading.text = note ? note.title : entry.text.trim();
        heading.readOnly = mark === null;
        // Files tend to end with an empty line. It's put back when it's saved.
        tail = /\n*$/.exec(note?.body ?? "")[0];
        body.text = note ? boxed(note.body.slice(0, note.body.length - tail.length)) : "";
        entry.text = "";
        sure = false;
        changed = note === null && heading.text !== "";
        editing = note ? key : "new";
        Qt.callLater(focusPage);
    }
    function focusPage(): void {
        if (before === null && heading.text === "") {
            heading.forceActiveFocus();
        } else {
            body.forceActiveFocus();
            body.cursorPosition = body.length;
        }
    }

    // Boxes to tick look like boxes while you're typing, and like Markdown in the file
    function boxed(text: string): string {
        return text.replace(/^- \[ \] /gm, "☐ ").replace(/^- \[x\] /gm, "☑ ");
    }
    function unboxed(text: string): string {
        return text.replace(/^☐ ?/gm, "- [ ] ").replace(/^☑ ?/gm, "- [x] ");
    }

    property bool changed: false
    function keep(): void {
        saving.stop();
        if (!changed || editing === "")
            return;
        changed = false;
        const under = unboxed(body.text) + tail;
        // Files keep their names, so a new title needs marking as one
        const file = Notes.find(editing)?.file ?? "";
        if (mark === "" && file !== "" && heading.text.trim() !== "" && !Notes.matches(heading.text, file))
            mark = "# ";
        const text = mark === null || mark + heading.text === "" ? under : mark + heading.text + (under !== "" ? "\n" + under : "");
        // Emptying a note doesn't wipe it. There's a button for that.
        if (text.trim() === "")
            return;
        if (editing === "new") {
            const key = Notes.add(text);
            Notes.held = key;
            before = Notes.find(key);
            paper = Notes.paint(key);
            editing = key;
        } else {
            Notes.put(editing, text);
        }
    }
    Timer {
        id: saving
        interval: 800
        // The file's named after the first line, so a new one waits until you've finished that
        onTriggered: {
            if (root.editing === "new" && (heading.activeFocus || heading.text === "" && !body.text.includes("\n")))
                return;
            root.keep();
        }
    }
    function touch(): void {
        if (editing === "")
            return;
        changed = true;
        saving.restart();
    }
    function finish(): void {
        keep();
        Notes.held = "";
        editing = "";
        writing = false;
        if (summoned)
            write();
    }

    // Asks again before it does it
    property bool sure: false
    Timer {
        interval: 3000
        running: root.sure
        onTriggered: root.sure = false
    }
    function discard(): void {
        if (editing !== "new" && !sure) {
            sure = true;
            return;
        }
        saving.stop();
        changed = false;
        const key = editing;
        finish();
        if (key !== "new")
            Notes.bin(key);
    }

    onOpenChanged: {
        if (open) {
            gliding = false;
            drop = 0;
            deepest = depth;
            Notes.refresh();
        } else {
            summoned = false;
            finish();
            writing = false;
            entry.text = "";
            turner.stop();
            turning = false;
            starts = [0];
        }
    }
    // If there are fewer than there were, this page might not exist any more
    readonly property int howMany: Notes.list.length
    onHowManyChanged: if (starts[starts.length - 1] >= howMany && turned) starts = [0]

    // The tile goes straight to typing
    onClicked: write()

    face: SwitchFace {
        section: root
        icon: "pencil"
        color: Theme.yellow
        on: Notes.list.length > 0
    }

    // Under the notes, so scrolling works anywhere over them
    Item {
        y: Prefs.low ? Theme.tile - root.spanHeight : Theme.tile
        width: root.spanWidth
        height: root.spanHeight - Theme.tile

        WheelHandler {
            enabled: root.editing === ""
            onWheel: wheel => {
                const by = wheel.angleDelta.y;
                if (Math.abs(by) < 40)
                    return;
                if (by < 0)
                    root.further();
                else
                    root.nearer();
            }
        }
    }

    // ---- Next to the bar: somewhere to type, or the buttons for the note you're in

    Block {
        section: root
        step: 0
        held: root.editing !== ""
        y: 48
        width: 472
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            onClicked: root.write()
        }
        Rectangle {
            width: Theme.tile
            height: Theme.tile
            color: plus.containsMouse ? Theme.paper : Theme.orange
            Icon {
                anchors.centerIn: parent
                name: "plus"
                color: plus.containsMouse ? Theme.reverse : Theme.ink
            }
            // A whole page, starting with whatever you've typed
            MouseArea {
                id: plus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.edit("")
            }
        }
        Label {
            x: 52
            height: parent.height
            visible: entry.text === ""
            verticalAlignment: Text.AlignVCenter
            text: "Type a note"
            opacity: 0.7
        }
        TextInput {
            id: entry
            x: 52
            width: parent.width - x - 12
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.paper
            selectionColor: Theme.orange
            selectedTextColor: Theme.ink
            font.family: Theme.font
            font.pixelSize: 17
            font.weight: 600
            clip: true
            onVisibleChanged: if (visible && root.writing) forceActiveFocus()
            onActiveFocusChanged: if (activeFocus) root.writing = true
            onAccepted: {
                if (Notes.add(text) !== "")
                    root.starts = [0];
                text = "";
            }
            Keys.onEscapePressed: root.leave()
        }
    }
    function leave(): void {
        if (summoned) {
            gate.shut();
        } else {
            entry.text = "";
            writing = false;
        }
    }

    component Button: Block {
        id: button
        property string icon
        property string label
        property color color: Theme.yellow
        property bool lit: false
        signal pressed

        section: root
        held: root.editing === ""
        y: 48
        width: 152
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: button.lit ? button.color : aim.containsMouse ? Theme.lift : Theme.smoke
            Behavior on color { ColorAnimation { duration: 140 * Theme.pace } }
        }
        Row {
            anchors.centerIn: parent
            spacing: 10
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                size: 16
                name: button.icon
                color: button.lit ? Theme.ink : Theme.paper
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: button.label
                color: button.lit ? Theme.ink : Theme.paper
                font.pixelSize: 16
            }
        }
        MouseArea {
            id: aim
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.pressed()
        }
    }
    Button {
        step: 2
        icon: "ticks"
        label: "Tick boxes"
        onPressed: body.toggleBoxes()
    }
    Button {
        step: 3
        x: 160
        icon: "clear"
        label: root.editing === "new" ? "Never mind" : root.sure ? "Sure?" : "Bin it"
        color: Theme.red
        lit: root.sure
        onPressed: root.discard()
    }
    Button {
        step: 4
        x: 320
        icon: "done"
        label: "Done"
        lit: true
        color: root.paper
        onPressed: root.finish()
    }

    // ---- The wall, and the page that covers it. They read from the top, wherever the bar is.

    Item {
        readonly property bool upright: true
        y: root.drop
        width: root.spanWidth
        height: root.spanHeight

        Repeater {
            model: ScriptModel { values: Notes.keys }

            NoteTile {
                required property string modelData
                required property int index

                section: root
                note: Notes.find(modelData)
                slot: root.dealt.slots[modelData] ?? null
                color: Notes.worn[modelData] ? Notes.paint(modelData) : Theme.yellow
                held: !slot || root.turning || root.editing !== ""
                step: 1 + Math.min(7, Prefs.low ? root.most - last[1] + last[0] : last[1] + last[0])
                over: 48
                onChosen: note?.link ? root.follow(note.link.to) : root.edit(modelData)
                onAltered: root.edit(modelData)
            }
        }

        // The way to the rest
        Block {
            section: root
            held: !root.dealt.corner || root.turning || root.editing !== ""
            step: 6
            over: 48
            x: 320
            y: 96 + (root.most - 1) * 80
            width: 152
            height: 72

            Rectangle {
                anchors.fill: parent
                color: rest.containsMouse ? Theme.lift : Theme.smoke
            }
            Label {
                anchors.centerIn: parent
                text: root.dealt.left > 0 ? `+${root.dealt.left}` : "Back"
                font.pixelSize: root.dealt.left > 0 ? 38 : 24
                weight: 700
            }
            MouseArea {
                id: rest
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dealt.left > 0 ? root.further() : root.turn([0])
            }
        }

        Block {
            section: root
            held: Notes.list.length > 0 || root.editing !== ""
            step: 1
            over: 48
            y: 96
            width: 472
            height: 72
            Rectangle {
                anchors.fill: parent
                color: Theme.smoke
            }
            Label {
                anchors.centerIn: parent
                text: "Nothing yet. Type something and press Enter"
                opacity: 0.8
            }
        }

        Block {
            id: page
            section: root
            held: root.editing === ""
            step: 3
            over: 48
            y: 96
            width: 472
            height: root.most * 80 - 8

            Rectangle {
                anchors.fill: parent
                color: root.paper
                Behavior on color { enabled: page.visible; ColorAnimation { duration: 200 * Theme.pace } }
            }
            // Creases, from being folded
            Rectangle {
                width: Math.round(parent.width / 3)
                height: parent.height
                color: Qt.alpha(Theme.white, 0.12)
            }
            Rectangle {
                x: Math.round(parent.width * 2 / 3)
                width: parent.width - x
                height: parent.height
                color: Qt.alpha(Theme.ink, 0.05)
            }

            Label {
                x: 24
                y: 16
                height: 48
                visible: heading.text === ""
                verticalAlignment: Text.AlignVCenter
                text: "Title"
                color: Theme.ink
                opacity: 0.4
                font.pixelSize: 38
                weight: 700
            }
            TextMetrics {
                id: measure
                text: heading.text
                font.family: Theme.font
                font.pixelSize: 38
                font.weight: 700
            }
            // Long ones get smaller and wrap
            TextEdit {
                id: heading
                readonly property bool long: measure.advanceWidth > width - 8
                x: 24
                y: long ? 20 : 16
                width: parent.width - 48
                height: long ? Math.min(contentHeight, 144) : 48
                verticalAlignment: long ? TextEdit.AlignTop : TextEdit.AlignVCenter
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: Theme.ink
                selectionColor: Theme.ink
                selectedTextColor: root.paper
                font.family: Theme.font
                font.pixelSize: long ? 28 : 38
                font.weight: 700
                clip: true
                onTextChanged: {
                    // A title's one line in the file, so pasted ones are joined up
                    if (/[\r\n]/.test(text)) {
                        text = text.replace(/\s*[\r\n]+\s*/g, " ");
                        cursorPosition = length;
                    }
                    if (activeFocus)
                        root.touch();
                }
                Keys.onReturnPressed: body.forceActiveFocus()
                Keys.onEnterPressed: body.forceActiveFocus()
                Keys.onDownPressed: event => {
                    // Down through the title first, then into the note
                    if (cursorRectangle.y + cursorRectangle.height * 1.5 < contentHeight)
                        event.accepted = false;
                    else
                        body.forceActiveFocus();
                }
                Keys.onEscapePressed: root.finish()
            }

            Flickable {
                id: view
                x: 24
                y: heading.y + heading.height + 12
                width: parent.width - 48
                height: parent.height - y - 20
                contentWidth: width
                contentHeight: Math.max(height, body.contentHeight + 8)
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                // Keeps up with the cursor
                function follow(spot: rect): void {
                    if (contentY > spot.y)
                        contentY = spot.y;
                    else if (contentY + height < spot.y + spot.height)
                        contentY = spot.y + spot.height - height;
                }

                TextEdit {
                    id: body
                    width: view.width
                    height: view.contentHeight
                    color: Theme.ink
                    selectionColor: Theme.ink
                    selectedTextColor: root.paper
                    font.family: Theme.font
                    font.pixelSize: 19
                    font.weight: 600
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    onCursorRectangleChanged: view.follow(cursorRectangle)
                    onVisibleChanged: if (visible && root.editing !== "") root.focusPage()

                    onTextChanged: if (activeFocus) root.touch()

                    readonly property int lineStart: text.lastIndexOf("\n", cursorPosition - 1) + 1
                    readonly property string soFar: text.slice(lineStart, cursorPosition)

                    Keys.onEscapePressed: root.finish()
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Up && lineStart === 0) {
                            heading.forceActiveFocus();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Space && /^([☐☑] )?(- ?)?\[ ?\]$/.test(soFar)) {
                            // "[]" and a space makes a box
                            const from = lineStart;
                            remove(from, cursorPosition);
                            insert(from, "☐ ");
                            event.accepted = true;
                        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && /^[☐☑]/.test(soFar) && selectedText === "") {
                            // Enter carries a list on, or ends it if there's nothing on this line
                            if (/^[☐☑] ?$/.test(soFar))
                                remove(lineStart, cursorPosition);
                            else
                                insert(cursorPosition, "\n☐ ");
                            event.accepted = true;
                        }
                    }

                    // Click a box to tick it
                    readonly property var boxes: {
                        const found = [];
                        for (let at = 0; at >= 0 && at < text.length; at = text.indexOf("\n", at) + 1 || -1)
                            if (/[☐☑]/.test(text[at]))
                                found.push(at);
                        return found;
                    }
                    function flip(at: int): void {
                        const was = cursorPosition;
                        const mark = text[at] === "☐" ? "☑" : "☐";
                        remove(at, at + 1);
                        insert(at, mark);
                        cursorPosition = was;
                        root.touch();
                    }
                    Repeater {
                        model: body.boxes.length
                        MouseArea {
                            required property int index
                            // Reads the height too, so it moves if the lines wrap differently
                            readonly property rect spot: body.contentHeight ? body.positionToRectangle(body.boxes[index] ?? 0) : Qt.rect(0, 0, 0, 0)
                            x: spot.x - 4
                            y: spot.y
                            width: 26
                            height: spot.height
                            cursorShape: Qt.PointingHandCursor
                            onClicked: body.flip(body.boxes[index])
                        }
                    }

                    // Every line gets a box, or they all lose them
                    function toggleBoxes(): void {
                        const lines = text.split("\n");
                        const full = lines.filter(line => line.trim() !== "");
                        const all = full.length > 0 && full.every(line => /^[☐☑]/.test(line));
                        text = full.length === 0 ? "☐ " : lines.map(line => line.trim() === "" ? line : all ? line.replace(/^[☐☑] ?/, "") : /^[☐☑]/.test(line) ? line : `☐ ${line.replace(/^\s*[-*+] /, "")}`).join("\n");
                        root.touch();
                        forceActiveFocus();
                        cursorPosition = length;
                    }
                }
            }
        }
    }

    function follow(link: string): void {
        Qt.openUrlExternally(link);
        gate.shut();
    }
}
