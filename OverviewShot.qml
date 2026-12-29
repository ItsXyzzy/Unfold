import Quickshell
import Quickshell.Wayland
import QtQuick

// One window in the overview, as it really looks. Drag it to another workspace.
Item {
    id: root

    required property var view
    property var window: null

    readonly property var info: window?.lastIpcObject ?? null
    readonly property string place: view.nameOf(window)
    readonly property bool main: view.home === place
    readonly property bool hero: view.hero === place
    readonly property string app: Desktop.appName(window)
    readonly property bool ready: picture.hasContent

    // Where it goes, cut off where its workspace ends
    readonly property var whole: {
        const part = view.part(window);
        const area = view.card(place)?.area;
        return part && area ? { x: area.x + part.x * area.w, y: area.y + part.y * area.h, w: part.w * area.w, h: part.h * area.h, area } : null;
    }
    readonly property var spot: {
        if (!whole)
            return null;
        const left = Math.max(whole.x, whole.area.x);
        const top = Math.max(whole.y, whole.area.y);
        return {
            x: left, y: top,
            w: Math.min(whole.x + whole.w, whole.area.x + whole.area.w) - left,
            h: Math.min(whole.y + whole.h, whole.area.y + whole.area.h) - top
        };
    }

    // ---- Being carried

    readonly property bool carried: view.carried === window && window !== null
    property point grip: Qt.point(0.5, 0.5)
    // Dropped, and waiting for Hyprland to say where it ended up
    property var resting: null
    property real tilt: 0
    Behavior on tilt { NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic } }
    readonly property real small: spot ? Math.min(0.62, Math.max(260, view.width * 0.18) / Math.max(1, spot.w)) : 1

    x: carried ? view.pointer.x - width * grip.x : resting ? resting.x : spot?.x ?? 0
    y: carried ? view.pointer.y - height * grip.y : resting ? resting.y : spot?.y ?? 0
    width: Math.max(1, carried ? spot.w * Math.min(1, small) : resting ? resting.w : spot?.w ?? 1)
    height: Math.max(1, carried ? spot.h * Math.min(1, small) : resting ? resting.h : spot?.h ?? 1)

    // Slides to its new place when things move, but keeps up exactly with everything else
    component Slide: NumberAnimation { duration: 280 * Theme.pace; easing.type: Easing.OutCubic }
    Behavior on x { enabled: root.view.steady && !root.carried; Slide {} }
    Behavior on y { enabled: root.view.steady && !root.carried; Slide {} }
    Behavior on width { enabled: root.view.steady; Slide {} }
    Behavior on height { enabled: root.view.steady; Slide {} }

    readonly property real fold: view.fold(place)
    // Lifted ones first, then your workspace, then floating over tiled
    z: carried || resting ? 9000 : (hero ? 4000 : 1000) + (info?.fullscreen ? 900 : info?.floating ? 800 - Math.min(700, info.focusHistoryID ?? 0) : 0)
    visible: spot !== null && spot.w > 2 && spot.h > 2 && (carried || fold > 0)

    transform: [
        Rotation {
            readonly property bool sideways: root.view.hinge(root.place) === "left"
            readonly property var card: root.view.card(root.place)
            origin.x: (card?.x ?? 0) - root.x
            origin.y: (card?.y ?? 0) - root.y
            axis { x: sideways ? 0 : 1; y: sideways ? 1 : 0; z: 0 }
            angle: root.carried || root.resting ? 0 : (1 - root.fold) * (sideways ? 90 : -90)
        },
        Rotation {
            origin.x: root.width * root.grip.x
            origin.y: root.height * root.grip.y
            angle: root.tilt
        }
    ]

    // It's landed somewhere, or it isn't going to
    onPlaceChanged: resting = null
    Timer {
        interval: 900
        running: root.resting !== null
        onTriggered: root.resting = null
    }

    // ---- The picture

    // A shadow, once it's off the page
    Rectangle {
        anchors.fill: parent
        anchors.margins: -10
        anchors.topMargin: 4
        anchors.bottomMargin: -24
        visible: root.carried
        color: Theme.ink
        opacity: 0.4
    }
    Item {
        anchors.fill: parent
        clip: true

        Rectangle {
            anchors.fill: parent
            visible: !picture.hasContent
            color: "#241A38"
            Label {
                anchors.centerIn: parent
                visible: parent.width > 80
                text: root.app
                color: Theme.white
                font.pixelSize: 16
            }
        }
        Item {
            readonly property real scale0: root.whole && root.spot && root.spot.w > 0 ? root.width / root.spot.w : 1
            x: root.whole ? (root.whole.x - root.spot.x) * scale0 : 0
            y: root.whole ? (root.whole.y - root.spot.y) * scale0 : 0
            width: root.whole ? root.whole.w * scale0 : 0
            height: root.whole && root.spot.h > 0 ? root.whole.h * root.height / root.spot.h : 0

            // Shrinking it this much in one go leaves small text jagged, so it's done in two
            layer.enabled: !root.hero && !root.carried
            layer.smooth: true
            layer.textureSize: Qt.size(Math.max(1, Math.round((root.whole?.w ?? 1) * 2)), Math.max(1, Math.round((root.whole?.h ?? 1) * 2)))

            ScreencopyView {
                id: picture
                anchors.fill: parent
                captureSource: root.window?.wayland ?? null
                // The rest can't change while they're hidden, so one picture will do
                live: root.main && root.view.steady
            }
        }
    }
    // Another picture once it's settled into a new shape
    readonly property string shape: `${place} ${info?.size ?? ""}`
    onShapeChanged: if (view.started) again.restart()
    Timer {
        id: again
        property int times: 0
        interval: 180
        onRunningChanged: if (running) times = times || 3
        onTriggered: {
            if (picture.hasContent)
                picture.captureFrame();
            if (--times > 0)
                restart();
        }
    }

    // Turned away like its card
    Rectangle {
        anchors.fill: parent
        color: Theme.ink
        visible: root.fold < 1 && !root.carried
        opacity: Math.max(0, 1 - root.fold) * 0.6
    }

    // ---- What you can do with it

    readonly property bool lit: root.carried || root.view.steady && root.view.carried === null && (mouse.containsMouse || shutMouse.containsMouse)
    readonly property var mark: Marks.on ? Marks.find([info?.class ?? ""], entry?.categories ?? []) : null
    readonly property var entry: DesktopEntries.heuristicLookup(info?.class ?? "")
    readonly property string logo: mark ? mark.logo : Quickshell.iconPath(entry?.icon ?? "", true)

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.view.steady
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: root.carried ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        property point from: Qt.point(0, 0)
        property real lastX: 0
        onPressed: event => {
            from = mapToItem(root.view, event.x, event.y);
            root.grip = Qt.point(event.x / width, event.y / height);
        }
        onPositionChanged: event => {
            if (!(pressedButtons & Qt.LeftButton))
                return;
            const now = mapToItem(root.view, event.x, event.y);
            root.view.pointer = now;
            if (!root.carried) {
                if (moved || Math.hypot(now.x - from.x, now.y - from.y) < 10)
                    return;
                moved = true;
                root.view.carried = root.window;
                lastX = now.x;
            }
            // Leans the way it's going
            root.tilt = Math.max(-9, Math.min(9, (now.x - lastX) * 0.5));
            lastX = now.x;
            level.restart();
        }
        // Once it's been picked up, letting go isn't a click
        property bool moved: false
        onReleased: event => {
            const to = root.view.aim;
            const held = root.carried;
            if (held && to !== "" && to !== root.place) {
                root.resting = { x: root.x, y: root.y, w: root.width, h: root.height };
                Desktop.send(root.window, to);
            }
            if (held)
                root.view.carried = null;
            root.tilt = 0;
            if (!moved) {
                if (event.button === Qt.MiddleButton)
                    Desktop.close(root.window);
                else if (containsMouse)
                    root.view.go(root.place, root.window);
            }
            moved = false;
        }
        onCanceled: {
            moved = false;
            root.tilt = 0;
            if (root.carried)
                root.view.carried = null;
        }
        Timer {
            id: level
            interval: 70
            onTriggered: root.tilt = 0
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: root.lit
        color: "transparent"
        border.width: 4
        border.color: Theme.white
    }
    // Its name slides out of the corner
    Item {
        anchors.bottom: parent.bottom
        width: root.lit ? Math.min(parent.width, 40 + called.implicitWidth + 24) : 0
        height: Math.min(40, parent.height)
        clip: true
        Behavior on width { NumberAnimation { duration: 180 * Theme.pace; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.fill: parent
            color: Theme.ink
        }
        Rectangle {
            width: 40
            height: 40
            color: Theme.colorFor(root.app)
            Image {
                anchors.centerIn: parent
                visible: root.logo !== ""
                source: root.logo
                width: 22
                height: 22
                sourceSize: Qt.size(44, 44)
            }
            Icon {
                anchors.centerIn: parent
                visible: root.logo === "" && (root.mark?.glyph ?? "") !== ""
                name: root.mark?.glyph || "box"
                color: Theme.ink
            }
            Label {
                anchors.centerIn: parent
                visible: root.logo === "" && (root.mark?.glyph ?? "") === ""
                text: root.app.charAt(0)
                color: Theme.ink
                font.pixelSize: 20
                weight: 700
            }
        }
        Label {
            id: called
            x: 52
            height: 40
            verticalAlignment: Text.AlignVCenter
            text: root.app
            color: Theme.white
            font.pixelSize: 16
        }
    }
    Rectangle {
        anchors.right: parent.right
        width: 32
        height: 32
        visible: root.lit && !root.carried && parent.width > 100 && parent.height > 80
        color: shutMouse.containsMouse ? Theme.red : Theme.ink
        Icon {
            anchors.centerIn: parent
            name: "clear"
            size: 16
            color: shutMouse.containsMouse ? Theme.ink : Theme.white
        }
        MouseArea {
            id: shutMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Desktop.close(root.window)
        }
    }
}
