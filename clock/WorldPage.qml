import QtQuick
import qs.core
import qs.parts

// One day from midnight to midnight, with you and your cities on it.
Item {
    id: root

    required property Section section
    property bool on: false
    // Read from the top, even when the bar's at the bottom
    readonly property bool upright: true
    readonly property int pitch: Theme.tile + Theme.gap

    property bool adding: false
    readonly property bool typing: adding
    property int at: 0
    readonly property var found: adding ? Places.search(field.text) : []
    onFoundChanged: at = 0
    onAddingChanged: {
        field.text = "";
        if (adding)
            field.forceActiveFocus();
    }
    function reset(): void {
        adding = false;
    }
    function pick(place: var): void {
        if (!place)
            return;
        Places.add(place.zone);
        adding = false;
    }

    // Everyone on the strip, spread out so the names don't sit on each other
    readonly property var marks: {
        const list = [...Places.list.map(place => ({ name: place.short, minutes: place.minutes, you: false })), { name: "You", minutes: Places.now.getHours() * 60 + Places.now.getMinutes(), you: true }];
        list.sort((a, b) => a.minutes - b.minutes);
        for (const mark of list)
            mark.x = Math.max(0, Math.min(284, mark.minutes / 1440 * 328 - 22));
        for (let i = 1; i < list.length; i++)
            list[i].x = Math.max(list[i].x, list[i - 1].x + 48);
        for (let i = list.length - 1, most = 284; i >= 0; i--, most -= 48)
            list[i].x = Math.min(list[i].x, most);
        return list;
    }

    function skyColor(hour: int): color {
        const night = Qt.tint(Theme.ink, Qt.alpha(Theme.violet, 0.25));
        return hour < 6 || hour > 20 ? night : hour === 6 || hour === 20 ? Qt.tint(Theme.ink, Qt.alpha(Theme.violet, 0.6)) : hour === 7 || hour === 19 ? Theme.pink : hour === 8 || hour === 18 ? Theme.orange : hour === 9 || hour === 17 ? Theme.yellow : Theme.blue;
    }

    Block {
        section: root.section
        held: !root.on
        hinge: "left"
        y: root.pitch
        width: 328
        height: Theme.tile

        Row {
            Repeater {
                model: 24
                Rectangle {
                    required property int index
                    width: 328 / 24
                    height: Theme.tile
                    color: root.skyColor(index)
                }
            }
        }
        Repeater {
            model: root.marks
            Rectangle {
                required property var modelData
                x: Math.min(322, modelData.minutes / 1440 * 328 - 3)
                width: 8
                height: Theme.tile
                color: Theme.ink
                Rectangle {
                    x: 2
                    width: 4
                    height: parent.height
                    color: parent.modelData.you ? Theme.white : Qt.alpha(Theme.white, 0.6)
                }
            }
        }
    }
    Repeater {
        model: 1 + Places.most

        Press {
            required property int index
            readonly property var mark: root.marks[index] ?? null
            section: root.section
            held: !root.on || !mark
            step: 1 + index
            x: mark?.x ?? 0
            y: 2 * root.pitch
            width: 44
            size: 14
            label: mark?.name ?? ""
            on: mark?.you ?? false
            pressable: false
        }
    }

    // Your cities, or what you're searching for
    Repeater {
        model: Places.most

        Press {
            id: row
            required property int index
            readonly property var place: root.adding ? null : Places.list[index] ?? null
            readonly property var match: root.adding ? root.found[index] ?? null : null
            readonly property color hue: ({ sun: Theme.yellow, moon: Theme.violet, sunset: Theme.orange })[place?.sky] ?? Theme.yellow
            section: root.section
            // Says so if there aren't any yet, or nothing matches
            readonly property bool hint: index === 0 && (root.adding ? field.text.trim() !== "" && root.found.length === 0 : Places.picked.length === 0)
            held: !root.on || (!place && !match && !hint)
            step: 3 + index
            y: (3 + index) * root.pitch
            width: 328
            pressable: match !== null
            on: match !== null && index === root.at
            color: Theme.yellow
            onPressed: root.pick(match)

            Rectangle {
                width: Theme.tile
                height: Theme.tile
                visible: row.place !== null
                color: row.hue
                Icon {
                    anchors.centerIn: parent
                    name: sky.containsMouse ? "clear" : row.place?.sky ?? ""
                    color: Theme.ink
                }
                MouseArea {
                    id: sky
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Places.remove(row.place.zone)
                }
            }
            Label {
                x: row.place ? 52 : 12
                width: row.hint ? implicitWidth : (row.place ? time.x : where.x) - x - (row.place ? note.width + 16 : 8)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: row.hint ? !root.adding ? "Cities you add go here" : Places.zones.length === 0 ? "Can't find this system's time zones" : "No match. Try a bigger city nearby" : row.place?.city ?? row.match?.city ?? ""
                color: row.ink
                elide: Text.ElideRight
            }
            Label {
                id: note
                readonly property int half: Math.round((row.place?.ahead ?? 0) / 15) * 15
                anchors.right: time.left
                anchors.rightMargin: 10
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                visible: row.place !== null
                text: {
                    if (!row.place)
                        return "";
                    if (row.hovered && row.place.nextSun !== "")
                        return row.place.nextSun;
                    const day = row.place.days > 0 ? "tomorrow, " : row.place.days < 0 ? "yesterday, " : "";
                    return day + (half === 0 ? "same time" : (half > 0 ? "+" : "-") + Math.abs(half) / 60 + "h");
                }
                opacity: 0.75
                font.pixelSize: 14
            }
            Label {
                id: time
                anchors.right: parent.right
                anchors.rightMargin: 12
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: row.place ? Places.say(row.place.minutes) : ""
                weight: 700
            }
            Label {
                id: where
                anchors.right: parent.right
                anchors.rightMargin: 12
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: row.match ? row.match.zone.split("/")[0] + ", " + row.match.country : ""
                color: row.ink
                font.pixelSize: 14
            }
        }
    }

    Press {
        section: root.section
        held: !root.on
        step: 8
        y: 8 * root.pitch
        width: 328
        aligned: true
        icon: root.adding ? "find" : "plus"
        label: root.adding ? "" : Places.picked.length < Places.most ? "Add a city" : "Five is the most"
        edged: root.adding
        pressable: !root.adding && Places.picked.length < Places.most
        onPressed: root.adding = true

        TextInput {
            id: field
            x: 40
            width: parent.width - 52
            height: parent.height
            visible: root.adding
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.paper
            selectionColor: Theme.yellow
            selectedTextColor: Theme.ink
            font.family: Theme.font
            font.pixelSize: 16
            font.weight: 600
            clip: true
            onAccepted: root.pick(root.found[root.at])
            Keys.onEscapePressed: root.adding = false
            Keys.onUpPressed: root.at = Math.max(0, root.at - 1)
            Keys.onDownPressed: root.at = Math.min(root.found.length - 1, root.at + 1)
            Label {
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                visible: field.text === ""
                opacity: 0.6
                text: "City or country code"
                font.pixelSize: 16
            }
        }
    }
}
