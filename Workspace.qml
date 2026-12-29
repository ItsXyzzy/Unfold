import Quickshell
import Quickshell.Hyprland
import QtQuick

// One workspace: its number, a square per window, and a small map of what's open.
Section {
    id: root

    required property int number

    property bool active: false

    // Special Workspace 
    property string special: ""
    readonly property string title: special.replace(/^special:/, "")
    signal chosen()
    // What goes on it instead of a letter, going by its name
    readonly property string mark: ({
            discord: "chat", chat: "chat", messages: "chat",
            music: "music", spotify: "music",
            mail: "mail", email: "mail",
            browser: "world", web: "world",
            notes: "pencil",
            code: "code",
            terminal: "terminal",
            files: "folder",
            steam: "gamepad", games: "gamepad"
        })[title.toLowerCase()] ?? ""
    // The same in kanji: talk, sound, letter, net, note, make, end, book, play. Anything else is just "special".
    readonly property string sign: ({ chat: "話", music: "音", mail: "信", world: "網", pencil: "記", code: "作", terminal: "端", folder: "書", gamepad: "遊" })[mark] ?? "特"

    readonly property var windows: special
      ? Hyprland.toplevels.values.filter(t => (t.lastIpcObject?.workspace?.name ?? t.workspace?.name) === special)
      : Desktop.windows(number)
    readonly property bool urgent: special ? windows.some(t => t.urgent) : Desktop.urgent(number)

    readonly property bool empty: windows.length === 0
    readonly property color hue: urgent ? Theme.red : special ? Theme.violet :[Theme.pink, Theme.orange, Theme.yellow, Theme.green, Theme.blue][(number - 1) % 5]

    // The map: 280px wide, shaped like the screen
    readonly property int mapWidth: 280
    readonly property var visibleWindows: windows.filter(w => w.lastIpcObject?.size && !w.lastIpcObject.hidden)
    readonly property var bounds: {
        const tiled = visibleWindows.filter(w => !w.lastIpcObject.floating);
        if (tiled.length === 0) {
            const m = Hyprland.focusedMonitor;
            const scale = m?.scale || 1;
            return { x: m?.x ?? 0, y: m?.y ?? 0, w: (m?.width ?? 1920) / scale, h: (m?.height ?? 1200) / scale };
        }
        const left = Math.min(...tiled.map(w => w.lastIpcObject.at[0]));
        const top = Math.min(...tiled.map(w => w.lastIpcObject.at[1]));
        return {
            x: left,
            y: top,
            w: Math.max(...tiled.map(w => w.lastIpcObject.at[0] + w.lastIpcObject.size[0])) - left,
            h: Math.max(...tiled.map(w => w.lastIpcObject.at[1] + w.lastIpcObject.size[1])) - top
        };
    }
    readonly property int mapHeight: Math.max(88, Math.min(232, Math.round(mapWidth * bounds.h / bounds.w)))

    readonly property var accents: Desktop.appColors(visibleWindows)

    function place(window: var): rect {
        const o = window?.lastIpcObject;
        if (!o?.size)
            return Qt.rect(0, 0, 40, 40);
        // Widen Hyprland's gaps to about 8px, but stay flush at the edges
        const cut = 3;
        const fx = (mapWidth + cut * 2) / bounds.w;
        const fy = (mapHeight + cut * 2) / bounds.h;
        const x1 = Math.round((o.at[0] - bounds.x) * fx - cut) + cut;
        const y1 = Math.round((o.at[1] - bounds.y) * fy - cut) + cut;
        const x2 = Math.round((o.at[0] + o.size[0] - bounds.x) * fx - cut) - cut;
        const y2 = Math.round((o.at[1] + o.size[1] - bounds.y) * fy - cut) - cut;
        const w = Math.max(Theme.tile, x2 - x1);
        const h = Math.max(Theme.tile, y2 - y1);
        return Qt.rect(Math.max(0, Math.min(x1, mapWidth - w)), Math.max(0, Math.min(y1, mapHeight - h)), w, h);
    }

    // The fill slides in from the workspace you left, and out towards the one you chose
    property real fillFrom: 0
    property real fillTo: 0

    function turn(on: bool, forwards: bool): void {
        if (on === active)
            return;
        active = on;
        slide.stop();
        if (on) {
            fillFrom = forwards ? 0 : 1;
            fillTo = fillFrom;
        }
        slide.from1 = on ? 0 : (forwards ? 1 : 0);
        slide.to1 = on ? 1 : slide.from1;
        slide.start();
    }

    function settle(on: bool): void {
        slide.stop();
        active = on;
        fillFrom = 0;
        fillTo = on ? 1 : 0;
    }

    ParallelAnimation {
        id: slide
        property real from1: 0
        property real to1: 1

        NumberAnimation {
            target: root
            property: "fillFrom"
            to: slide.from1
            duration: 220 * Theme.pace
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.outCurve
        }
        NumberAnimation {
            target: root
            property: "fillTo"
            to: slide.to1
            duration: 220 * Theme.pace
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.outCurve
        }
    }

    // As dots, they're small and the one you're on is long
    bare: Prefs.dots
    width: Prefs.dots ? (active ? 38 : 14) : Theme.tile
    Behavior on width {
        NumberAnimation {
            duration: 300 * Theme.pace
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.swingCurve
        }
    }
    upright: true
    steps: 4
    spanWidth: empty ? 136 : mapWidth
    spanHeight: Theme.tile + Theme.gap + (empty ? 88 : mapHeight)

    onClicked: special ? chosen() : Desktop.show(number)
    onOpenChanged: if (open) { Hyprland.refreshToplevels(); Desktop.refresh() }

    // Keep the map right if windows move while you're looking at it
    Connections {
        target: Hyprland
        enabled: root.open
        function onRawEvent(event: var): void {
            if (/^(openwindow|closewindow|movewindow|changefloatingmode|fullscreen)/.test(event.name))
                settleDown.restart();
        }
    }
    Timer {
        id: settleDown
        interval: 60
        onTriggered: Desktop.refresh()
    }

    component Face: Item {
        id: words
        property color color

        width: root.width
        height: root.height

        Label {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.empty ? 0 : -3
            visible: root.mark === "" || Prefs.numbers === "kanji"
            text: root.special && Prefs.numbers === "kanji" ? root.sign : root.special ? root.title.charAt(0).toUpperCase() : Prefs.numbers === "kanji" ? "一二三四五六七八九十".charAt(root.number - 1) : root.number
            color: words.color
        }
        Icon {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.empty ? 0 : -4
            visible: root.mark !== "" && Prefs.numbers !== "kanji"
            name: root.mark
            color: words.color
            size: 16
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            spacing: 3
            Repeater {
                model: Math.min(4, root.windows.length)
                Rectangle {
                    width: 5
                    height: 5
                    color: words.color
                }
            }
        }
    }

    face: [
        Rectangle {
            readonly property bool hollow: root.empty && !root.active && !root.urgent
            visible: Prefs.dots && (root.mark === "" || root.active || root.open)
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: root.open || root.active && root.mark !== "" ? 24 : 14
            color: hollow ? "transparent" : root.hue
            border.width: hollow ? Theme.stroke : 0
            border.color: Theme.idle
            Behavior on height { NumberAnimation { duration: 140 * Theme.pace; easing.type: Easing.OutQuad } }
        },
        // As dots, the icon is the dot
        Icon {
            anchors.centerIn: parent
            visible: Prefs.dots && root.mark !== ""
            name: root.mark
            color: root.active || root.open ? Theme.ink : root.hue
            size: 16
        },
        Rectangle {
            visible: !Prefs.dots
            anchors.fill: parent
            color: "transparent"
            border.width: Theme.stroke
            border.color: root.empty && !root.urgent ? Theme.idle : root.hue
        },
        Face {
            visible: !Prefs.dots
            color: Theme.paper
        },
        // The number is drawn twice so it stays readable while the fill slides past
        Item {
            visible: !Prefs.dots
            x: root.width * Math.min(root.fillFrom, root.fillTo)
            width: root.width * Math.abs(root.fillTo - root.fillFrom)
            height: root.height
            clip: true

            Rectangle {
                anchors.fill: parent
                color: root.hue
            }
            Face {
                x: -parent.x
                color: Theme.ink
            }
        },
        // Hovering floods it from the top, like every other tile
        Item {
            visible: !Prefs.dots
            width: root.width
            height: root.open || root.urgent ? root.height : 0
            clip: true
            Behavior on height {
                NumberAnimation { duration: 120 * Theme.pace; easing.type: Easing.OutQuad }
            }

            Rectangle {
                anchors.fill: parent
                color: root.hue
            }
            Face { color: Theme.ink }
        }
    ]

    Repeater {
        model: ScriptModel { values: root.visibleWindows }

        Block {
            id: win
            required property var modelData
            readonly property rect spot: root.place(modelData)
            readonly property string name: Desktop.appName(modelData)
            readonly property color accent: root.accents[name] ?? Theme.blue
            readonly property bool current: modelData?.activated ?? false
            readonly property bool wide: width >= 110
            readonly property bool tall: !wide && height >= 110

            section: root
            hinge: spot.x > 20 ? "left" : "top"
            step: Math.round(spot.x / 140) + Math.round(spot.y / 100)
            x: spot.x
            y: Theme.tile + Theme.gap + spot.y
            width: spot.width
            height: spot.height

            Rectangle {
                anchors.fill: parent
                color: win.current ? win.accent : Theme.smoke
            }
            Rectangle {
                width: Theme.tile
                height: Theme.tile
                color: win.accent

                Label {
                    anchors.centerIn: parent
                    text: win.name.charAt(0)
                    color: Theme.ink
                    font.pixelSize: 20
                    weight: 700
                }
            }
            Label {
                x: win.current ? 34 : 50
                width: parent.width - x - 8
                height: Theme.tile
                visible: win.wide
                verticalAlignment: Text.AlignVCenter
                text: win.name
                color: win.current ? Theme.ink : Theme.paper
                font.pixelSize: 15
                elide: Text.ElideRight
            }
            // No room across, so the name runs up the side like the volume levels
            Label {
                visible: win.tall
                x: (Theme.tile - height) / 2
                y: parent.height - 10
                width: parent.height - Theme.tile - 18
                transformOrigin: Item.TopLeft
                rotation: -90
                text: win.name
                color: win.current ? Theme.ink : Theme.paper
                font.pixelSize: 15
                elide: Text.ElideRight
            }
            Label {
                x: 12
                width: parent.width - 20
                visible: win.wide && win.height >= 72
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                text: win.modelData?.title ?? ""
                color: win.current ? Theme.ink : Theme.paper
                font.pixelSize: 13
                elide: Text.ElideRight
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.special ? root.chosen() : Desktop.jumpTo(win.modelData)
            }
        }
    }

    Block {
        section: root
        held: !root.empty
        y: Theme.tile + Theme.gap
        width: 136
        height: 88

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
            border.width: Theme.stroke
            border.color: Theme.idle
        }
        Label {
            anchors.centerIn: parent
            text: "Nothing here"
            font.pixelSize: 15
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Desktop.show(root.number)
        }
    }
}
