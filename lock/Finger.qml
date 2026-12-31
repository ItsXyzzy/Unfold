import Quickshell
import Quickshell.Services.Pam
import QtQuick

// Listens for a fingerprint alongside the password. Whichever is right first wins.
// It's a separate check, because PAM can only do one thing at a time.
Scope {
    id: root

    property bool listening: false
    // The reader has answered and is waiting for a touch
    property bool ready: false

    signal right
    signal wrong

    property real began: 0
    // Waits longer each time the reader doesn't answer, like just after waking up
    property int patience: 0

    onListeningChanged: {
        ready = false;
        patience = 0;
        again.stop();
        if (listening)
            begin();
        else
            pam.abort();
    }

    function begin(): void {
        if (!listening || pam.active)
            return;
        began = Date.now();
        pam.start();
    }

    Timer {
        id: again
        interval: Math.min(10000, 250 * Math.pow(2, root.patience))
        onTriggered: root.begin()
    }

    PamContext {
        id: pam
        configDirectory: Quickshell.shellPath("pam")
        config: "fingerprint"

        onPamMessage: {
            if (!messageIsError)
                root.ready = root.listening;
        }
        onCompleted: result => {
            if (!root.listening)
                return;
            if (result === PamResult.Success) {
                root.right();
                return;
            }
            if (result === PamResult.Failed || result === PamResult.MaxTries) {
                root.patience = 0;
                root.wrong();
            } else if (Date.now() - root.began > 5000) {
                // Nobody touched it for a while, which is fine
                root.patience = 0;
            } else {
                root.ready = false;
                root.patience++;
            }
            again.restart();
        }
    }
}
