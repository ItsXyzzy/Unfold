pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.clock
import qs.services

// What part of the day it is, going by the sun where you are.
Singleton {
    id: root

    // morning, dusk or night. Empty until it knows where you are.
    readonly property string phase: {
        if (!where && !guessing)
            return "";
        const sun = where ? Places.sunTimes(where.latitude, where.longitude, here, -now.getTimezoneOffset()) : { rise: 450, set: 1110 };
        if (sun.polar)
            return sun.polar === "night" ? "night" : "morning";
        const minutes = now.getHours() * 60 + now.getMinutes();
        // Minutes after each, going round midnight. Some places have their sunset after it.
        const since = at => (minutes - at + 1440) % 1440;
        const day = (sun.set - sun.rise + 1440) % 1440;
        // Dusk starts an hour before sunset, or later on very short days, and ends 40 minutes after
        const early = Math.min(60, day / 4);
        if (since(sun.set - early) < early + 40)
            return "dusk";
        return since(sun.rise - 20) < day ? "morning" : "night";
    }

    readonly property date now: clock.date
    // Shifted, so its UTC side reads as the date here
    readonly property date here: new Date(now.getTime() - now.getTimezoneOffset() * 60000)
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // The weather finds out where you are. Kept, so it's right from the start next time, and offline.
    property var where: null
    readonly property var spot: Weather.spot
    onSpotChanged: {
        if (!spot)
            return;
        where = { latitude: spot.latitude, longitude: spot.longitude };
        store.setText(JSON.stringify(where));
    }
    // Still nothing? Then an ordinary day will do.
    property bool guessing: false
    Timer {
        running: root.where === null
        interval: 20000
        onTriggered: root.guessing = true
    }

    FileView {
        id: store
        path: Quickshell.statePath("place.json")
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        try {
            const saved = JSON.parse(store.text());
            if (isFinite(saved.latitude) && isFinite(saved.longitude))
                where = saved;
        } catch (e) {}
    }
}
