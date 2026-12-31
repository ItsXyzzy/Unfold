// App icons when they're in colour. Falls back to the usual ones if Papirus isn't installed.
//@ pragma IconTheme Papirus

import Quickshell
import QtQuick
import qs.bar
import qs.core
import qs.launcher
import qs.lock
import qs.overview

ShellRoot {
    Component.onCompleted: {
        Hues.wake();
        Borders.wake();
        Clips.wake();
        Capture.wake();
    }

    Lock {}
    Permission {}
    CaptureWindow {}
    OverviewWindow {}

    // Left alone if there are no pictures, so another shell's wallpaper can show
    Variants {
        model: Wallpapers.picture === "" ? [] : Quickshell.screens

        Backdrop {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        StripWindow {
            required property var modelData
            screen: modelData
        }
    }
}
