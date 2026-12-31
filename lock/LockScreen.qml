import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import qs.core
import qs.launcher
import qs.parts
import qs.services

// What you see while it's locked: your wallpaper, with a block of tiles in the middle.
// It only draws and takes typing. Whoever uses it decides what unlocking does.
Item {
    id: root

    property bool open: false
    required property Password password
    required property Finger finger
    // Shown in place of the usual prompt
    property string note: ""

    signal slept

    readonly property bool typed: input.text !== ""
    property bool failed: false

    // Everything's drawn for a 1440x900 screen, then sized to fit
    readonly property real fit: Math.max(0.4, Math.min(width / 1440, height / 900))

    onOpenChanged: {
        input.text = "";
        failed = false;
        if (open)
            input.forceActiveFocus();
    }
    Component.onCompleted: input.forceActiveFocus()

    Connections {
        target: root.password
        function onWrong(): void {
            root.failed = true;
            root.ripple();
            clearing.restart();
        }
    }
    // A finger it doesn't know leaves whatever you've typed alone
    Connections {
        target: root.finger
        function onWrong(): void {
            root.ripple();
        }
    }
    function ripple(): void {
        for (const child of blocks.children) {
            if (child instanceof Slab)
                child.flash();
        }
    }
    Timer {
        id: clearing
        interval: 650 * Theme.pace
        onTriggered: {
            input.text = "";
            root.failed = false;
        }
    }

    // With no pictures of its own, it borrows the one Caelestia has up
    FileView {
        id: saved
        path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/caelestia/wallpaper/path.txt`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.found = text().trim()
    }
    property string found: ""
    readonly property string picture: Wallpapers.picture || found

    Rectangle {
        anchors.fill: parent
        color: "#251650"
    }
    Image {
        anchors.fill: parent
        source: Wallpapers.look(root.picture)
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 2880
        asynchronous: true
    }
    // Clicking anywhere goes back to the password
    MouseArea {
        anchors.fill: parent
        onClicked: input.forceActiveFocus()
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    component Tile: Slab {
        open: root.open
    }
    component Glyph: Icon {
        steady: true
    }
    component LiveGlyph: LiveIcon {
        steady: true
        size: 24
    }
    component Fill: Rectangle {
        anchors.fill: parent
        color: Theme.smoke
    }
    component Edge: Rectangle {
        anchors.fill: parent
        color: Theme.smoke
        border.width: Theme.stroke
    }
    // A big word in the bottom left corner
    component Word: Label {
        x: 12
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 9
        width: parent.width - 20
        elide: Text.ElideRight
        color: Theme.ink
        font.pixelSize: 30
        weight: 700
    }

    Item {
        id: blocks
        anchors.centerIn: parent
        width: 22 * 48 - Theme.gap
        height: 12 * 48 - Theme.gap
        scale: root.fit

        Tile {
            column: 0; row: 0; across: 3; down: 2
            Fill { color: Theme.pink }
            Word {
                text: Qt.formatDate(clock.date, "dddd")
                // "Wednesday" is a squeeze
                font.pixelSize: text.length > 7 ? 24 : 30
            }
        }
        Tile {
            column: 3; row: 0; across: 2; down: 2
            Fill { color: Theme.orange }
            Word { text: clock.date.getDate(); font.pixelSize: 52; anchors.bottomMargin: 2 }
        }
        Tile {
            column: 0; row: 2; across: 5; down: 2
            Fill { color: Theme.yellow }
            Word { text: Qt.formatDate(clock.date, "MMMM"); font.pixelSize: 36 }
        }
        Tile {
            column: 0; row: 4; across: 3; down: 2
            Fill { color: Theme.green }
            Word {
                readonly property string login: Quickshell.env("USER") ?? ""
                text: Theme.me || login.charAt(0).toUpperCase() + login.slice(1)
            }
        }
        Tile {
            column: 3; row: 4; across: 2; down: 2
            Edge { border.color: Theme.blue }
            Label {
                x: 12
                y: 10
                font.pixelSize: 32
                weight: 700
                text: {
                    // Weeks belong to the year their Thursday is in
                    const day = new Date(Date.UTC(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate()));
                    day.setUTCDate(day.getUTCDate() + 4 - (day.getUTCDay() || 7));
                    return Math.ceil(((day - Date.UTC(day.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7);
                }
            }
            Label {
                x: 13
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                text: "Week"
                font.pixelSize: 15
            }
        }

        // The time. A digit folds over when it changes.
        Tile {
            column: 5; row: 0; across: 12; down: 6
            Fill { color: Theme.paper }
            Row {
                anchors.centerIn: parent
                Repeater {
                    model: 5
                    Label {
                        id: digit
                        required property int index
                        readonly property string now: Prefs.timeOf(clock.date, true).charAt(index)
                        property real lean: 0
                        onNowChanged: root.open ? over.restart() : text = now
                        Component.onCompleted: text = now
                        color: Theme.ink
                        font.pixelSize: 204
                        weight: 700
                        transform: Rotation {
                            origin.x: digit.width / 2
                            origin.y: digit.height / 2
                            axis { x: 1; y: 0; z: 0 }
                            angle: digit.lean
                        }
                        SequentialAnimation {
                            id: over
                            NumberAnimation { target: digit; property: "lean"; to: 90; duration: 160 * Theme.pace; easing.type: Easing.InQuad }
                            ScriptAction { script: { digit.text = digit.now; digit.lean = -90; } }
                            NumberAnimation { target: digit; property: "lean"; to: 0; duration: 340 * Theme.pace; easing.type: Easing.OutBack }
                        }
                    }
                }
            }
        }

        // How many, and from which apps. Never what they say.
        Tile {
            column: 17; row: 0; across: 5; down: 4
            Fill { color: Theme.violet }
            Label {
                x: 14
                y: 0
                text: Notices.list.length
                color: Theme.ink
                font.pixelSize: 112
                weight: 700
            }
            Glyph {
                anchors.right: parent.right
                anchors.rightMargin: 14
                y: 14
                size: 30
                name: "bell"
                color: Theme.ink
            }
            Label {
                x: 16
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                width: parent.width - 28
                elide: Text.ElideRight
                color: Theme.ink
                text: {
                    const counts = {};
                    for (const notice of Notices.list) {
                        const app = notice.appName || "Other";
                        counts[app] = (counts[app] ?? 0) + 1;
                    }
                    return Object.entries(counts).sort((a, b) => b[1] - a[1]).map(([app, n]) => `${n} ${app}`).join(", ") || "Nothing new";
                }
            }
        }
        Tile {
            id: power
            readonly property var device: UPower.displayDevice
            readonly property bool there: device?.isLaptopBattery ?? false
            readonly property real charge: there ? device.percentage : 1
            readonly property bool low: there && UPower.onBattery && charge <= 0.15
            column: 17; row: 4; across: 3; down: 2
            Fill {}
            Rectangle {
                width: parent.width * power.charge
                height: parent.height
                color: power.low ? Theme.red : UPower.onBattery ? Theme.yellow : Theme.green
            }
            Glyph {
                x: 12
                y: 12
                size: 24
                visible: !power.there
                name: "bolt"
                color: Theme.ink
            }
            LiveGlyph {
                x: 12
                y: 12
                visible: power.there
                kind: "battery"
                level: power.charge
                charging: power.device?.state === UPowerDeviceState.Charging
                color: power.charge > 0.25 ? Theme.ink : Theme.paper
            }
            Word {
                text: power.there ? Math.round(power.charge * 100) : "Mains"
                font.pixelSize: 36
                anchors.bottomMargin: 4
                color: power.charge > 0.4 ? Theme.ink : Theme.paper
            }
        }
        Tile {
            readonly property bool on: Wifi.connected !== null
            id: network
            column: 20; row: 4; across: 2; down: 2
            Edge {
                color: network.on ? Theme.green : Theme.smoke
                border.width: network.on ? 0 : Theme.stroke
                border.color: Theme.idle
            }
            LiveGlyph { x: 12; y: 12; kind: "wifi"; level: network.on ? Wifi.bars(Wifi.connected) / 4 : 1; color: network.on ? Theme.ink : Theme.paper }
            Word {
                text: Wifi.connected?.name ?? "Off"
                color: network.on ? Theme.ink : Theme.paper
                font.pixelSize: 16
                weight: 600
            }
        }

        Tile {
            column: 0; row: 6; across: 9; down: 4
            Sky {
                anchors.fill: parent
                kind: Weather.now.kind
                playing: root.open
            }
            Rectangle {
                y: 88
                width: Math.max(168, headline.implicitWidth + 28)
                height: 96
                color: Theme.smoke
                Label {
                    x: 14
                    y: 2
                    text: Weather.ready ? `${Weather.degrees(Weather.now.temp)}` : "..."
                    font.pixelSize: 52
                    weight: 700
                }
                Label {
                    id: headline
                    x: 14
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 9
                    text: Weather.days[0]?.headline ?? "Getting the forecast"
                }
            }
        }

        Tile {
            column: 9; row: 6; across: 9; down: 4
            Fill {}
            Cover {
                width: 184
                height: 184
                source: Media.art
            }
            Label {
                x: 200
                y: 14
                width: parent.width - x - 14
                text: Media.player ? Media.title : "Nothing playing"
                font.pixelSize: 26
                weight: 700
                elide: Text.ElideRight
            }
            Label {
                x: 200
                y: 52
                width: parent.width - x - 14
                text: Media.artist
                elide: Text.ElideRight
            }
            Row {
                x: 200
                y: 128
                spacing: Theme.gap
                visible: Media.player !== null
                Repeater {
                    model: [["back", "canGoPrevious"], ["", ""], ["skip", "canGoNext"]]
                    Rectangle {
                        id: key
                        required property var modelData
                        readonly property bool main: modelData[0] === ""
                        readonly property bool usable: main || (Media.player?.[modelData[1]] ?? false)
                        width: 56
                        height: Theme.tile
                        color: main ? Theme.pink : press.containsPress ? Theme.idle : Theme.smoke
                        Glyph {
                            anchors.centerIn: parent
                            name: key.main ? (Media.playing ? "pause" : "play") : key.modelData[0]
                            color: key.main ? Theme.ink : Theme.paper
                            opacity: key.usable ? 1 : 0.3
                        }
                        MouseArea {
                            id: press
                            anchors.fill: parent
                            enabled: key.usable
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const player = Media.player;
                                if (key.main)
                                    player?.togglePlaying();
                                else if (key.modelData[0] === "back")
                                    player?.previous();
                                else
                                    player?.next();
                            }
                        }
                    }
                }
            }
            Rectangle {
                x: 184
                anchors.bottom: parent.bottom
                width: (parent.width - 184) * Media.progress
                height: 6
                color: Theme.pink
            }
        }

        Tile {
            id: volume
            readonly property bool muted: Audio.muted(Audio.sink)
            readonly property real level: muted ? 0 : Math.min(1, Audio.level(Audio.sink))
            column: 18; row: 6; across: 2; down: 4
            Fill {}
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: parent.height * volume.level
                color: Theme.blue
            }
            LiveGlyph {
                x: 12
                y: 14
                kind: "volume"
                level: volume.level
                muted: volume.muted
                color: volume.level > 0.85 ? Theme.ink : Theme.paper
            }
            Word {
                text: volume.muted ? "off" : Math.round(Audio.level(Audio.sink) * 100)
                font.pixelSize: 36
                anchors.bottomMargin: 5
                color: volume.level > 0.18 ? Theme.ink : Theme.paper
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.SizeVerCursor
                function set(y: real): void {
                    Audio.setLevel(Audio.sink, 1 - y / height);
                }
                onPressed: mouse => set(mouse.y)
                onPositionChanged: mouse => set(mouse.y)
                onWheel: wheel => Audio.setLevel(Audio.sink, Audio.level(Audio.sink) + wheel.angleDelta.y / 120 * 0.05)
            }
        }
        Tile {
            column: 20; row: 6; across: 2; down: 4
            Edge { border.color: Theme.orange }
            Glyph { x: 13; y: 15; size: 24; name: "moon" }
            Word { text: "Sleep"; color: Theme.paper; font.pixelSize: 17; weight: 600; anchors.bottomMargin: 12 }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.slept()
            }
        }

        // The password. A square lights for each letter.
        Tile {
            id: strip
            column: 0; row: 10; across: 22; down: 2
            Fill {}
            Rectangle {
                width: 88
                height: 88
                color: Theme.violet
                Glyph { anchors.centerIn: parent; size: 36; name: "lock"; color: Theme.ink }
            }
            Label {
                x: 106
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                visible: !root.typed
                text: root.note || root.password.trouble || (root.finger.ready ? "Type your password or touch the reader" : "Type your password")
                font.pixelSize: 22
            }
            Repeater {
                // Long passwords get smaller squares
                model: Math.max(14, Math.min(60, input.length))
                Rectangle {
                    id: square
                    required property int index
                    readonly property bool lit: index < input.length
                    readonly property real pitch: Math.min(56, (strip.width - (root.finger.ready ? 212 : 116)) / Math.max(1, input.length))
                    property real fold: lit ? 1 : 0
                    Behavior on fold {
                        NumberAnimation { duration: 200 * Theme.pace; easing.type: Easing.OutBack }
                    }
                    x: 104 + index * pitch
                    y: (parent.height - height) / 2
                    width: pitch - Math.min(8, pitch / 4)
                    height: 48
                    visible: fold > 0
                    color: root.failed ? Theme.red : [Theme.pink, Theme.orange, Theme.yellow, Theme.green, Theme.blue, Theme.violet][index % 6]
                    // Squashed flat from the top
                    transform: Scale { yScale: square.fold }
                    // A pulse runs along them while it's checking
                    SequentialAnimation on opacity {
                        running: root.password.checking && square.lit
                        loops: Animation.Infinite
                        alwaysRunToEnd: true
                        PauseAnimation { duration: 40 * Math.min(12, square.index) }
                        NumberAnimation { to: 0.3; duration: 180 }
                        NumberAnimation { to: 1; duration: 180 }
                        PauseAnimation { duration: 40 * (12 - Math.min(12, square.index)) }
                    }
                }
            }
            // Folds in once the fingerprint reader is listening
            Rectangle {
                id: reader
                property real fold: root.finger.ready ? 1 : 0
                Behavior on fold {
                    NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic }
                }
                anchors.right: parent.right
                width: 88
                height: 88
                visible: fold > 0
                color: Theme.green
                transform: Scale { yScale: reader.fold }
                Glyph { anchors.centerIn: parent; size: 40; name: "finger"; color: Theme.ink }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: input.forceActiveFocus()
            }
        }
    }

    // Takes the typing, but never shows it
    TextInput {
        id: input
        width: 1
        height: 1
        opacity: 0
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        readOnly: !root.open || root.password.checking || root.failed
        onAccepted: {
            if (root.open && !root.failed)
                root.password.check(text);
        }
        Keys.onEscapePressed: if (!readOnly) text = ""
    }
}
