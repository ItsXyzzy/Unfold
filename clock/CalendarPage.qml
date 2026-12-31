import QtQuick
import qs.core
import qs.parts

// The month. Click a day to count down to it.
Item {
    id: root

    required property Section section
    property bool on: false
    // Read from the top, even when the bar's at the bottom
    readonly property bool upright: true
    readonly property int pitch: Theme.tile + Theme.gap
    readonly property date now: Dates.now

    // Months away from this one. `offset` is where you're heading,
    // `shownOffset` is what the squares say, and catches up while they're folded.
    property int offset: 0
    property int shownOffset: 0
    property bool turning: false
    readonly property date month: new Date(now.getFullYear(), now.getMonth() + shownOffset, 1)
    readonly property bool sundays: Prefs.week === "sunday"
    readonly property int lead: (month.getDay() + (sundays ? 0 : 6)) % 7
    readonly property int days: new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()
    readonly property int today: shownOffset === 0 ? now.getDate() : 0
    onMonthChanged: Dates.want(month.getFullYear())

    // The day you're naming, like "2026-12-31"
    property string naming: ""
    readonly property bool typing: naming !== ""
    // What's on the day the mouse is over
    property var hinted: null

    function reset(): void {
        swap.stop();
        turning = false;
        offset = 0;
        shownOffset = 0;
        naming = "";
        hinted = null;
    }
    function turn(by: int): void {
        go(offset + by);
    }
    function go(to: int): void {
        if (to === offset)
            return;
        naming = "";
        offset = to;
        turning = true;
        swap.restart();
    }
    function week(day: date): int {
        // The ISO week is the one its Thursday falls in
        const thursday = new Date(day.getFullYear(), day.getMonth(), day.getDate() + 3 - (day.getDay() + 6) % 7);
        const first = new Date(thursday.getFullYear(), 0, 4);
        return 1 + Math.round(((thursday - first) / 86400000 - 3 + (first.getDay() + 6) % 7) / 7);
    }
    function keep(): void {
        Dates.add(field.text, naming);
        naming = "";
    }
    onTypingChanged: {
        field.text = "";
        if (typing)
            field.forceActiveFocus();
    }

    // Swap the numbers once the squares have folded away
    Timer {
        id: swap
        interval: Theme.closeTime + root.section.steps * Theme.closeStep + 20
        onTriggered: {
            root.shownOffset = root.offset;
            root.turning = false;
        }
    }

    // ---- Along the top: the month, or the name of what you're adding
    component Top: Press {
        section: root.section
        held: !root.on || root.typing
        y: root.pitch
    }
    Top {
        icon: "previous"
        edged: true
        onPressed: root.turn(-1)
    }
    Top {
        x: root.pitch
        width: 168
        step: 1
        label: Qt.formatDate(root.month, "MMMM yyyy")
        onPressed: root.go(0)
        onRolled: by => root.turn(-by)
    }
    Top {
        x: 224
        step: 1
        icon: "next"
        edged: true
        onPressed: root.turn(1)
    }
    Top {
        x: 272
        width: 56
        step: 2
        label: "W" + root.week(root.now)
        pressable: false
    }

    component Naming: Press {
        section: root.section
        held: !root.on || !root.typing
        y: root.pitch
    }
    Naming {
        width: 88
        color: Theme.orange
        on: true
        label: root.typing ? Qt.formatDate(Dates.day(root.naming), "d MMM") : ""
        pressable: false
    }
    Naming {
        x: 96
        width: 184
        step: 1
        edged: true
        pressable: false
        TextInput {
            id: field
            x: 12
            width: parent.width - 24
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            maximumLength: 40
            color: Theme.paper
            selectionColor: Theme.orange
            selectedTextColor: Theme.ink
            font.family: Theme.font
            font.pixelSize: 16
            font.weight: 600
            clip: true
            onAccepted: root.keep()
            Keys.onEscapePressed: root.naming = ""
            Label {
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                visible: field.text === ""
                opacity: 0.6
                text: "Name it"
                font.pixelSize: 16
            }
        }
    }
    Naming {
        x: 288
        step: 2
        icon: "clear"
        edged: true
        onPressed: root.naming = ""
    }

    Repeater {
        model: root.sundays ? ["S", "M", "T", "W", "T", "F", "S"] : ["M", "T", "W", "T", "F", "S", "S"]

        Block {
            id: heading
            required property string modelData
            required property int index

            section: root.section
            held: !root.on
            hinge: "left"
            step: 1 + Math.floor(index / 2)
            x: index * root.pitch
            y: 2 * root.pitch
            width: Theme.tile
            height: Theme.tile

            Rectangle {
                anchors.fill: parent
                color: Theme.smoke
            }
            Label {
                anchors.centerIn: parent
                text: heading.modelData
                color: Theme.light ? Theme.paper : Theme.yellow
            }
        }
    }

    // Six weeks of squares, rippling out from the corner nearest the date
    Repeater {
        model: 42

        Press {
            id: cell
            required property int index
            readonly property int row: Math.floor(index / 7)
            readonly property int column: index % 7
            readonly property int day: index - root.lead + 1
            readonly property bool real: day >= 1 && day <= root.days
            readonly property bool isToday: real && day === root.today
            readonly property bool ahead: root.shownOffset > 0 || (root.shownOffset === 0 && day > root.today)
            readonly property string date: real ? Dates.key(new Date(root.month.getFullYear(), root.month.getMonth(), day)) : ""
            readonly property var event: real ? Dates.on(date) : null

            section: root.section
            held: !root.on || root.turning || !real
            step: 2 + Math.floor((row * 2 + column) / 2)
            x: column * root.pitch
            y: (row + 3) * root.pitch
            label: real ? day : ""
            size: 17
            on: isToday || (root.typing && root.naming === date)
            color: Theme.orange
            pressable: real && (ahead || isToday)
            onPressed: root.naming = root.naming === date ? "" : date
            onRolled: by => root.turn(-by)
            onHoveredChanged: {
                if (hovered)
                    root.hinted = event;
                else if (root.hinted === event)
                    root.hinted = null;
            }

            // Days still to come are a shade lighter
            under: Rectangle {
                anchors.fill: parent
                visible: cell.ahead && !cell.on
                color: Qt.alpha(Theme.paper, 0.16)
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 30
                width: 6
                height: 6
                visible: cell.event !== null
                color: cell.on ? Theme.ink : cell.event?.holiday ? Theme.pink : Theme.orange
            }
        }
    }
}
