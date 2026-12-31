import QtQuick
import qs.core
import qs.overview

// Decides which section is open. One per bar.
// Opening waits a beat, so sweeping across the bar doesn't set everything off.
// Closing waits longer, so slipping off an edge doesn't slam it shut.
QtObject {
    id: root

    property string open: ""
    property string over: ""

    // Whether the bar hides, and whether it's hidden now
    property bool tucks: false
    property bool tucked: false

    // Keeps the open section open while someone's typing in it
    property bool pinned: false
    onPinnedChanged: if (!pinned && over === "" && open !== "") leaving.restart()

    function enter(key: string): void {
        // The overview's in front of anything that would unfold
        if (Overview.open)
            return;
        over = key;
        leaving.stop();
        if (open !== key)
            entering.restart();
        else
            entering.stop();
    }

    function leave(key: string): void {
        // Ignore a late "leave" from a section the mouse already moved on from
        if (over !== key)
            return;
        over = "";
        entering.stop();
        if (!pinned)
            leaving.restart();
    }

    // Opens straight away and stays open, for things opened from the keyboard
    function show(key: string): void {
        Overview.shut();
        entering.stop();
        leaving.stop();
        open = key;
        pinned = true;
    }
    function shut(): void {
        entering.stop();
        leaving.stop();
        pinned = false;
        leaving.stop();
        open = "";
    }

    readonly property Timer entering: Timer {
        interval: Theme.openDelay
        onTriggered: root.open = root.over
    }
    readonly property Timer leaving: Timer {
        interval: Theme.closeDelay
        onTriggered: root.open = ""
    }
}
