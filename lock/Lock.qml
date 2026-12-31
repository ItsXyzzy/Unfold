import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core

// The real lock. Hyprland hides everything else until this says it's over,
// and stays locked if it crashes.
Scope {
    id: root

    // Survives a reload, and comes before the lock so it's back in time.
    // Otherwise, saving a file while locked would unlock the screen.
    PersistentProperties {
        id: held
        reloadableId: "lock"
        property bool locked: false
    }
    // Folding away, on the way out
    property bool leaving: false
    property int left: 0

    Component.onCompleted: Locker.away = Qt.binding(() => held.locked)

    function lock(practice: bool): void {
        if (held.locked) {
            // A real lock takes over from a practice one, or from one that's just opening.
            // Otherwise the laptop could go to sleep locked and wake up open.
            if (!practice) {
                left = 0;
                folding.stop();
                leaving = false;
            }
            return;
        }
        Quickshell.watchFiles = false;
        leaving = false;
        left = practice ? 30 : 0;
        held.locked = true;
        Qt.callLater(notice);
    }
    // Another lock screen may have got there first, in which case there's nothing to hold
    function notice(): void {
        if (held.locked && !session.locked)
            finish();
    }
    function leave(): void {
        if (!held.locked || leaving)
            return;
        leaving = true;
        folding.restart();
    }
    function finish(): void {
        folding.stop();
        held.locked = false;
        leaving = false;
        left = 0;
        Quickshell.watchFiles = true;
    }

    Connections {
        target: Locker
        function onAsked(practice: bool): void { root.lock(practice); }
        function onReleased(): void { root.finish(); }
    }

    // The blocks fold away before the desktop comes back
    Timer {
        id: folding
        interval: 680 * Theme.pace
        onTriggered: root.finish()
    }
    Timer {
        running: held.locked && root.left > 0
        interval: 1000
        repeat: true
        onTriggered: if (--root.left <= 0) root.leave()
    }

    // Named apart from the lock screen's own properties. Matching names would point
    // it at itself, and leave a locked screen with no way to type.
    Password {
        id: passwordCheck
        onRight: root.leave()
    }
    Finger {
        id: fingerCheck
        listening: held.locked && !root.leaving
        onRight: root.leave()
    }

    WlSessionLock {
        id: session
        locked: held.locked
        onLockedChanged: Qt.callLater(root.notice)
        onSecureChanged: Qt.callLater(root.notice)

        WlSessionLockSurface {
            color: "#251650"

            LockScreen {
                anchors.fill: parent
                open: held.locked && !root.leaving
                password: passwordCheck
                finger: fingerCheck
                note: root.left > 0 ? `Practice. Opens by itself in ${root.left}` : ""
                onSlept: Quickshell.execDetached(["systemctl", "suspend"])
            }
        }
    }
}
