import QtQuick
import qs.core
import qs.lock
import qs.parts
import qs.services

// The weather. The tile says what's coming, the window shows it,
// and hovering a day of the week turns everything above it into that day.
Section {
    id: root

    property int chosen: 0
    readonly property var day: Weather.days[chosen] ?? null
    readonly property bool today: chosen === 0

    readonly property string kind: today ? Weather.now.kind : day?.kind ?? "cloud"
    readonly property string picture: today ? Weather.now.sky : kind
    readonly property color hue: showing.hue

    // Mostly what's coming. Now and then, something else for a few seconds.
    readonly property var facts: {
        const main = { icon: Weather.icon(Weather.soonKind), text: Weather.ready ? Weather.soon : "...", hue: Weather.hue(Weather.soonKind) };
        const next = Weather.days[1];
        if (!next)
            return [main];
        return [main,
            { icon: Weather.icon(Weather.now.kind), text: `${Weather.degrees(Weather.now.temp)} now`, hue: Weather.hue(Weather.now.kind) },
            { icon: "thermometer", text: `Feels ${Weather.degrees(Weather.now.feels)}`, hue: Theme.orange },
            { icon: "wind", text: Weather.speed(Weather.now.wind), hue: Theme.green },
            { icon: "sunset", text: `Sets ${Weather.days[0].sunset}`, hue: Theme.violet },
            { icon: Weather.icon(next.kind), text: `${next.name} ${Weather.degrees(next.highest)}`, hue: Weather.hue(next.kind) }
        ].filter((fact, i) => i === 0 || fact.text !== main.text && fact.text !== `${main.text} now`);
    }
    property int fact: 0
    property int last: 0
    readonly property var showing: facts[fact] ?? facts[0]

    Timer {
        running: Theme.lively && !root.open && root.visible && root.facts.length > 1 && !Locker.away
        interval: root.fact === 0 ? 24000 : 6000
        repeat: true
        onTriggered: {
            if (root.fact !== 0) {
                root.fact = 0;
                return;
            }
            root.last = root.last % (root.facts.length - 1) + 1;
            root.fact = root.last;
        }
    }

    key: "weather"
    width: 136
    upright: true
    steps: 12
    spanWidth: 520
    spanHeight: Weather.ready ? 592 : 88

    onClicked: Weather.refresh()
    onOpenChanged: {
        if (open) {
            fact = 0;
            Weather.freshen();
        } else
            back.restart();
    }
    Timer {
        id: back
        interval: 260 * Theme.pace
        onTriggered: if (!root.open) root.chosen = 0
    }

    face: Item {
        anchors.fill: parent

        Rectangle {
            width: Theme.tile
            height: Theme.tile
            color: root.hue
            Behavior on color { ColorAnimation { duration: 300 * Theme.pace } }
        }
        Rectangle {
            width: parent.width
            height: root.open ? parent.height : 0
            color: root.hue
            Behavior on height { NumberAnimation { duration: 120 * Theme.pace; easing.type: Easing.OutQuad } }
        }
        Icon {
            x: 10
            y: 10
            name: root.showing.icon
            color: Theme.ink
        }
        Flip {
            x: Theme.tile + 4
            width: parent.width - x - 4
            height: parent.height
            text: root.showing.text
            color: root.open ? Theme.ink : Theme.paper
        }
    }

    Block {
        section: root
        held: Weather.ready
        y: 48
        width: 328
        height: Theme.tile
        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Label {
            x: 14
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: Weather.failed ? "Couldn't reach the forecast" : "Getting the forecast"
        }
    }

    // The window. A new sky rolls down over the old one.
    Block {
        section: root
        hinge: "stretch"
        held: !Weather.ready
        y: 48
        width: 328
        height: 232

        Sky {
            id: under
            anchors.fill: parent
            playing: root.open && roll.running
        }
        Item {
            id: blind
            width: parent.width
            height: 232
            clip: true
            Sky {
                id: over
                width: 328
                height: 232
                playing: root.open
            }
        }
        Connections {
            target: root
            function onPictureChanged(): void {
                under.kind = over.kind;
                blind.height = 0;
                over.kind = root.picture;
                roll.restart();
            }
        }
        Component.onCompleted: over.kind = root.picture
        NumberAnimation {
            id: roll
            target: blind
            property: "height"
            to: 232
            duration: Theme.stretchTime
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.outCurve
        }

        Rectangle {
            visible: Weather.city !== ""
            width: place.implicitWidth + 24
            height: 32
            color: Theme.smoke
            Label {
                id: place
                x: 12
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: Weather.city
                font.pixelSize: 15
            }
        }
        Rectangle {
            y: 128
            width: Math.max(136, reading.implicitWidth + 28, sky.implicitWidth + 28)
            height: 104
            color: Theme.smoke
            Label {
                id: reading
                x: 14
                y: 4
                text: Weather.degrees(root.today ? Weather.now.temp : root.day?.highest ?? 0)
                font.pixelSize: 58
                weight: 700
            }
            Label {
                id: sky
                x: 14
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 9
                text: Weather.words(root.kind)
            }
        }
    }

    Block {
        id: news
        readonly property color hue: root.day?.kindSaid ? Weather.hue(root.day.kindSaid) : Theme.green
        section: root
        hinge: "left"
        held: !Weather.ready
        step: 1
        x: 336
        y: 48
        width: 184
        height: 88
        Rectangle {
            anchors.fill: parent
            color: news.hue
            Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
        }
        Label {
            x: 14
            y: 12
            width: parent.width - 24
            text: root.day?.headline ?? ""
            color: Theme.ink
            font.pixelSize: 22
            weight: 700
            elide: Text.ElideRight
        }
        Label {
            x: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            width: parent.width - 24
            text: root.day?.detail ?? ""
            color: Theme.ink
            font.pixelSize: 16
            elide: Text.ElideRight
        }
    }

    component Fact: Block {
        id: fact
        property string icon
        property color hue
        property string name
        property string value
        section: root
        hinge: "left"
        held: !Weather.ready
        x: 336
        width: 184
        height: Theme.tile
        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Rectangle {
            width: Theme.tile
            height: Theme.tile
            color: fact.hue
        }
        Icon {
            x: 10
            y: 10
            name: fact.icon
            color: Theme.ink
        }
        Label {
            x: 52
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: fact.name
            font.pixelSize: 16
        }
        Label {
            anchors.right: parent.right
            anchors.rightMargin: 12
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: fact.value
            font.pixelSize: 16
        }
    }
    Fact {
        step: 2
        y: 144
        icon: "thermometer"
        hue: Theme.orange
        name: root.today ? "Feels like" : "Lowest"
        value: Weather.degrees(root.today ? Weather.now.feels : root.day?.lowest ?? 0)
    }
    Fact {
        step: 3
        y: 192
        icon: "wind"
        hue: Theme.green
        name: "Wind"
        value: Weather.speed(root.today ? Weather.now.wind : root.day?.wind ?? 0)
    }
    Fact {
        step: 4
        y: 240
        icon: "sunset"
        hue: Theme.violet
        name: "Sunset"
        value: root.day?.sunset ?? ""
    }

    // Hours. The blue is the chance of rain.
    Repeater {
        model: 11
        Block {
            id: hour
            required property int index
            readonly property var info: root.day?.hours[index] ?? null
            section: root
            held: !Weather.ready
            step: 2 + Math.floor(index / 2)
            x: index * 48
            y: 288
            width: Theme.tile
            height: 88
            Rectangle {
                anchors.fill: parent
                color: Theme.smoke
            }
            Rectangle {
                width: parent.width
                height: parent.height * (hour.info?.chance ?? 0) / 100 * hour.landed
                anchors.bottom: parent.bottom
                color: Theme.blue
                opacity: 0.6
                Behavior on height {
                    enabled: hour.landed === 1
                    NumberAnimation { duration: 300 * Theme.pace; easing.type: Easing.OutCubic }
                }
            }
            Label {
                y: 8
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: hour.info ? Weather.degrees(hour.info.temp) : ""
                font.pixelSize: 18
                weight: 700
            }
            Label {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: hour.info?.label ?? ""
                font.pixelSize: 14
            }
        }
    }

    Repeater {
        model: Weather.days.length
        DayTile {
            required property int index
            section: root
            step: 6 + Math.floor(index / 2)
            day: Weather.days[index] ?? ({ name: "", kind: "cloud", high: 0, low: 0, highest: 0, lowest: 0, rain: 0, wind: 0 })
            chosen: root.chosen === index
            coldest: Math.min(...Weather.days.map(d => d.low))
            hottest: Math.max(...Weather.days.map(d => d.high))
            x: index * 56 + (index > root.chosen ? 136 : 0)
            y: 384
            width: chosen ? 184 : 48
            onPicked: root.chosen = index
        }
    }
}
