import Quickshell
import QtQuick
import qs.core
import qs.parts

// The time, and everything to do with it. The date opens the calendar, and each row under it
// opens something else. While something's running, the tile turns into it.
Section {
    id: root

    readonly property date now: clock.date
    readonly property int pitch: Theme.tile + Theme.gap
    readonly property var lead: Chrono.lead

    // cal, timer, focus, watch, world or soon
    property string page: "cal"
    // What's unfolded. Empty while one folds away for the next.
    property string shown: "cal"
    function turn(to: string): void {
        if (to === page && to === shown)
            return;
        page = to;
        shown = "";
        settle();
        swap.restart();
    }
    // Leave everything how you'd expect to find it
    function settle(): void {
        calendar.reset();
        sessions.reset();
        world.reset();
    }
    Timer {
        id: swap
        interval: Theme.closeTime + root.steps * Theme.closeStep + 20
        onTriggered: root.shown = root.page
    }

    key: "clock"
    width: 184
    upright: true
    steps: 12
    spanWidth: 520
    spanHeight: 9 * pitch - Theme.gap
    bare: live > 0

    // Opened from the keyboard, so it stays until you're done with it
    property bool summoned: false
    readonly property bool typing: summoned || calendar.typing || world.typing
    readonly property bool writing: calendar.typing || world.typing
    // Stays put while you're typing, even if the mouse wanders off
    onWritingChanged: {
        if (writing)
            gate.pinned = true;
        else if (gate.open === key && !summoned)
            gate.pinned = false;
        if (!writing)
            keys.forceActiveFocus();
    }
    function summon(to: string): void {
        if (open && summoned && page === to) {
            gate.shut();
            return;
        }
        const was = open;
        summoned = true;
        gate.show(key);
        if (was)
            turn(to);
        else
            jump(to);
        keys.forceActiveFocus();
    }
    function jump(to: string): void {
        swap.stop();
        page = to;
        shown = to;
    }
    Item {
        id: keys
        Keys.onEscapePressed: root.gate.shut()
        Keys.onSpacePressed: Chrono.toggle()
    }

    // Opens on whatever's running, or the calendar
    onOpenChanged: {
        if (open) {
            settle();
            jump(lead?.key ?? "cal");
        } else {
            settle();
            if (summoned) {
                summoned = false;
                gate.pinned = false;
            }
        }
    }
    onClicked: {
        if (lead?.done)
            Chrono.clearTimer();
        else if (page !== "cal")
            turn("cal");
        else
            calendar.go(0);
    }
    onMiddleClicked: Chrono.toggle()
    onScrolled: steps => {
        if (page === "cal")
            wheel.roll(steps);
    }

    SystemClock {
        id: clock
        precision: Prefs.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }
    Roller {
        id: wheel
        onStepped: by => calendar.turn(-by)
    }

    // ---- The tile. It folds over between the time and what's running.
    property real live: lead ? 1 : 0
    Behavior on live {
        NumberAnimation { duration: 420 * Theme.pace; easing.type: Easing.InOutQuad }
    }
    // Kept while it folds away
    property var last: null
    onLeadChanged: if (lead) last = lead

    face: [
        Item {
            anchors.fill: parent
            visible: root.live < 0.5
            transform: Rotation {
                origin.y: Theme.tile / 2
                axis { x: 1; y: 0; z: 0 }
                angle: -180 * root.live
            }
            Rectangle {
                anchors.fill: parent
                // The section leaves this out while it's folding
                color: root.bare && !Prefs.strip ? Theme.smoke : "transparent"
                border.width: Theme.stroke
                border.color: Theme.paper
            }
            Rectangle {
                width: parent.width
                height: root.open && root.page === "cal" ? parent.height : 0
                color: Theme.paper
                Behavior on height {
                    NumberAnimation { duration: 120 * Theme.pace; easing.type: Easing.OutQuad }
                }
            }
            Label {
                anchors.centerIn: parent
                text: {
                    const day = Qt.formatDate(root.now, "ddd d");
                    if (!Prefs.seconds)
                        return `${day}  ${Prefs.timeOf(root.now, false)}`;
                    // Seconds go before the pm
                    return `${day}  ${Prefs.timeOf(root.now, false).replace(/(:\d\d)/, `$1:${String(root.now.getSeconds()).padStart(2, "0")}`)}`;
                }
                color: root.open && root.page === "cal" ? Theme.reverse : Theme.paper
            }
        },
        Crumble {
            anchors.fill: parent
            visible: root.live >= 0.5
            item: root.last
            others: Chrono.live.slice(1)
            time: Prefs.timeOf(root.now, true)
            covered: root.open && !Prefs.low
            transform: Rotation {
                origin.y: Theme.tile / 2
                axis { x: 1; y: 0; z: 0 }
                angle: 180 * (1 - root.live)
            }
        }
    ]

    // ---- Down the left: the date, then everything else
    Block {
        section: root
        hinge: "stretch"
        y: Theme.tile
        width: root.width
        height: 144

        Rectangle {
            anchors.fill: parent
            color: root.page === "cal" ? Theme.paper : Theme.smoke
            Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
        }
        Label {
            x: 14
            y: -4
            text: root.now.getDate()
            color: root.page === "cal" ? Theme.reverse : Theme.paper
            font.pixelSize: 108
            font.letterSpacing: -4
            weight: 700
        }
        Label {
            x: 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            text: Qt.formatDate(root.now, "MMMM")
            color: root.page === "cal" ? Theme.reverse : Theme.paper
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.page === "cal" ? calendar.go(0) : root.turn("cal")
        }
    }

    Repeater {
        model: [["timer", "Timer", "pink"], ["focus", "Focus", "violet"], ["watch", "Stopwatch", "blue"], ["world", "World", "yellow"], ["soon", "Coming up", "orange"]]

        Entry {
            id: entry
            required property var modelData
            required property int index
            readonly property string name: modelData[0]
            readonly property var running: Chrono.find(name)
            readonly property var next: name === "soon" ? calendar.hinted ?? Dates.coming[0] ?? null : null
            section: root
            step: 2 + index
            y: (4 + index) * root.pitch
            width: root.width
            icon: name
            iconColor: Theme[modelData[2]]
            color: Theme[modelData[2]]
            on: root.page === name
            label: next?.name ?? modelData[1]
            note: next ? Dates.until(next.date) : !running ? "" : running.done ? "Done" : running.text
            onPressed: root.turn(name)

            // How far along it is
            overlay: Rectangle {
                x: Theme.tile
                width: entry.running && !entry.on ? (entry.width - x) * entry.running.share : 0
                height: Theme.tile
                color: Qt.alpha(entry.color, 0.36)
            }
        }
    }

    // ---- And on the right, one of these
    CalendarPage {
        id: calendar
        x: root.width + Theme.gap
        section: root
        on: root.shown === "cal"
    }
    TimerPage {
        x: root.width + Theme.gap
        section: root
        on: root.shown === "timer"
    }
    FocusPage {
        id: sessions
        x: root.width + Theme.gap
        section: root
        on: root.shown === "focus"
    }
    WatchPage {
        x: root.width + Theme.gap
        section: root
        on: root.shown === "watch"
    }
    WorldPage {
        id: world
        x: root.width + Theme.gap
        section: root
        on: root.shown === "world"
    }
    SoonPage {
        x: root.width + Theme.gap
        section: root
        on: root.shown === "soon"
        onAdding: root.turn("cal")
    }
}
