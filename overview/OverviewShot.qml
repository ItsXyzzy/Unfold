import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.launcher
import qs.parts
import qs.services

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
            color: "#241A38"
        }
        // What's behind it, for windows you can see through. Loaded tiny, which blurs it.
        Image {
            readonly property var area: root.whole?.area ?? null
            readonly property real wide: root.spot && root.spot.w > 0 ? root.width / root.spot.w : 1
            readonly property real high: root.spot && root.spot.h > 0 ? root.height / root.spot.h : 1
            readonly property real shrunk: area ? area.h / root.view.height : 1
            visible: root.ready
            x: area ? (area.x - root.spot.x) * wide : 0
            y: area ? (area.y - root.spot.y - root.view.above * shrunk) * high : 0
            width: area ? area.w * wide : 0
            height: root.view.tall * shrunk * high
            source: Wallpapers.look(Wallpapers.picture)
            sourceSize: Qt.size(96, Math.round(96 * root.view.tall / root.view.width))
            fillMode: Image.PreserveAspectCrop
        }
        ScreencopyView {
            id: picture
            // As big as the real thing. What you see is the smaller copy below.
            width: root.real.width
            height: root.real.height
            // The rest can't change while they're hidden, so one picture will do
            live: root.main && root.view.steady
        }
        // Drawn in two goes, or small text comes out jagged. It also keeps the last picture up if it stops
        // sending them, and stops see-through windows cutting a hole in this one.
        ShaderEffectSource {
            readonly property real wide: root.spot && root.spot.w > 0 ? root.width / root.spot.w : 1
            readonly property real high: root.spot && root.spot.h > 0 ? root.height / root.spot.h : 1
            x: root.whole ? (root.whole.x - root.spot.x) * wide : 0
            y: root.whole ? (root.whole.y - root.spot.y) * high : 0
            width: root.whole ? root.whole.w * wide : 0
            height: root.whole ? root.whole.h * high : 0
            visible: root.ready
            sourceItem: picture
            hideSource: true
            live: picture.hasContent
            smooth: true
            textureSize: root.hero ? root.real : Qt.size(Math.max(1, Math.min(root.real.width, Math.round((root.whole?.w ?? 1) * 2))), Math.max(1, Math.min(root.real.height, Math.round((root.whole?.h ?? 1) * 2))))
        }
        Label {
            anchors.centerIn: parent
            visible: !root.ready && parent.width > 80
            text: root.app
            color: Theme.white
            font.pixelSize: 16
        }
    }

    // Quickshell gives up on a window for good if it changes size halfway through a picture,
    // so start again whenever it does, or when there's a new shape to show
    property bool ready: false
    readonly property size real: Qt.size(Math.max(1, info?.size?.[0] ?? 1), Math.max(1, info?.size?.[1] ?? 1))
    function shoot(): void {
        picture.captureSource = null;
        picture.captureSource = window?.wayland ?? null;
    }
    Component.onCompleted: shoot()
    Connections {
        target: picture
        function onHasContentChanged(): void {
            if (picture.hasContent)
                root.ready = true;
        }
    }
    Timer {
        // Waits longer each time, in case it's just slow and starting again is what's stopping it
        property int tries: 0
        interval: Math.min(1500, 120 * Math.pow(2, tries))
        running: !picture.hasContent && root.view.started && !root.view.parting
        onRunningChanged: if (picture.hasContent) tries = 0
        onTriggered: {
            tries++;
            root.shoot();
            Qt.callLater(() => { if (!picture.hasContent) restart(); });
        }
    }
    // Once when it's probably done, and again in case it was slow about it
    readonly property string shape: `${place} ${real.width} ${real.height}`
    onShapeChanged: {
        if (view.started) {
            again.interval = 140;
            again.restart();
        }
    }
    Timer {
        id: again
        interval: 140
        onTriggered: {
            root.shoot();
            if (interval < 500) {
                interval = 600;
                restart();
            }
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
