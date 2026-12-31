import QtQuick
import qs.core
import qs.parts

// What's coming up, soonest first. The line fills as the day gets closer.
Item {
    id: root

    required property Section section
    property bool on: false
    // Read from the top, even when the bar's at the bottom
    readonly property bool upright: true
    readonly property int pitch: Theme.tile + Theme.gap
    signal adding

    property int from: 0
    readonly property var list: Dates.coming
    onListChanged: from = 0

    Repeater {
        model: 3

        Press {
            id: row
            required property int index
            readonly property var item: root.list[root.from + index] ?? null
            readonly property int days: item ? Dates.until(item.date) : 0
            readonly property color hue: item?.holiday ? Theme.pink : Theme.orange
            section: root.section
            held: !root.on || !item
            step: index * 2
            y: (1 + index * 2) * root.pitch
            width: 328
            height: 88
            pressable: false
            onRolled: by => root.from = Math.max(0, Math.min(root.list.length - 3, root.from - by))

            Rectangle {
                width: 88
                height: parent.height
                color: row.hue
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 6
                    text: row.days
                    color: Theme.ink
                    font.pixelSize: row.days > 99 ? 38 : 44
                    weight: 700
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 58
                    text: row.days === 0 ? "today" : row.days === 1 ? "day" : "days"
                    color: Theme.ink
                    font.pixelSize: 14
                }
            }
            Label {
                x: 104
                y: 20
                width: parent.width - x - 44
                text: row.item?.name ?? ""
                elide: Text.ElideRight
            }
            Label {
                x: 104
                y: 44
                text: row.item ? Qt.formatDate(Dates.day(row.item.date), "dddd d MMMM") : ""
                opacity: 0.75
                font.pixelSize: 14
            }
            Rectangle {
                x: 88
                anchors.bottom: parent.bottom
                width: row.item && !row.item.holiday ? (parent.width - x) * Dates.along(row.item) * row.landed : 0
                height: 6
                color: row.hue
            }
            Item {
                anchors.right: parent.right
                width: Theme.tile
                height: Theme.tile
                visible: row.item !== null && !row.item.holiday
                Rectangle {
                    anchors.fill: parent
                    visible: cross.containsMouse
                    color: Qt.alpha(Theme.paper, 0.2)
                }
                Icon {
                    anchors.centerIn: parent
                    size: 14
                    name: "clear"
                }
                MouseArea {
                    id: cross
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Dates.remove(row.item)
                }
            }
        }
    }
    Press {
        section: root.section
        held: !root.on
        step: 7
        y: 7 * root.pitch
        width: 328
        height: 88
        edged: true
        icon: "plus"
        label: "Pick a day in the calendar"
        onPressed: root.adding()
    }
}
