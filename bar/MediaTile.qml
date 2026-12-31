import Quickshell
import QtQuick
import qs.core
import qs.lock
import qs.parts
import qs.services

Section {
    id: root

    readonly property var barColors: [Theme.pink, Theme.orange, Theme.yellow, Theme.green, Theme.blue, Theme.violet]

    // What the title says. It folds away, changes, and folds back.
    property string title: Media.title
    property string artist: Media.artist
    property bool turning: false
    readonly property string track: Media.title + "\n" + Media.artist

    key: "media"
    width: 184
    spill: "shift"
    upright: true
    steps: 9
    spanWidth: 472
    spanHeight: deepest

    // Where the equalizer starts, below the row of apps when there is one
    readonly property int lower: Media.players.length > 1 ? 352 : 304
    readonly property int depth: lower + 184 + (!Theme.lyrics ? 0 : Lyrics.state === "found" ? 144 : 48)
    // Never shrinks while it's open, so it can't close under the mouse
    property int deepest: depth
    onDepthChanged: deepest = open ? Math.max(deepest, depth) : depth

    // Goes to the app that's playing. If it's in a special workspace, that opens.
    readonly property var home: Media.player ? Desktop.windowOf([Media.player.desktopEntry, Media.player.identity]) : null
    readonly property bool visitable: home !== null || (Media.player?.canRaise ?? false)
    function visit(): void {
        // The app knows best which of its windows is playing, unless it's tucked away
        if (home && (Desktop.tucked(home) || !Media.player.canRaise))
            Desktop.jumpTo(home);
        else if (Media.player?.canRaise)
            Media.player.raise();
    }

    onClicked: Media.player?.togglePlaying()
    onMiddleClicked: visit()
    onOpenChanged: {
        Media.opened += open ? 1 : -1;
        Effects.listening = open;
        deepest = depth;
    }

    Component.onCompleted: {
        // Drop the bindings, so a new track can wait for the fold
        title = Media.title;
        artist = Media.artist;
    }
    onTrackChanged: {
        restart();
        turning = true;
        swap.restart();
    }
    Timer {
        id: swap
        interval: Theme.closeTime + root.steps * Theme.closeStep + 20
        onTriggered: {
            root.title = Media.title;
            root.artist = Media.artist;
            root.turning = false;
        }
    }

    // Paused counts as off, so it drops back to a frame
    face: [
        MeterFace {
            section: root
            icon: "music"
            value: Media.progress
            color: Theme.pink
            off: !Media.playing
        },
        Item {
            id: stage
            x: Theme.tile
            width: parent.width - x
            height: parent.height
            clip: true

            Flip {
                x: 6
                width: parent.width - 12
                height: parent.height
                text: root.act === "lyrics" ? root.phrase : Media.title
                color: root.open ? Theme.ink : Theme.paper
                opacity: root.act === "bars" ? 0 : 1
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 200 * Theme.pace } }
            }
            // The same bars as inside, small enough for the tile
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                height: 28
                spacing: 2
                opacity: root.act === "bars" ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 200 * Theme.pace } }
                Repeater {
                    model: Media.bars
                    Rectangle {
                        required property int index
                        anchors.bottom: parent.bottom
                        width: 4
                        height: 2 + (Media.levels[index] ?? 0) * 26
                        color: root.barColors[Math.floor(index * 6 / Media.bars)]
                    }
                }
            }
        }
    ]

    // What the tile shows while music plays: the title, then the words, then the bars
    property string turnTo: "title"
    readonly property bool lively: Theme.lively && Media.playing && !open && visible && !Locker.away
    readonly property bool wordy: Lyrics.state === "found" && Lyrics.synced
    readonly property string act: {
        if (!lively || turnTo === "title")
            return "title";
        // Bars fill in for the parts nobody's singing
        return turnTo === "lyrics" && wordy && phrase !== "" ? "lyrics" : Media.cavaMissing ? "title" : "bars";
    }
    onLivelyChanged: restart()
    function restart(): void {
        turnTo = "title";
        rounds.interval = 7000;
        rounds.restart();
    }
    Timer {
        id: rounds
        running: root.lively
        repeat: true
        onTriggered: {
            const order = root.wordy ? ["title", "lyrics", "bars"] : ["title", "bars"];
            root.turnTo = order[(order.indexOf(root.turnTo) + 1) % order.length];
            interval = { title: 6000, lyrics: 26000, bars: 11000 }[root.turnTo];
        }
    }

    // Whether the bars are on screen, here or inside
    readonly property bool watching: open || (lively && act === "bars")
    onWatchingChanged: Media.watchers += watching ? 1 : -1
    Component.onDestruction: {
        if (watching)
            Media.watchers--;
        if (open)
            Media.opened--;
    }

    // The line being sung, broken into pieces that fit, each on for its share of the time
    FontMetrics {
        id: ruler
        font.family: Theme.font
        font.pixelSize: 17
        font.weight: 600
    }
    readonly property var pieces: {
        const line = Lyrics.lines[Lyrics.current];
        if (!wordy || !line || line.text === "...")
            return [];
        const parts = [];
        for (const word of line.text.split(/\s+/)) {
            const longer = parts.length > 0 ? `${parts[parts.length - 1]} ${word}` : word;
            if (parts.length > 0 && ruler.advanceWidth(longer) <= width - Theme.tile - 16)
                parts[parts.length - 1] = longer;
            else
                parts.push(word);
        }
        return parts;
    }
    readonly property string phrase: {
        if (pieces.length === 0)
            return "";
        const line = Lyrics.lines[Lyrics.current];
        const next = Lyrics.lines[Lyrics.current + 1]?.at ?? line.at + 5;
        // Sung at a normal pace, then held until the next line, unless that's ages away
        const sung = Math.min(next - line.at, pieces.length * 1.7);
        const along = Media.position + 0.2 - line.at;
        if (along > sung + 5)
            return "";
        return pieces[Math.max(0, Math.min(pieces.length - 1, Math.floor(along / sung * pieces.length)))];
    }

    Block {
        section: root
        hinge: "stretch"
        y: Theme.tile
        width: root.width
        height: 192

        Cover {
            anchors.fill: parent
            source: Media.art
        }
        MouseArea {
            anchors.fill: parent
            enabled: root.visitable
            cursorShape: Qt.PointingHandCursor
            onClicked: root.visit()
        }
    }

    component Control: Block {
        id: control
        property string icon
        property bool lit: false
        property bool usable: true
        signal pressed

        section: root
        y: 240
        width: 56
        height: 56

        Rectangle {
            anchors.fill: parent
            color: control.lit ? Theme.pink : press.containsPress ? Theme.idle : Theme.smoke
        }
        Icon {
            anchors.centerIn: parent
            size: 24
            name: control.icon
            color: control.lit ? Theme.ink : Theme.paper
            opacity: control.usable ? 1 : 0.3
        }
        MouseArea {
            id: press
            anchors.fill: parent
            enabled: control.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: control.pressed()
        }
    }

    Control {
        step: 1
        icon: "back"
        usable: Media.player?.canGoPrevious ?? false
        onPressed: Media.player.previous()
    }
    Control {
        step: 2
        x: 64
        lit: true
        icon: Media.playing ? "pause" : "play"
        onPressed: Media.player?.togglePlaying()
    }
    Control {
        step: 3
        x: 128
        icon: "skip"
        usable: Media.player?.canGoNext ?? false
        onPressed: Media.player.next()
    }

    Block {
        section: root
        hinge: "left"
        step: 1
        held: root.turning
        x: 192
        y: 48
        width: 280
        height: 88

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Label {
            x: 14
            y: 14
            width: parent.width - 28
            text: root.title
            font.pixelSize: 22
            weight: 700
            elide: Text.ElideRight
        }
        Label {
            x: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            width: parent.width - 28
            text: root.artist || Media.player?.identity || ""
            font.pixelSize: 16
            elide: Text.ElideRight
        }
        MouseArea {
            anchors.fill: parent
            enabled: root.visitable
            cursorShape: Qt.PointingHandCursor
            onClicked: root.visit()
        }
    }

    // Drag to move through the track
    Block {
        id: seeker
        section: root
        step: 2
        x: 192
        y: 144
        width: 280
        height: Theme.tile

        readonly property bool known: Media.length > 0
        readonly property real shown: drag.pressed ? drag.at : Media.progress

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Times { color: Theme.paper }
        Item {
            width: parent.width * seeker.shown * seeker.landed
            height: parent.height
            clip: true

            Rectangle {
                anchors.fill: parent
                color: Theme.pink
            }
            Times { color: Theme.ink }
        }

        component Times: Item {
            id: times
            property color color
            width: seeker.width
            height: seeker.height

            Label {
                x: 14
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: seeker.known ? Media.clock(seeker.shown * Media.length) : "Live"
                color: times.color
                font.pixelSize: 16
            }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: 14
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: seeker.known ? Media.clock(Media.length) : ""
                color: times.color
                font.pixelSize: 16
            }
        }

        MouseArea {
            id: drag
            property real at: 0

            anchors.fill: parent
            enabled: seeker.known && (Media.player?.canSeek ?? false)
            cursorShape: Qt.SizeHorCursor
            preventStealing: true
            onPressed: mouse => at = Math.max(0, Math.min(1, mouse.x / width))
            onPositionChanged: mouse => at = Math.max(0, Math.min(1, mouse.x / width))
            onReleased: Media.seek(at)
        }
    }

    // Bass on the left, treble on the right
    Block {
        section: root
        step: 3
        x: 192
        y: 192
        width: 280
        height: 104

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Row {
            x: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            height: 84
            spacing: 4
            visible: !Media.cavaMissing

            Repeater {
                model: Media.bars

                Rectangle {
                    required property int index
                    anchors.bottom: parent.bottom
                    width: 8
                    height: 4 + (Media.levels[index] ?? 0) * 80
                    color: root.barColors[Math.floor(index * 6 / Media.bars)]
                }
            }
        }
        Label {
            anchors.centerIn: parent
            visible: Media.cavaMissing
            text: "Install cava to see the bars"
            font.pixelSize: 16
        }
    }

    // Only when more than one app has something to play
    Repeater {
        model: ScriptModel { values: Media.players.length > 1 ? Media.players.slice(0, 9) : [] }

        Block {
            id: source
            required property var modelData
            required property int index
            readonly property bool current: modelData === Media.player

            section: root
            step: 4 + Math.min(index, 2)
            x: index * 48
            y: 304
            width: Theme.tile
            height: Theme.tile

            Rectangle {
                anchors.fill: parent
                color: source.current ? Theme.pink : Theme.smoke
                border.width: source.current ? 0 : Theme.stroke
                border.color: Theme.idle
                Behavior on color { ColorAnimation { duration: 120 * Theme.pace } }
            }
            Label {
                anchors.centerIn: parent
                text: (source.modelData?.identity ?? "?").charAt(0).toUpperCase()
                color: source.current ? Theme.ink : Theme.paper
                font.pixelSize: 20
                weight: 700
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Media.pick(source.modelData)
            }
        }
    }

    // Easy Effects: on or off, which preset, and back to flat
    component Key: Block {
        id: key
        property string icon
        property bool lit: false
        property bool usable: true
        signal pressed

        section: root
        y: root.lower
        width: Theme.tile
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: key.lit ? Theme.pink : touch.containsPress ? Theme.idle : Theme.smoke
            Behavior on color { ColorAnimation { duration: 120 * Theme.pace } }
        }
        Icon {
            x: 10
            y: 10
            name: key.icon
            color: key.lit ? Theme.ink : Theme.paper
            opacity: key.usable ? 1 : 0.3
        }
        MouseArea {
            id: touch
            anchors.fill: parent
            enabled: key.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: key.pressed()
        }
    }

    Key {
        step: 4
        icon: "sliders"
        lit: Effects.on
        usable: Effects.ready
        onPressed: Effects.toggle()
    }
    Key {
        step: 5
        x: 48
        icon: "previous"
        usable: Effects.connected && Effects.presets.length > 1
        onPressed: Effects.step(-1)
    }
    Block {
        section: root
        step: 5
        x: 96
        y: root.lower
        width: 280
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        // The preset, or the band under the mouse
        Label {
            x: 14
            width: parent.width - 28 - gain.width
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: curve.bandName || Effects.preset || "Equalizer"
            font.pixelSize: 16
            elide: Text.ElideRight
        }
        Label {
            id: gain
            anchors.right: parent.right
            anchors.rightMargin: 14
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: curve.bandGain
            font.pixelSize: 16
        }
    }
    Key {
        step: 6
        x: 384
        icon: "next"
        usable: Effects.connected && Effects.presets.length > 1
        onPressed: Effects.step(1)
    }
    Key {
        step: 6
        x: 432
        icon: "flat"
        usable: Effects.ready && Effects.gains.some(g => g !== 0)
        onPressed: Effects.flatten()
    }
    Curve {
        id: curve
        section: root
        step: 7
        y: root.lower + 48
    }

    // One line of news until there are lyrics, then the lyrics unfold in its place
    Block {
        section: root
        step: 8
        held: !Theme.lyrics || Lyrics.state === "found"
        y: root.lower + 192
        width: 472
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Label {
            x: 14
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: ({
                looking: "Looking for lyrics",
                instrumental: "Instrumental",
                failed: "Couldn't reach the lyrics library"
            })[Lyrics.state] ?? "No lyrics for this one"
            font.pixelSize: 16
        }
    }
    Verses {
        section: root
        step: 8
        y: root.lower + 192
    }
}
