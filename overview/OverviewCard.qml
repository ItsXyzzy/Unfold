import QtQuick
import qs.core
import qs.parts
import qs.services

// One workspace in the overview: its colour, its number, and room for its windows.
Item {
    id: root

    required property var view
    property string name: ""

    readonly property bool main: view.home === name
    readonly property bool hero: view.hero === name
    readonly property bool special: name.startsWith("special")
    readonly property var spot: view.card(name)
    readonly property real fold: view.fold(name)
    readonly property bool sideways: view.hinge(name) === "left"
    readonly property bool empty: !view.windows.some(one => view.nameOf(one) === name)
    readonly property bool aimed: view.aim === name
    readonly property color hue: special ? Theme.violet : [Theme.pink, Theme.orange, Theme.yellow, Theme.green, Theme.blue][((Number(name) || 1) - 1) % 5]

    x: spot?.x ?? 0
    y: spot?.y ?? 0
    z: hero ? 2 : 1
    width: spot?.w ?? 0
    height: spot?.h ?? 0
    visible: spot !== null && view.started && fold > 0 && (!hero || view.out > 0)
    // Comes in with the first bit of movement, as it's not there on the real desktop
    opacity: hero ? Math.min(1, view.out * 3) : 1

    // The same as the windows in it, so they stay together
    component Slide: NumberAnimation { duration: 280 * Theme.pace; easing.type: Easing.OutCubic }
    Behavior on x { enabled: root.view.steady; Slide {} }
    Behavior on y { enabled: root.view.steady; Slide {} }
    Behavior on width { enabled: root.view.steady; Slide {} }
    Behavior on height { enabled: root.view.steady; Slide {} }

    transform: Rotation {
        origin.x: 0
        origin.y: 0
        axis { x: root.sideways ? 0 : 1; y: root.sideways ? 1 : 0; z: 0 }
        angle: (1 - root.fold) * (root.sideways ? 90 : -90)
    }

    Rectangle {
        anchors.fill: parent
        antialiasing: true
        color: root.hue
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.view.go(root.name, null)
    }

    // Its number, or what's on its tile in the bar
    readonly property string mark: special && Prefs.numbers !== "kanji" ? Desktop.markOf(name) : ""
    Label {
        width: root.spot?.back ?? 0
        y: root.main ? 12 : 8
        visible: root.mark === ""
        horizontalAlignment: Text.AlignHCenter
        text: Prefs.numbers === "kanji" ? root.special ? Desktop.signOf(root.name) : "一二三四五六七八九十".charAt(Number(root.name) - 1) : root.special ? root.name.replace(/^special:/, "").charAt(0).toUpperCase() : root.name
        color: Theme.ink
        font.pixelSize: (root.main ? 46 : 32) * (Prefs.numbers === "kanji" ? 0.72 : 1)
        weight: 700
    }
    Icon {
        x: ((root.spot?.back ?? 0) - width) / 2
        y: 14
        visible: root.mark !== ""
        name: root.mark || "chat"
        color: Theme.ink
        size: root.main ? 34 : 24
    }

    Rectangle {
        x: root.spot?.back ?? 0
        y: root.view.edge
        width: root.width - x - root.view.edge
        height: root.height - root.view.edge * 2
        visible: root.empty
        color: Qt.alpha(Theme.ink, root.aimed ? 0.12 : 0.8)
        Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
        Label {
            anchors.centerIn: parent
            text: root.aimed ? "Drop it here" : "Nothing here"
            color: root.aimed ? Theme.ink : Theme.white
            font.pixelSize: root.main ? 24 : Math.max(12, Math.min(20, parent.width / 12))
        }
    }

    // Darker while it's turned away
    Rectangle {
        anchors.fill: parent
        color: Theme.ink
        opacity: Math.max(0, 1 - root.fold) * 0.6
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -5
        visible: root.view.steady && (root.aimed && root.view.nameOf(root.view.carried) !== root.name || root.view.pick === root.name)
        color: "transparent"
        border.width: 5
        border.color: Theme.white
    }
}
