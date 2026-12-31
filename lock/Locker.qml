pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Asks for the screen to be locked. Lock.qml does the locking.
Singleton {
    id: root

    // True while the bar should be folded away
    property bool away: false
    // Always dark while it is
    onAwayChanged: Theme.locked = away

    signal asked(practice: bool)
    signal released

    // With it turned off in Theme.qml, your other shell does this
    function lock(): void {
        if (Theme.lock)
            asked(false);
        else
            Quickshell.execDetached(["loginctl", "lock-session"]);
    }
    function sleep(): void {
        if (!Theme.lock) {
            Quickshell.execDetached(["systemctl", "suspend"]);
            return;
        }
        asked(false);
        suspend.restart();
    }
    // Long enough for the lock to cover the screen first
    Timer {
        id: suspend
        interval: 900
        onTriggered: if (root.away) Quickshell.execDetached(["systemctl", "suspend"])
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            root.asked(false);
        }
        // Really locks, then opens by itself after 30 seconds
        function practice(): void {
            root.asked(true);
        }
        // The way back in if the lock screen misbehaves. Run it from a text console.
        function unlock(): void {
            root.released();
        }
    }
}
