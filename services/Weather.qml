pragma Singleton

import Quickshell
import QtQuick
import qs.core

// The forecast, from open-meteo.com. No account or key.
// Your place is a guess from your internet address, by ipinfo.io, unless you set one in Theme.qml.
Singleton {
    id: root

    readonly property string forecastHost: "https://api.open-meteo.com/v1/forecast"
    readonly property string searchHost: "https://geocoding-api.open-meteo.com/v1/search"
    readonly property string placeHost: "https://ipinfo.io/json"

    property string city: ""
    property var spot: null
    property real spotTime: 0

    property bool ready: false
    property bool failed: false
    property real updated: 0

    // { temp, feels, wind, kind, sky }. The sky is the picture, some of them have a night one.
    property var now: ({ temp: 0, feels: 0, wind: 0, kind: "cloud", sky: "cloud" })
    // Seven of { name, kind, high, low, rain, wind, sunset, headline, detail, hours }
    property var days: []

    // The tile: what's about to change, or the temperature when nothing is
    property string soon: ""
    property string soonKind: "cloud"

    function words(kind: string): string {
        return ({ sun: "Clear", night: "Clear", partly: "Some cloud", cloud: "Cloudy", fog: "Foggy", rain: "Rain", snow: "Snow", storm: "Storms" })[kind] ?? "";
    }
    function icon(kind: string): string {
        return ({ night: "moon", partly: "cloud" })[kind] ?? kind;
    }
    function hue(kind: string): color {
        return ({ sun: Theme.yellow, rain: Theme.blue, snow: Theme.light ? "#B9CDEE" : Theme.white, storm: Theme.orange })[kind] ?? Theme.violet;
    }
    // Cold to hot
    function heat(degrees: real): color {
        return degrees < 3 ? Theme.violet : degrees < 9 ? Theme.blue : degrees < 15 ? Theme.green : degrees < 21 ? Theme.yellow : degrees < 27 ? Theme.orange : Theme.red;
    }

    // Weather codes, from the World Meteorological Organization's list
    function kindOf(code: int): string {
        if (code <= 1)
            return "sun";
        if (code === 2)
            return "partly";
        if (code === 45 || code === 48)
            return "fog";
        if (code >= 95)
            return "storm";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86)
            return "snow";
        return code >= 51 ? "rain" : "cloud";
    }

    Component.onCompleted: refresh()
    function refresh(): void {
        // Where you are rarely changes, but laptops do travel
        if (spot === null || (Theme.place === "" && Date.now() - spotTime > 6 * 3600000))
            locate();
        else
            forecast();
    }
    function freshen(): void {
        if (Date.now() - updated > 10 * 60000)
            refresh();
    }
    Timer {
        running: true
        repeat: true
        interval: root.failed ? 60000 : 15 * 60000
        onTriggered: root.refresh()
    }

    // How to say them, in the units you use
    function degrees(celsius: real): string {
        return `${Math.round(Prefs.us ? celsius * 1.8 + 32 : celsius)}°`;
    }
    function speed(kmh: real): string {
        return Prefs.us ? `${Math.round(kmh * 0.621371)} mph` : `${Math.round(kmh)} km/h`;
    }
    function rainfall(mm: real): string {
        if (mm < 0.1)
            return "No rain";
        if (Prefs.us)
            return `${mm < 0.254 ? "<0.01" : Number((mm / 25.4).toFixed(2))} in`;
        return `${mm < 10 ? Number(mm.toFixed(1)) : Math.round(mm)} mm`;
    }
    // The hour along the top of each column
    function hourly(hour: int): string {
        return Prefs.halves ? `${hour % 12 || 12}${hour < 12 ? "am" : "pm"}` : String(hour);
    }

    // Some of what it says has times in it, so it's worked out again when you change how they look
    property var heard: null
    Connections {
        target: Prefs
        function onHoursChanged(): void { if (root.heard) root.read(root.heard); }
        function onUnitsChanged(): void { if (root.heard) root.read(root.heard); }
    }

    function get(url: string, done: var): void {
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE)
                return;
            try {
                if (request.status !== 200)
                    throw new Error(request.status);
                done(JSON.parse(request.responseText));
                failed = false;
            } catch (e) {
                failed = true;
            }
        };
        request.open("GET", url);
        request.send();
    }

    function locate(): void {
        const settle = (name, latitude, longitude) => {
            if (!isFinite(latitude) || !isFinite(longitude))
                throw new Error("No place");
            city = name;
            spot = { latitude, longitude };
            spotTime = Date.now();
            forecast();
        };
        if (Theme.place !== "")
            get(`${searchHost}?count=1&name=${encodeURIComponent(Theme.place)}`, answer => {
                const first = answer.results[0];
                settle(first.name, first.latitude, first.longitude);
            });
        else
            get(placeHost, answer => {
                const [latitude, longitude] = answer.loc.split(",").map(Number);
                settle(answer.city ?? "", latitude, longitude);
            });
    }

    function forecast(): void {
        get(`${forecastHost}?latitude=${spot.latitude.toFixed(2)}&longitude=${spot.longitude.toFixed(2)}` + "&current=temperature_2m,apparent_temperature,is_day,weather_code,wind_speed_10m" + "&hourly=temperature_2m,precipitation,precipitation_probability,weather_code" + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,sunset,wind_speed_10m_max" + "&timezone=auto&timeformat=unixtime&forecast_days=7", read);
    }

    function read(answer: var): void {
        heard = answer;
        const { current, hourly, daily, utc_offset_seconds: offset } = answer;
        const hours = hourly.time.map((time, i) => {
            // Rain is measured over the hour before, so what falls during an hour is filed under the next one
            const next = Math.min(i + 1, hourly.time.length - 1);
            return {
                hour: i % 24,
                time,
                temp: hourly.temperature_2m[i],
                chance: hourly.precipitation_probability[next] ?? 0,
                rain: hourly.precipitation[next] ?? 0,
                kind: kindOf(hourly.weather_code[next])
            };
        });
        const wet = h => h.rain >= 0.2 || (h.rain >= 0.1 && h.chance >= 50);
        const falls = h => ["snow", "storm"].includes(h.kind) ? h.kind : "rain";
        const clock = h => Prefs.halves ? root.hourly(h.hour) : `${String(h.hour).padStart(2, "0")}:00`;

        // The next change within a list of hours: { text, short, detail, kind }
        const story = (list, fromNow) => {
            const start = list.findIndex(wet);
            if (start < 0)
                return { text: fromNow ? "Dry for now" : "Dry all day", short: "", detail: "", kind: "" };
            const kind = falls(list[start]);
            const after = list.slice(start).findIndex(h => !wet(h));
            const lasts = after < 0 ? list.length - start : after;
            const dry = list[start + lasts];
            if (fromNow && start === 0)
                return dry ? { text: `Dry by ${clock(dry)}`, short: `Dry ${clock(dry)}`, detail: `${words(kind)} until then`, kind } : { text: `${words(kind)} for hours`, short: words(kind), detail: "No break in sight", kind };
            return {
                text: `${words(kind)} at ${clock(list[start])}`,
                short: `${words(kind)} ${clock(list[start])}`,
                detail: after < 0 && !fromNow ? "On and off all day" : lasts === 1 ? "For about an hour" : `For about ${lasts} hours`,
                kind
            };
        };

        let at = 0;
        while (at + 1 < hours.length && hours[at + 1].time <= current.time)
            at++;
        const kind = kindOf(current.weather_code);
        const dark = current.is_day ? undefined : ({ sun: "night", partly: "partlyNight", fog: "fogNight" })[kind];
        now = {
            temp: current.temperature_2m,
            feels: current.apparent_temperature,
            wind: current.wind_speed_10m,
            kind: dark === "night" ? dark : kind,
            sky: dark ?? kind
        };

        const next = story(hours.slice(at, at + 12), true);
        soon = next.short || degrees(now.temp);
        soonKind = next.kind || now.kind;

        days = daily.time.map((time, d) => {
            const whole = hours.slice(d * 24, d * 24 + 24);
            const said = d === 0 ? next : story(whole.slice(7, 23), false);
            const kind = kindOf(daily.weather_code[d]);
            // The day's icon covers the night too, so say so when that's where the rain is
            const spell = !["rain", "snow", "storm"].includes(kind) ? words(kind) : whole.some(wet) ? `${words(kind)} overnight` : "A few drops at most";
            // Weekday and sunset in the place's own time zone
            const local = seconds => new Date((seconds + offset) * 1000);
            const set = local(daily.sunset[d]);
            return {
                name: d === 0 ? "Today" : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][local(time).getUTCDay()],
                kind,
                high: Math.round(daily.temperature_2m_max[d]),
                low: Math.round(daily.temperature_2m_min[d]),
                // What's drawn goes by whole degrees. What's said doesn't.
                highest: daily.temperature_2m_max[d],
                lowest: daily.temperature_2m_min[d],
                rain: daily.precipitation_sum[d] ?? 0,
                wind: daily.wind_speed_10m_max[d],
                sunset: Prefs.time(set.getUTCHours() * 60 + set.getUTCMinutes(), false),
                headline: said.text,
                detail: said.detail || (d === 0 ? words(now.kind) : spell),
                kindSaid: said.kind,
                // Today is the next 11 hours. Other days are every second hour.
                hours: d === 0 ? hours.slice(at, at + 11).map((h, i) => ({ label: i === 0 ? "Now" : root.hourly(h.hour), temp: h.temp, chance: h.chance })) : [2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22].map(h => ({ label: root.hourly(h), temp: whole[h].temp, chance: Math.max(whole[h].chance, whole[h + 1].chance) }))
            };
        });
        updated = Date.now();
        ready = true;
    }
}
