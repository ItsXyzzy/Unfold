import QtQuick
import qs.core
import qs.parts
import qs.services

// One note on the wall. How it's drawn depends on what's in it and how much room it got.
Block {
    id: root

    required property var note
    required property var slot // [column, row, columns, rows]
    property color color: Theme.yellow

    signal chosen
    // Right click always goes in, even for a link
    signal altered

    // Keeps its place while it folds away
    property var last: [0, 0, 1, 1]
    onSlotChanged: if (slot) last = slot
    readonly property int across: last[2]
    readonly property int down: last[3]

    readonly property bool listed: (note?.ticks.length ?? 0) > 0
    readonly property bool linked: (note?.link ?? null) !== null
    readonly property string words: note?.words ?? ""
    // Nothing but a few words, so they can be as big as they like
    readonly property bool poster: !listed && !linked && words === ""
    readonly property int titleSize: across > 1 && down > 2 && (note?.title.length ?? 0) < 14 ? 42 : across > 1 && down > 1 ? (note?.title.length ?? 0) < 20 ? 30 : 24 : 20

    x: last[0] * 160
    y: 96 + last[1] * 80
    width: last[2] * 160 - 8
    height: last[3] * 80 - 8

    Behavior on x { enabled: root.visible; NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: root.visible; NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic } }
    Behavior on width { enabled: root.visible; NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic } }
    Behavior on height { enabled: root.visible; NumberAnimation { duration: 260 * Theme.pace; easing.type: Easing.OutCubic } }

    component Words: Label {
        color: Theme.ink
    }

    Rectangle {
        anchors.fill: parent
        color: root.color
    }
    // Fills up as you tick things off
    Rectangle {
        height: parent.height
        width: root.listed ? parent.width * root.note.done / root.note.ticks.length : 0
        color: Qt.alpha(Theme.ink, 0.14)
        Behavior on width { NumberAnimation { duration: Theme.fillTime; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: over
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.RightButton ? root.altered() : root.chosen()
    }

    Words {
        visible: root.poster
        x: 14
        y: 8
        width: parent.width - 28
        height: parent.height - 16
        verticalAlignment: root.down === 1 ? Text.AlignVCenter : Text.AlignTop
        text: root.note?.title ?? ""
        font.pixelSize: root.across === 1 && root.down === 1 ? 26 : 44
        minimumPixelSize: 14
        fontSizeMode: Text.Fit
        lineHeight: 0.95
        weight: 700
        wrapMode: Text.WordWrap
        elide: Text.ElideRight
    }

    Column {
        visible: root.linked
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 28
        Words {
            width: parent.width
            text: root.note?.link?.site ?? ""
            font.pixelSize: 21
            minimumPixelSize: 13
            fontSizeMode: Text.HorizontalFit
            weight: 700
            elide: Text.ElideRight
        }
        Words {
            width: parent.width
            visible: text !== ""
            text: root.note?.link?.path ?? ""
            font.pixelSize: 14
            elide: Text.ElideMiddle
        }
    }

    // A title with something under it
    Item {
        id: written
        visible: !root.poster && !root.linked
        x: 14
        y: root.down === 1 ? 8 : 12
        width: parent.width - 28
        height: parent.height - y - 8

        readonly property int under: root.note?.named ?? true ? title.height + (root.titleSize > 40 ? 10 : 6) : 0
        readonly property bool roomy: root.across > 1 && root.down > 1
        readonly property int row: roomy ? 34 : 24

        Words {
            id: title
            width: parent.width - (count.visible && !count.low ? count.width + 12 : 0)
            visible: root.note?.named ?? true
            text: root.note?.title ?? ""
            font.pixelSize: root.titleSize
            weight: 700
            wrapMode: Text.Wrap
            maximumLineCount: root.down > 1 ? 2 : 1
            elide: Text.ElideRight
        }
        Words {
            y: written.under
            width: parent.width
            height: parent.height - y
            visible: !root.listed && height > 12
            text: root.words
            font.pixelSize: root.across > 1 && root.down > 1 ? 17 : 14
            wrapMode: Text.Wrap
            elide: Text.ElideRight
        }

        // How many are done. It goes in the bottom corner when there's space.
        Words {
            id: count
            readonly property bool low: root.down > 2 && root.across > 1
            visible: root.listed && (root.across > 1 || root.down === 1)
            anchors.right: parent.right
            y: low ? parent.height - height + 6 : 0
            text: `${root.note?.done ?? 0}/${root.note?.ticks.length ?? 0}`
            font.pixelSize: low ? 52 : root.titleSize
            weight: 700
            opacity: 0.55
        }

        // If they don't all fit, the ones you haven't done go first
        readonly property int room: Math.max(0, Math.floor((height - under) / row))
        readonly property var showing: {
            const ticks = root.note?.ticks ?? [];
            return ticks.length <= room ? ticks : [...ticks.filter(tick => !tick.done), ...ticks.filter(tick => tick.done)].slice(0, room);
        }
        Repeater {
            model: root.listed ? written.showing.length : 0

            Item {
                id: item
                required property int index
                readonly property var tick: written.showing[index] ?? null
                y: written.under + index * written.row
                // Keeps clear of the count
                width: written.width - (count.visible && count.low && y + height > count.y + 8 ? count.width + 12 : 0)
                height: written.row

                Rectangle {
                    id: box
                    anchors.verticalCenter: parent.verticalCenter
                    width: written.roomy ? 18 : 14
                    height: width
                    color: item.tick?.done ? Theme.ink : press.containsMouse ? Qt.alpha(Theme.ink, 0.25) : "transparent"
                    border.width: written.roomy ? 3 : 2
                    border.color: Theme.ink
                    opacity: item.tick?.done ? 0.55 : 1
                }
                Words {
                    x: box.width + 10
                    width: parent.width - x
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: item.tick?.words ?? ""
                    font.pixelSize: written.roomy ? 18 : 14
                    font.strikeout: item.tick?.done ?? false
                    opacity: item.tick?.done ? 0.55 : 1
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: press
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notes.tick(root.note.key, item.tick.at)
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: over.containsMouse
        color: "transparent"
        border.width: Theme.stroke
        border.color: Theme.ink
    }
}
