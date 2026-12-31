pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.launcher
import qs.lock
import qs.services

// Every workspace at once. This says when it's up, OverviewView.qml is what you see.
Singleton {
    id: root

    property bool open: false
    // The screen it's on
    property string screen: ""
    // How far out it is, so the bar can go dark with it
    property real amount: 0

    // The view folds itself away, then says it's done
    signal leaving
    function finished(): void {
        open = false;
        amount = 0;
    }

    // qs -p ~/Github/unfold ipc call overview toggle
    IpcHandler {
        target: "overview"
        function toggle(): void {
            root.toggle();
        }
    }

    function toggle(): void {
        if (open)
            leaving();
        else
            show();
    }
    function show(): void {
        if (open || Locker.away || Capture.state !== "")
            return;
        screen = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        Hyprland.refreshMonitors();
        Hyprland.refreshWorkspaces();
        Desktop.refresh();
        open = true;
    }
    function shut(): void {
        if (open)
            leaving();
    }

    // From the launcher, once it's out of the way
    function later(): void {
        opening.restart();
    }
    Timer {
        id: opening
        interval: 200
        onTriggered: root.show()
    }
    Connections {
        target: Locker
        function onAwayChanged(): void {
            if (Locker.away)
                root.finished();
        }
    }
}
