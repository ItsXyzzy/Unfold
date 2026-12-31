import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import qs.core
import qs.parts
import qs.services

Section {
    id: root

    // Enough for five cards
    readonly property int room: 528
    readonly property int count: Notices.list.length

    // Apps in the background sit in a row at the top, seven across, with the menu of one of them below.
    // Popups on their own ignore all this and start right under the bar.
    readonly property var apps: [...SystemTray.items.values]
    readonly property int appRows: Math.ceil(apps.length / 7)
    property var asked: null
    // Into menus inside menus
    property var trail: []
    readonly property var choices: asked ? [...(opener.children?.values ?? [])].filter(one => !one.isSeparator && one.text !== "") : []
    readonly property int menuRoom: 8
    readonly property int menuRows: Math.min(menuRoom, choices.length)
    property int menuFirst: 0
    onChoicesChanged: menuFirst = Math.max(0, Math.min(menuFirst, choices.length - menuRoom))
    readonly property int menuTop: 48 + appRows * 48
    readonly property int listTop: open ? menuTop + (asked ? 48 + menuRows * 48 : 0) : 48
    onAppsChanged: if (asked && !apps.includes(asked)) ask(null)

    function ask(app: var): void {
        trail = [];
        menuFirst = 0;
        asked = app;
    }
    function choose(entry: var): void {
        if (!entry.enabled)
            return;
        if (entry.hasChildren) {
            menuFirst = 0;
            trail = [...trail, entry];
            return;
        }
        entry.triggered();
        gate.shut();
    }
    QsMenuOpener {
        id: opener
        menu: root.trail[root.trail.length - 1] ?? root.asked?.menu ?? null
    }

    // Scrolling goes a card at a time. This is the one at the top.
    property int first: 0
    // As far as it goes: the last few that fill the space
    readonly property int last: {
        let y = listTop;
        for (let i = cards.count - 1; i >= 0; i--) {
            y += cards.itemAt(i)?.height ?? 0;
            if (y > room)
                return i + 1;
            y += Theme.gap;
        }
        return 0;
    }
    onLastChanged: first = Math.min(first, last)
    function scroll(by: int): void {
        // The menu, when there's one that's too long
        if (asked && choices.length > menuRoom)
            menuFirst = Math.max(0, Math.min(choices.length - menuRoom, menuFirst + by));
        else
            first = Math.max(0, Math.min(last, first + by));
    }
    Roller {
        id: roller
        // Older ones are further from the bar, whichever way that is
        onStepped: by => root.scroll(Prefs.low ? by : -by)
    }
    onScrolled: steps => {
        if (open)
            roller.roll(steps);
    }

    // Each card's place, newest at the top, stopping when the space runs out
    readonly property var places: {
        const spots = [];
        let y = listTop;
        for (let i = 0; i < cards.count; i++) {
            const card = cards.itemAt(i);
            if (!card)
                continue;
            spots.push(y);
            // Scrolled past
            if (open && i < first)
                continue;
            // On their own, only the ones that popped out take up space
            const counts = !card.leaving && (open || card.pop);
            y += counts ? card.height + Theme.gap : 0;
        }
        return spots;
    }
    readonly property int popDepth: {
        let deepest = 0;
        for (let i = 0; i < cards.count; i++) {
            const card = cards.itemAt(i);
            const bottom = (places[i] ?? 0) + (card?.height ?? 0);
            if (card?.pop && bottom <= room)
                deepest = Math.max(deepest, bottom);
        }
        return deepest;
    }

    key: "bell"
    width: Theme.tile
    steps: 5
    spanLeft: -352 + push
    spanWidth: 552
    spanHeight: reach

    // The list can get longer while it's open, but not shorter. Otherwise clearing
    // a card could pull the list out from under the mouse and close it.
    readonly property int listDepth: {
        let deepest = 0;
        for (let i = first; i < cards.count; i++) {
            const bottom = (places[i] ?? 0) + (cards.itemAt(i)?.height ?? 0);
            if (bottom <= room)
                deepest = Math.max(deepest, bottom);
        }
        return deepest;
    }
    readonly property int depth: Math.max(144 + 88, listDepth, open && count === 0 ? listTop + Theme.tile : 0, open ? listTop - Theme.gap : 0)
    property int reach: 232
    onDepthChanged: reach = open ? Math.max(reach, depth) : depth
    // The two squares go on the right, over the battery. With that hidden there's no room,
    // so they go on the left and the list moves over.
    property int push: 0
    onOpenChanged: {
        if (open)
            push = limit > 0 && x + 200 > limit ? -160 : 0;
        first = 0;
        if (!open) {
            reach = depth;
            // Folds up as it was, then forgets
            forgetting.restart();
        } else if (!forgetting.running) {
            ask(null);
        }
    }

    Timer {
        id: forgetting
        interval: 260 * Theme.pace
        onTriggered: {
            if (root.open)
                return;
            root.ask(null);
            root.push = 0;
        }
    }

    // Popups step aside while another section is open
    readonly property bool aside: gate.open !== "" && !open

    // Cards that have popped out need to be clickable while the bell is closed
    popWidth: popDepth > 0 && !aside ? 352 + width : 0
    popHeight: aside ? 0 : popDepth

    function clear(): void {
        for (let i = 0; i < cards.count; i++)
            cards.itemAt(i)?.dismiss(i * 45 * Theme.pace);
    }

    onClicked: Notices.quiet = !Notices.quiet

    Connections {
        target: Notices
        function onArrived(notice: var): void {
            // The card is made just after this, so wait for it
            Qt.callLater(() => {
                for (let i = 0; i < cards.count; i++) {
                    const card = cards.itemAt(i);
                    if (card?.notice === notice)
                        card.popUp();
                }
            });
        }
    }

    face: SwitchFace {
        section: root
        icon: Notices.quiet ? "moon" : "bell"
        color: Theme.violet
        on: root.count > 0 && !Notices.quiet
        pips: root.count
    }

    // Runs down to the lowest card, so you can see they come from the bell
    Stem {
        id: stem
        // Stays this long while it folds back up
        property int length: 144
        readonly property int wanted: root.open ? Math.max(144, root.listDepth - Theme.tile, root.listTop - Theme.gap - Theme.tile) : root.popDepth > 0 ? root.popDepth - Theme.tile : 0
        onWantedChanged: if (wanted > 0) length = wanted

        section: root
        pop: root.popDepth > 0 && !root.aside
        height: length
        color: Theme.violet
        on: root.count > 0 && !Notices.quiet
        Behavior on height {
            enabled: stem.fold > 0
            NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic }
        }

        // Doubles as the scrollbar when there's more than fits
        Rectangle {
            readonly property real track: stem.height - 16
            anchors.horizontalCenter: parent.horizontalCenter
            width: 8
            height: Math.round(track * (root.count - root.last) / Math.max(1, root.count))
            readonly property real along: root.first / Math.max(1, root.last)
            y: 8 + Math.round((track - height) * (Prefs.low ? 1 - along : along))
            color: Theme.ink
            opacity: root.open && root.last > 0 ? 1 : 0
            Behavior on y { NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 160 * Theme.pace } }
        }
    }

    // Under the cards, so scrolling works anywhere over the list
    Item {
        x: root.spanLeft
        y: Prefs.low ? Theme.tile - root.reach : Theme.tile
        width: root.spanWidth
        height: root.reach - Theme.tile
        WheelHandler {
            enabled: root.open
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => roller.roll(event.angleDelta.y / 120)
        }
    }

    Entry {
        section: root
        hinge: "right"
        step: 1
        held: root.count > 0
        x: -256 + root.push
        y: root.listTop
        width: 248
        pressable: false
        Behavior on y { enabled: root.open; NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic } }
        icon: "bell"
        label: Notices.on ? "All caught up" : "Going to your other shell"
    }

    Repeater {
        model: ScriptModel { values: root.apps }

        TrayTile {
            required property var modelData
            required property int index

            section: root
            item: modelData
            step: 1 + Math.min(4, index)
            x: -48 * (index % 7 + 1) + root.push
            y: 48 + 48 * Math.floor(index / 7)
            selected: root.asked === modelData
            onAsked: root.ask(root.asked === modelData ? null : modelData)
            onOpened: {
                modelData.activate();
                root.gate.shut();
            }
        }
    }

    // Whose menu it is. Inside another menu, it goes back.
    Choice {
        step: 0
        held: !root.asked
        y: root.menuTop
        name: root.trail.length > 0 ? root.trail[root.trail.length - 1].text : root.asked?.title || root.asked?.tooltipTitle || root.asked?.id || ""
        strong: true
        icon: root.trail.length > 0 ? "previous" : "clear"
        fill: Theme.violet
        onPressed: {
            if (root.trail.length === 0) {
                root.ask(null);
                return;
            }
            root.menuFirst = 0;
            root.trail = root.trail.slice(0, -1);
        }
    }
    Repeater {
        model: root.menuRoom

        Choice {
            id: choice
            required property int index
            // Keeps its words while it folds away
            property var kept: null
            readonly property var entry: root.choices[index + root.menuFirst] ?? null
            onEntryChanged: if (entry) kept = entry

            step: 1 + index
            held: !entry
            y: root.menuTop + 48 * (index + 1)
            name: kept?.text ?? ""
            usable: kept?.enabled ?? true
            icon: kept?.hasChildren ? "next" : kept?.checkState === Qt.Checked ? "square" : index === root.menuRoom - 1 && root.choices.length > root.menuFirst + root.menuRoom ? "down" : ""
            onPressed: root.choose(entry)
        }
    }

    component Choice: Block {
        id: row
        property string name
        property string icon: ""
        property bool strong: false
        property bool usable: true
        property color fill: Theme.smoke
        readonly property color ink: strong ? Theme.ink : Theme.paper
        signal pressed

        section: root
        x: -256 + root.push
        width: 248
        height: Theme.tile

        Rectangle {
            anchors.fill: parent
            color: over.containsMouse && row.usable ? (row.strong ? Qt.lighter(row.fill, 1.2) : Theme.lift) : row.fill
            Behavior on color { ColorAnimation { duration: 120 * Theme.pace } }
        }
        Label {
            x: 14
            width: parent.width - 28 - (row.icon === "" ? 0 : 24)
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: row.name
            color: row.ink
            opacity: row.usable ? 1 : 0.45
            font.pixelSize: 16
            weight: row.strong ? 700 : 600
            elide: Text.ElideRight
        }
        Icon {
            x: parent.width - 28
            y: 13
            size: 14
            visible: row.icon !== ""
            name: row.icon
            color: row.ink
        }
        MouseArea {
            id: over
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: row.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (row.usable) row.pressed()
        }
    }

    Repeater {
        id: cards
        model: ScriptModel { values: Notices.list }

        NoticeCard {
            required property var modelData
            required property int index

            section: root
            notice: modelData
            step: 1 + Math.min(index, 4)
            x: -352 + root.push
            y: root.places[index] ?? root.listTop
            // Older ones wait their turn below the fold, and ones scrolled past fold away
            held: leaving || root.aside || root.open && index < root.first || y + height > root.room
        }
    }

    component Square: Block {
        id: square
        property string icon
        property string label
        property bool on: false
        signal pressed

        section: root
        x: root.push < 0 ? -152 : 48
        width: 152
        height: 88

        Rectangle {
            anchors.fill: parent
            color: square.on ? Theme.violet : Theme.smoke
            border.width: square.on ? 0 : Theme.stroke
            border.color: Theme.idle
            Behavior on color { ColorAnimation { duration: 160 * Theme.pace } }
        }
        Icon {
            x: 14
            y: 14
            size: 26
            name: square.icon
            color: square.on ? Theme.ink : Theme.paper
        }
        Label {
            x: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            text: square.label
            color: square.on ? Theme.ink : Theme.paper
            font.pixelSize: 16
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: square.pressed()
        }
    }

    Square {
        hinge: "left"
        step: 1
        y: 48
        icon: "moon"
        label: "Quiet"
        on: Notices.quiet
        onPressed: Notices.quiet = !Notices.quiet
    }
    Square {
        step: 2
        y: 144
        held: root.count === 0
        icon: "clear"
        label: root.count > 1 ? `Clear all ${root.count}` : "Clear"
        onPressed: root.clear()
    }
}
