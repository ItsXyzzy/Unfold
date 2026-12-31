pragma Singleton

import Quickshell
import QtQuick
import qs.core
import qs.lock

// What the strip on the side of the screen shows, and when.
// It watches the levels themselves, so it doesn't matter what changed them.
Singleton {
    id: root

    property string kind: "volume"
    property bool shown: false
    // Being dragged, so it stays
    property bool held: false
    // The volume section is open, which shows all this already
    property bool quiet: false

    readonly property bool sound: kind === "volume"
    readonly property bool off: sound && Audio.muted(Audio.sink)
    readonly property real value: sound ? Audio.level(Audio.sink) : Brightness.level
    readonly property real lit: off ? 0 : Math.max(0, Math.min(1, value))
    readonly property string text: off ? "off" : Math.round(value * 100)
    readonly property color color: !sound ? Theme.yellow : value > 1.005 ? Theme.red : Theme.blue

    function set(to: real): void {
        if (sound)
            Audio.setLevel(Audio.sink, to);
        else
            Brightness.setLevel(to);
        leaving.restart();
    }

    function show(what: string): void {
        if (Locker.away || what === "volume" && (quiet || settling.running))
            return;
        kind = what;
        shown = true;
        leaving.restart();
    }
    onHeldChanged: leaving.restart()
    Timer {
        id: leaving
        interval: 1600
        onTriggered: if (!root.held) root.shown = false
    }

    // Starting up, or switching to headphones, also changes the volume. Those don't count.
    Timer {
        id: settling
        interval: 1200
        running: true
    }
    Connections {
        target: Audio
        function onSinkChanged(): void { settling.restart(); }
    }
    readonly property real volume: Audio.level(Audio.sink)
    readonly property bool muted: Audio.muted(Audio.sink)
    onVolumeChanged: show("volume")
    onMutedChanged: show("volume")
    Connections {
        target: Brightness
        function onChanged(): void { root.show("brightness"); }
    }
}
