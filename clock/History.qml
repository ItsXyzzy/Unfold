pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// How much you've focused. Only rounds that ran to the end count.
Singleton {
    id: root

    // { "2026-12-28": { rounds, minutes } }
    property var days: ({})
    readonly property date now: clock.date
    readonly property string today: key(now)

    function key(day: date): string {
        return Qt.formatDate(day, "yyyy-MM-dd");
    }
    function back(days: int): date {
        return new Date(now.getFullYear(), now.getMonth(), now.getDate() - days);
    }

    readonly property int rounds: days[today]?.rounds ?? 0
    readonly property int total: Object.values(days).reduce((sum, day) => sum + day.minutes, 0)
    // Today not being done yet doesn't end it
    readonly property int streak: {
        let at = days[today] ? 0 : 1;
        let count = 0;
        while (days[key(back(at++))])
            count++;
        return count;
    }
    readonly property int best: {
        let best = 0, run = 0, last = 0;
        for (const day of Object.keys(days).sort()) {
            const at = Date.parse(day + "T00:00:00Z");
            run = at - last === 86400000 ? run + 1 : 1;
            best = Math.max(best, run);
            last = at;
        }
        return best;
    }
    // Oldest first
    readonly property var week: Array.from({ length: 7 }, (_, i) => {
        const day = back(6 - i);
        return { letter: "SMTWTFS"[day.getDay()], minutes: days[key(day)]?.minutes ?? 0 };
    })

    function add(minutes: real): void {
        const had = days[today] ?? { rounds: 0, minutes: 0 };
        days = Object.assign({}, days, { [today]: { rounds: had.rounds + 1, minutes: Math.round(had.minutes + minutes) } });
        store.setText(JSON.stringify(days));
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    FileView {
        id: store
        path: Quickshell.statePath("focus.json")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            days = JSON.parse(store.text());
        } catch (e) {}
    }
}
