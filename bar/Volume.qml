import Quickshell
import QtQuick
import qs.core
import qs.parts
import qs.services

// The tile is only an icon, filled to the level. The mixer underneath is wider,
// and lines up with its right hand edge.
Section {
    id: root

    readonly property var node: Audio.sink
    readonly property real level: Audio.level(node)
    readonly property bool muted: Audio.muted(node)
    readonly property bool loud: level > 1.005
    readonly property color accent: loud ? Theme.red : Theme.blue

    readonly property int dropHeight: 336
    readonly property int pitch: Theme.tile + Theme.gap
    readonly property int meterWidth: 104
    readonly property int mixerX: width - meterWidth
    readonly property int outputsX: mixerX + meterWidth + Theme.gap + appList.count * pitch
    readonly property var appColors: [Theme.pink, Theme.green, Theme.orange, Theme.violet]

    key: "volume"
    width: Theme.tile
    spill: "mirror"
    steps: appList.count + outputList.count + 1
    spanLeft: mixerX
    spanWidth: outputsX - mixerX + (outputList.count > 0 ? 88 : -Theme.gap)
    spanHeight: Theme.tile + dropHeight

    // The strip on the side would only repeat what the mixer says
    onOpenChanged: Levels.quiet = open

    onClicked: Audio.toggleMute(node)
    onScrolled: steps => Audio.setLevel(node, level + steps * 0.05)

    face: [
        Rectangle {
            anchors.fill: parent
            visible: root.muted
            color: "transparent"
            border.width: Theme.stroke
            border.color: Theme.idle
        },
        Rectangle {
            id: fill
            anchors.bottom: parent.bottom
            width: parent.width
            height: root.open ? parent.height : root.muted ? 0 : Math.round(parent.height * Math.min(1, root.level))
            color: root.accent
            Behavior on height { NumberAnimation { duration: 160 * Theme.pace; easing.type: Easing.OutQuad } }
        },
        // Drawn twice, light on the empty part and dark on the fill, so it shows up on both
        LiveIcon {
            anchors.centerIn: parent
            kind: "volume"
            level: root.level
            muted: root.muted
            color: Theme.paper
        },
        Item {
            anchors.bottom: parent.bottom
            width: parent.width
            height: fill.height
            visible: height > 0
            clip: true
            // The same place as the one above, measured from the bottom of the tile
            Rectangle {
                anchors.bottom: parent.bottom
                width: Theme.tile
                height: Theme.tile
                color: root.accent
                LiveIcon {
                    anchors.centerIn: parent
                    kind: "volume"
                    level: root.level
                    muted: root.muted
                    color: Theme.ink
                }
            }
        }
    ]

    Block {
        id: master
        section: root
        hinge: "stretch"
        x: root.mixerX
        y: Theme.tile
        width: root.meterWidth
        height: root.dropHeight

        Level {
            anchors.fill: parent
            big: true
            value: root.level
            muted: root.muted
            landed: master.landed
            color: root.accent
            onMoved: value => Audio.setLevel(root.node, value)
            onMuteToggled: Audio.toggleMute(root.node)
        }
    }

    // One column per app that's playing something
    Repeater {
        id: appList
        model: ScriptModel { values: Audio.apps.slice(0, 4) }

        Block {
            id: app
            required property var modelData
            required property int index
            readonly property color accent: root.appColors[index % root.appColors.length]
            readonly property string name: Audio.appName(modelData)
            readonly property bool muted: Audio.muted(modelData)

            section: root
            step: index + 1
            x: root.width + Theme.gap + index * root.pitch
            y: root.pitch
            width: Theme.tile
            height: root.dropHeight - Theme.gap

            Rectangle {
                width: Theme.tile
                height: Theme.tile
                color: app.muted ? Theme.smoke : app.accent
                border.width: app.muted ? Theme.stroke : 0
                border.color: Theme.idle

                Label {
                    anchors.centerIn: parent
                    text: app.name.charAt(0).toUpperCase()
                    color: app.muted ? Theme.paper : Theme.ink
                    font.pixelSize: 20
                    weight: 700
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Audio.toggleMute(app.modelData)
                }
            }
            Level {
                y: Theme.tile
                width: parent.width
                height: parent.height - Theme.tile
                name: app.name
                value: Audio.level(app.modelData)
                muted: app.muted
                landed: app.landed
                color: app.accent
                onMoved: value => Audio.setLevel(app.modelData, value)
                onMuteToggled: Audio.toggleMute(app.modelData)
            }
        }
    }

    // Where the sound goes. The one in use is a tile, the rest are frames.
    Repeater {
        id: outputList
        model: ScriptModel { values: Audio.outputs.slice(0, 3) }

        Block {
            id: output
            required property var modelData
            required property int index
            readonly property bool active: modelData === Audio.sink
            readonly property string name: Audio.outputName(modelData)
            readonly property color ink: active ? Theme.ink : Theme.paper

            section: root
            hinge: index === 0 ? "left" : "top"
            step: appList.count + 1 + index
            x: root.outputsX
            y: root.pitch + index * 96
            width: 88
            height: 88

            Rectangle {
                anchors.fill: parent
                color: output.active ? Theme.blue : Theme.smoke
                border.width: output.active ? 0 : Theme.stroke
                border.color: Theme.idle
                Behavior on color { ColorAnimation { duration: 120 * Theme.pace } }
            }
            Icon {
                x: 10
                y: 10
                size: 26
                name: /head|ear|bud|airpod|bluez/i.test(output.name + output.modelData.name) ? "headphones" : "speaker"
                color: output.ink
            }
            Label {
                x: 10
                width: parent.width - 16
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                text: output.name
                color: output.ink
                font.pixelSize: 13
                lineHeight: 0.95
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Audio.setOutput(output.modelData)
            }
        }
    }
}
