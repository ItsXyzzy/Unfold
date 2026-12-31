pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Days you're counting down to, and public holidays from date.nager.at.
// It works out the country from your time zone. The site only gets asked for a country and a year.
Singleton {
    id: root

    readonly property date now: clock.date
    readonly property string today: key(now)

    function key(day: date): string {
        return Qt.formatDate(day, "yyyy-MM-dd");
    }
    function day(key: string): date {
        const [y, m, d] = key.split("-").map(Number);
        return new Date(y, m - 1, d);
    }
    function until(key: string): int {
        return Math.round((day(key) - day(today)) / 86400000);
    }

    // [{ name, date: "2026-12-31", since: ms }]
    property var yours: []
    function add(name: string, date: string): void {
        if (name.trim() === "" || date < today)
            return;
        yours = [...yours, { name: name.trim(), date, since: Date.now() }];
        store.setText(JSON.stringify(yours));
    }
    function remove(item: var): void {
        yours = yours.filter(other => other.since !== item.since);
        store.setText(JSON.stringify(yours));
    }
    // 0 on the day you added it, 1 on the day itself
    function along(item: var): real {
        const end = day(item.date).getTime();
        return end <= item.since ? 1 : Math.max(0, Math.min(1, (now - item.since) / (end - item.since)));
    }

    readonly property var coming: [...yours, ...holidays].filter(item => item.date >= today).sort((a, b) => a.date.localeCompare(b.date))
    // What's on a day. Yours come first.
    function on(date: string): var {
        return [...yours, ...holidays].find(item => item.date === date) ?? null;
    }

    // ---- Holidays
    property string country: ""
    // year -> { fetched: ms, days: [{ date, name }] }
    property var years: ({})
    readonly property var holidays: Object.values(years).reduce((all, year) => [...all, ...year.days], []).map(one => ({ name: one.name, date: one.date, holiday: true }))
    property var asking: ({})

    // Kept for a month, or a day if it didn't work
    function want(year: int): void {
        const had = years[year];
        if (country === "" || asking[year] || (had && Date.now() - had.fetched < (had.failed ? 1 : 30) * 86400000))
            return;
        asking[year] = true;
        const from = country;
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE)
                return;
            asking[year] = false;
            let days = null;
            try {
                // Only the ones the whole country gets
                days = JSON.parse(request.responseText).filter(one => one.global !== false).map(one => ({ date: one.date, name: one.name }));
            } catch (e) {}
            if (from !== country)
                return;
            years = Object.assign({}, years, { [year]: { fetched: Date.now(), failed: days === null, days: days ?? had?.days ?? [] } });
            const near = {};
            for (const y in years)
                if (Math.abs(y - now.getFullYear()) < 2)
                    near[y] = years[y];
            cache.setText(JSON.stringify({ country, years: near }));
        };
        request.open("GET", `https://date.nager.at/api/v3/PublicHolidays/${year}/${country}`);
        request.send();
    }
    function wantSoon(): void {
        want(now.getFullYear());
        want(now.getFullYear() + 1);
    }
    onTodayChanged: wantSoon()

    Process {
        running: true
        command: ["sh", "-c", "tz=$(timedatectl show -p Timezone --value 2>/dev/null); [ -n \"$tz\" ] || tz=$(readlink -f /etc/localtime | sed 's|.*/zoneinfo/||'); awk -F'\\t' -v tz=\"$tz\" '$3 == tz { print substr($1, 1, 2); exit }' \"$(ls /usr/share/zoneinfo/zone.tab /etc/zoneinfo/zone.tab 2>/dev/null | head -n 1)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const code = text.trim();
                if (!/^[A-Z]{2}$/.test(code))
                    return;
                if (code !== root.country)
                    root.years = {};
                root.country = code;
                root.wantSoon();
            }
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    FileView {
        id: store
        path: Quickshell.statePath("countdowns.json")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: cache
        path: Quickshell.statePath("holidays.json")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            const kept = JSON.parse(cache.text());
            years = kept.years;
            country = kept.country;
        } catch (e) {}
        try {
            yours = JSON.parse(store.text()).filter(item => item.date >= today);
        } catch (e) {}
    }
}
