import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.lock

// Where the capture tool sits: over everything, on the screen you're using.
PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "unfold-capture"
    WlrLayershell.keyboardFocus: view.choosing || view.counting ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    screen: Quickshell.screens.find(one => one.name === Capture.screen) ?? Quickshell.screens[0]
    visible: view.busy && !Locker.away

    // Afterwards, clicks go through everything but the note in the corner
    mask: Region {
        x: view.choosing ? 0 : view.note.x
        y: view.choosing ? 0 : view.note.y
        width: view.choosing ? root.width : view.noted ? view.note.width : 0
        height: view.choosing ? root.height : view.noted ? view.note.height : 0
    }

    CaptureView {
        id: view
        anchors.fill: parent
    }
}
