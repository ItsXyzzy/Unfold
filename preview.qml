import Quickshell
import QtQuick
import qs.core
import qs.lock
import qs.parts

// The lock screen in an ordinary window, to try it safely.
// It checks your real password and fingerprint, but it can't lock anything. Close the window any time.
//
//     qs -p ~/Github/unfold/preview.qml
ShellRoot {
    Component.onCompleted: Hues.wake()

    FloatingWindow {
        id: window

        property bool locked: false
        // Once the blocks have finished folding away
        property bool settled: false
        onLockedChanged: {
            settled = false;
            settling.stop();
            if (!locked)
                settling.start();
        }
        Timer {
            id: settling
            interval: 800 * Theme.pace
            onTriggered: window.settled = true
        }

        title: "Unfold lock screen preview"
        implicitWidth: 1440
        implicitHeight: 900
        color: "#251650"
        onClosed: Qt.quit()

        Timer {
            running: true
            interval: 500
            onTriggered: window.locked = true
        }

        LockScreen {
            anchors.fill: parent
            open: window.locked
            password: passwordCheck
            finger: fingerCheck
        }
        Finger {
            id: fingerCheck
            listening: window.locked
            onRight: window.locked = false
        }
        Password {
            id: passwordCheck
            onRight: window.locked = false
        }

        // Only here in the preview, once it's unlocked
        Rectangle {
            anchors.centerIn: parent
            width: again.implicitWidth + 40
            height: 56
            color: Theme.violet
            visible: window.settled
            Label {
                id: again
                anchors.centerIn: parent
                text: "Unlocked. Click to lock it again"
                color: Theme.ink
                font.pixelSize: 20
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: window.locked = true
            }
        }
    }
}
