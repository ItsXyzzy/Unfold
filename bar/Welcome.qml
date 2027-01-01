import QtQuick
import qs.core
import qs.lock
import qs.overview
import qs.parts

// The first thing you see: a label unfolding from each tile that needs one, and a couple of choices.
// On a narrow screen it's one list under the launcher instead.
// It folds away while anything else is open, so you can try things and come back to it.
Section {
    id: root

    // The bar's own gate, to keep out of its way
    required property HoverGate bar
    required property string screen
    required property bool first
    // How wide the bar is, and where its tiles are
    required property real room
    required property real workspacesAt
    required property real clockAt
    required property real bellAt
    required property real powerAt
    // Something's popped out of the bell, where the labels would be
    property bool crowded: false

    readonly property bool mine: Hello.open && (Hello.screen === "" ? first : Hello.screen === screen)

    key: "welcome"
    gate: HoverGate {
        // So that moving the mouse off it doesn't close it
        pinned: true
        open: root.mine && root.bar.open === "" && !Locker.away && !Overview.open ? "welcome" : ""
    }
    bare: true
    width: 0
    steps: 8

    readonly property var keys: Hello.keys
    readonly property var launcher: [
        [keys["launcher toggle"] ?? "The squares", "Apps, sums and everything else"],
        [keys["launcher clipboard"] ?? "!clipboard", "Everything you've copied"],
        ["!settings", "Type this there to change how it looks"]
    ]
    readonly property var workspaces: [keys["overview toggle"] ? [keys["overview toggle"], "Every workspace at once"] : ["Any number", "Goes to that workspace"]]
    readonly property var clock: [["Hover any tile", "It unfolds to show you more"]]
    readonly property var bell: [keys["capture picture"] ? [keys["capture picture"], "Screenshots wait here for you"] : ["The bell", "Notifications and screenshots"]]
    readonly property var power: [keys["lock lock"] ? [keys["lock lock"], "Locks the screen"] : ["Power", "Lock, sleep, restart or shut down"]]
    readonly property var all: [...launcher, ...workspaces, ...clock, ...bell, ...power]

    // Whichever of the clock and the workspaces is in the middle has its label there
    readonly property bool swapped: clockAt < workspacesAt
    readonly property int across: 472
    readonly property int centre: Math.round((room - across) / 2)
    readonly property bool roomy: Math.max(launcherTag.x + launcherTag.width, besideTag.x + besideTag.width) + 2 * Theme.gap <= centre && centre + across + 2 * Theme.gap <= Math.min(bellTag.x, powerTag.x)

    // Where the part you can click is, from the tile's top left corner
    readonly property int choicesX: roomy ? centre : Theme.gap
    readonly property int choicesY: roomy ? 168 : 48 + all.length * 48
    readonly property int choicesTall: 3 * Theme.tile + 2 * Theme.gap

    component Tag: Block {
        id: tag
        property var lines: []
        property color color: Theme.violet
        readonly property color ink: Qt.colorEqual(color, Theme.paper) ? Theme.reverse : Theme.ink

        section: root
        held: !root.roomy
        width: written.implicitWidth + 32
        height: written.implicitHeight + 32

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Column {
            id: written
            x: 16
            y: 16
            spacing: Theme.gap
            Repeater {
                model: tag.lines
                Row {
                    required property var modelData
                    spacing: 12
                    Rectangle {
                        width: name.implicitWidth + 20
                        height: 30
                        color: tag.color
                        Label {
                            id: name
                            anchors.centerIn: parent
                            text: modelData[0]
                            color: tag.ink
                            weight: 700
                        }
                    }
                    Label {
                        height: 30
                        verticalAlignment: Text.AlignVCenter
                        text: modelData[1]
                    }
                }
            }
        }
    }

    // ---- With room for it ----

    Stem {
        section: root
        held: !root.roomy
        x: Theme.gap
        height: launcherTag.y - y
        on: true
        color: Theme.violet
    }
    Tag {
        id: launcherTag
        step: 1
        x: Theme.gap
        y: 168
        lines: root.launcher
    }

    Stem {
        section: root
        held: !root.roomy
        x: root.swapped ? root.clockAt + 72 : root.workspacesAt + 48
        height: besideTag.y - y
        on: true
        color: besideTag.color
    }
    Tag {
        id: besideTag
        step: 2
        x: root.swapped ? root.clockAt : root.workspacesAt + 48
        y: 96
        lines: root.swapped ? root.clock : root.workspaces
        color: root.swapped ? Theme.paper : Theme.orange
    }

    Stem {
        section: root
        held: !root.roomy
        x: Math.round(root.room / 2) - 20
        height: middleTag.y - y
        on: true
        color: middleTag.color
    }
    Tag {
        id: middleTag
        step: 3
        x: root.centre
        y: 96
        width: root.across
        lines: root.swapped ? root.workspaces : root.clock
        color: root.swapped ? Theme.orange : Theme.paper
    }

    Stem {
        section: root
        held: !root.roomy || root.crowded
        x: root.bellAt
        height: bellTag.y - y
        on: true
        color: bellTag.color
    }
    Tag {
        id: bellTag
        held: !root.roomy || root.crowded
        step: 4
        x: root.bellAt + Theme.tile - width
        y: 96
        lines: root.bell
    }

    Stem {
        section: root
        held: !root.roomy || root.crowded
        x: root.powerAt
        height: powerTag.y - y
        on: true
        color: powerTag.color
    }
    Tag {
        id: powerTag
        held: !root.roomy || root.crowded
        step: 5
        x: root.powerAt + Theme.tile - width
        y: 168
        lines: root.power
        color: Theme.orange
    }

    // ---- Without ----

    Repeater {
        model: root.roomy ? [] : root.all

        Item {
            id: line
            required property int index
            required property var modelData
            readonly property int deep: y
            x: Theme.gap
            y: 48 + index * 48

            Press {
                section: root
                hinge: "left"
                step: line.index
                width: 152
                label: line.modelData[0]
                size: 16
                aligned: true
                on: true
                color: Theme.violet
                pressable: false
            }
            Press {
                section: root
                hinge: "left"
                step: line.index + 1
                x: 160
                width: root.across - 160
                label: line.modelData[1]
                size: 16
                aligned: true
                pressable: false
            }
        }
    }

    // ---- Either way ----

    Repeater {
        model: ["tiles", "where"]

        Item {
            id: choice
            required property int index
            required property string modelData
            readonly property var row: Prefs.rows.find(one => one.key === modelData)
            readonly property int deep: y
            x: root.choicesX
            y: root.choicesY + index * 48

            Press {
                section: root
                hinge: "left"
                step: 5 + choice.index
                width: 136
                label: choice.row.name
                size: 16
                aligned: true
                on: true
                pressable: false
            }
            Repeater {
                model: choice.row.options

                Press {
                    required property int index
                    required property var modelData
                    readonly property int many: choice.row.options.length

                    section: root
                    hinge: "left"
                    step: 6 + choice.index + index
                    width: (root.across - 144 - (many - 1) * Theme.gap) / many
                    x: 144 + index * (width + Theme.gap)
                    label: modelData[1]
                    size: 16
                    on: Prefs.on(choice.modelData, modelData[0])
                    color: on ? Theme.violet : Theme.paper
                    onPressed: Prefs.choose(choice.modelData, modelData[0])
                }
            }
        }
    }
    Press {
        section: root
        step: 8
        x: root.choicesX
        y: root.choicesY + 96
        width: root.across
        label: "Got it"
        on: true
        color: Theme.green
        onPressed: Hello.shut()
    }
}
