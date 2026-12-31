import Quickshell
import QtQuick
import qs.core
import qs.lock
import qs.parts

Section {
    id: root

    key: "power"
    width: Theme.tile
    steps: 5
    spanLeft: -224
    spanWidth: 264
    spanHeight: 5 * 48 - Theme.gap

    face: [
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: Theme.stroke
            border.color: Theme.orange
        },
        Rectangle {
            width: parent.width
            height: root.open ? parent.height : 0
            color: Theme.orange
            Behavior on height {
                NumberAnimation { duration: 120 * Theme.pace; easing.type: Easing.OutQuad }
            }
        },
        Icon {
            anchors.centerIn: parent
            name: "power"
            color: root.open ? Theme.ink : Theme.paper
        }
    ]

    Stem {
        section: root
        height: 4 * 48
        color: Theme.orange
        on: true
    }

    // Restart and shut down lose work, so they need holding down
    component Choice: Entry {
        id: choice
        property var command: []
        property bool hold: false

        section: root
        x: -224
        width: 216
        color: Theme.orange
        iconColor: color
        pressable: !hold
        note: hold && fill.width === 0 ? "hold" : ""
        ink: fill.width > 90 ? Theme.ink : Theme.paper

        overlay: [
            Rectangle {
                id: fill
                width: 0
                height: choice.height
                color: choice.color
            },
            MouseArea {
                anchors.fill: parent
                visible: choice.hold
                cursorShape: Qt.PointingHandCursor
                onPressedChanged: {
                    drain.stop();
                    charge.stop();
                    pressed ? charge.start() : drain.start();
                }
                onContainsMouseChanged: {
                    if (pressed && !containsMouse) {
                        charge.stop();
                        drain.start();
                    }
                }
            }
        ]
        onShownChanged: {
            charge.stop();
            fill.width = 0;
        }

        SequentialAnimation {
            id: charge
            NumberAnimation {
                target: fill
                property: "width"
                to: choice.width
                duration: 1000
            }
            ScriptAction { script: Quickshell.execDetached(choice.command) }
        }
        NumberAnimation {
            id: drain
            target: fill
            property: "width"
            to: 0
            duration: 160
            easing.type: Easing.OutQuad
        }
    }

    Choice {
        hinge: "right"
        step: 1
        y: 48
        icon: "lock"
        label: "Lock"
        onPressed: Locker.lock()
    }
    Choice {
        step: 2
        y: 96
        icon: "moon"
        label: "Sleep"
        onPressed: Locker.sleep()
    }
    Choice {
        step: 3
        y: 144
        icon: "restart"
        label: "Restart"
        hold: true
        command: ["systemctl", "reboot"]
    }
    Choice {
        step: 4
        y: 192
        icon: "power"
        label: "Shut down"
        color: Theme.red
        hold: true
        command: ["systemctl", "poweroff"]
    }
}
