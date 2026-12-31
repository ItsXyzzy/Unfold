import Quickshell
import QtQuick
import qs.core
import qs.parts

// The block in the middle that asks for your password.
Item {
    id: root

    required property var agent

    property bool open: false
    // Stays on until it's folded all the way
    property bool busy: false
    signal starting

    // What's being asked for, if anything
    property var request: null
    // One you've cancelled that hasn't gone away yet
    property var dismissed: null

    property string title: ""
    property string detail: ""
    property string glyph: "lock"
    property string picture: ""
    property var people: []

    property bool checking: false
    property bool failed: false
    property string hint: ""
    // What you typed, on its way to polkit
    property string answer: ""
    // Changing who's asked looks like a wrong password to polkit
    property bool switching: false

    onAgentChanged: update()
    Component.onCompleted: update()
    Connections {
        target: root.agent
        function onFlowChanged(): void { root.update(); }
    }

    function update(): void {
        const flow = agent?.flow ?? null;
        if (request && flow !== request)
            end(request.isSuccessful);
        if (flow && flow !== request && flow !== dismissed && !busy)
            begin(flow);
    }

    function begin(flow: var): void {
        describe(flow.message, flow.actionId, flow.iconName);
        people = [...flow.identities];
        checking = false;
        failed = false;
        answer = "";
        input.text = "";
        hint = "";
        dismissed = null;
        request = flow;
        starting();
        busy = true;
        open = true;
        input.forceActiveFocus();
        // Polkit starts with whoever is first, which may not be you
        const me = people.find(one => !one.isGroup && one.string === Quickshell.env("USER"));
        if (me)
            Qt.callLater(() => { if (root.request === flow) root.choose(me); });
    }

    function end(right: bool): void {
        request = null;
        answer = "";
        checking = false;
        if (right) {
            for (const tile of tiles.children)
                tile.flash?.(true);
            leaving.interval = 420 * Theme.pace;
        } else {
            leaving.interval = 1;
        }
        leaving.restart();
    }
    Timer {
        id: leaving
        onTriggered: {
            root.open = false;
            folded.restart();
        }
    }
    Timer {
        id: folded
        interval: 420 * Theme.pace
        onTriggered: {
            input.text = "";
            root.busy = false;
            // Another may have been waiting its turn
            root.update();
        }
    }

    // "Authentication is required to mount the drive" says the same with half the words
    function describe(message: string, action: string, icon: string): void {
        const run = message.match(/^Authentication is (?:needed|required) to run [`'‘“"]([^]+)['’”"] as (the super user|user [^]+?)\.?$/);
        if (run) {
            title = "Run a command";
            detail = `${run[1]}, as ${run[2] === "the super user" ? "root" : run[2].replace("user ", "")}`;
        } else {
            const short = message.trim().replace(/^Authentication is (?:needed|required) (?:to|for) /, "");
            title = (short.charAt(0).toUpperCase() + short.slice(1)).replace(/\.$/, "") || "An app needs your password";
            detail = "";
        }

        const known = [["org.freedesktop.policykit.exec", "terminal"], ["org.freedesktop.udisks", "drive"], ["org.freedesktop.NetworkManager", "wifi"], ["org.bluez", "bluetooth"], ["org.freedesktop.systemd", "sliders"], ["org.freedesktop.login", "power"]].find(one => action.startsWith(one[0]));
        glyph = known ? known[1] : "lock";
        picture = known || !icon ? "" : Marks.on ? Marks.find([icon], []).logo : Quickshell.iconPath(icon, true);
    }

    function choose(who: var): void {
        if (!request || checking || request.selectedIdentity === who)
            return;
        switching = true;
        request.selectedIdentity = who;
        switching = false;
    }
    function nextPerson(): void {
        if (checking || failed)
            return;
        input.text = "";
        hint = "";
        choose(people[(people.indexOf(request?.selectedIdentity) + 1) % people.length]);
        input.forceActiveFocus();
    }

    function send(): void {
        if (!request || checking || failed || input.text === "")
            return;
        checking = true;
        answer = input.text;
        deliver();
    }
    function deliver(): void {
        if (!request?.isResponseRequired)
            return;
        if (answer !== "") {
            const text = answer;
            answer = "";
            request.submit(text);
        } else if (checking) {
            // It wants something else as well, like a code
            checking = false;
            input.text = "";
        }
    }
    function cancel(): void {
        if (!request)
            return;
        const flow = request;
        dismissed = flow;
        flow.cancelAuthenticationRequest();
        // This holds the keyboard, so it always goes, whatever polkit does
        if (request === flow)
            end(false);
    }

    Connections {
        target: root.request
        function onIsResponseRequiredChanged(): void { root.deliver(); }
        function onSupplementaryMessageChanged(): void {
            if (!root.request.supplementaryIsError)
                root.hint = root.request.supplementaryMessage.trim();
        }
        function onAuthenticationFailed(): void {
            if (root.switching || root.dismissed === root.request)
                return;
            root.answer = "";
            root.checking = false;
            root.failed = true;
            for (const tile of tiles.children)
                tile.flash?.(false);
            clearing.restart();
        }
    }
    Timer {
        id: clearing
        interval: 700 * Theme.pace
        onTriggered: {
            input.text = "";
            root.failed = false;
            const why = root.request?.supplementaryIsError ? root.request.supplementaryMessage.trim() : "";
            root.hint = why || "That wasn't it, try again";
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.ink
        opacity: root.open ? 0.55 : 0
        Behavior on opacity {
            NumberAnimation { duration: 300 * Theme.pace }
        }
    }
    // Clicking outside doesn't cancel, it's too easy to do by accident
    MouseArea {
        anchors.fill: parent
        onClicked: input.forceActiveFocus()
    }

    // Slides open from its left edge, one after another
    component Tile: Item {
        id: tile
        required property int column
        required property int row
        required property int across
        property int down: 1
        required property int turn
        property color fill: "#2B2145"
        property bool pressable: false
        default property alias content: body.data
        signal pressed

        property real shown: 0
        readonly property bool wanted: root.open
        onWantedChanged: sliding.restart()
        Component.onCompleted: if (wanted) sliding.restart()

        function flash(right: bool): void {
            wash.color = right ? Theme.green : Theme.red;
            (right ? staying : passing).restart();
        }

        x: column * 48
        y: row * 48
        width: across * 48 - Theme.gap
        height: down * 48 - Theme.gap

        SequentialAnimation {
            id: sliding
            PauseAnimation { duration: (tile.wanted ? tile.turn * 60 : (4 - tile.turn) * 30) * Theme.pace }
            // Clean for next time
            ScriptAction { script: if (tile.wanted) wash.opacity = 0 }
            NumberAnimation {
                target: tile
                property: "shown"
                to: tile.wanted ? 1 : 0
                duration: (tile.wanted ? 420 : 220) * Theme.pace
                easing.type: Easing.BezierSpline
                easing.bezierCurve: tile.wanted ? Theme.outCurve : Theme.inCurve
            }
        }

        Item {
            width: Math.round(tile.width * tile.shown)
            height: tile.height
            clip: true
            visible: width > 0

            Rectangle {
                width: tile.width
                height: tile.height
                color: tile.pressable && press.containsMouse ? Qt.lighter(tile.fill, 1.25) : tile.fill
                Behavior on color {
                    ColorAnimation { duration: 120 }
                }
            }
            Rectangle {
                id: wash
                width: tile.width
                height: tile.height
                opacity: 0
            }
            Item {
                id: body
                width: tile.width
                height: tile.height
            }
            MouseArea {
                id: press
                anchors.fill: parent
                enabled: tile.pressable && root.open
                visible: tile.pressable
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tile.pressed()
            }
        }

        SequentialAnimation {
            id: passing
            PauseAnimation { duration: tile.turn * 55 * Theme.pace }
            NumberAnimation { target: wash; property: "opacity"; to: 1; duration: 140 * Theme.pace; easing.type: Easing.OutQuad }
            NumberAnimation { target: wash; property: "opacity"; to: 0; duration: 380 * Theme.pace; easing.type: Easing.OutQuad }
        }
        SequentialAnimation {
            id: staying
            PauseAnimation { duration: tile.turn * 40 * Theme.pace }
            NumberAnimation { target: wash; property: "opacity"; to: 1; duration: 150 * Theme.pace; easing.type: Easing.OutQuad }
        }
    }

    Item {
        id: tiles

        // Grows to fit, so a long command is never cut short without you seeing it
        readonly property int tall: Math.max(2, Math.ceil((words.implicitHeight + 24 + Theme.gap) / 48))

        anchors.centerIn: parent
        width: 10 * 48 - Theme.gap
        height: (tall + 2) * 48 - Theme.gap

        Tile {
            column: 0; row: 0; across: 2; down: tiles.tall; turn: 0
            fill: Theme.violet
            Icon {
                anchors.centerIn: parent
                size: 44
                visible: root.picture === ""
                name: root.glyph
                color: Theme.ink
            }
            Image {
                anchors.centerIn: parent
                width: 56
                height: 56
                sourceSize: Qt.size(112, 112)
                visible: root.picture !== ""
                source: root.picture
            }
        }
        Tile {
            column: 2; row: 0; across: 8; down: tiles.tall; turn: 1
            Column {
                id: words
                x: 14
                width: parent.width - 28
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Label {
                    color: Theme.white
                    width: parent.width
                    text: root.title
                    font.pixelSize: 22
                    weight: 700
                    wrapMode: Text.Wrap
                    maximumLineCount: 5
                    elide: Text.ElideRight
                }
                Label {
                    color: Theme.white
                    width: parent.width
                    visible: text !== ""
                    text: root.detail
                    wrapMode: Text.Wrap
                    maximumLineCount: 10
                    elide: Text.ElideRight
                }
            }
        }

        Tile {
            id: field
            readonly property bool plain: root.request?.responseVisible ?? false
            column: 0; row: tiles.tall; across: 9; turn: 2

            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.width: Theme.stroke
                border.color: root.failed ? Theme.red : Theme.violet
            }
            Label {
                color: Theme.white
                x: 14
                width: parent.width - 28
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === "" || field.plain
                opacity: input.text === "" ? 0.75 : 1
                elide: input.text === "" ? Text.ElideRight : Text.ElideLeft
                text: input.text || root.hint || (root.request?.inputPrompt ?? "").trim().replace(/:$/, "") || "Password"
            }
            Row {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                visible: !field.plain
                Repeater {
                    model: Math.min(21, input.length)
                    Rectangle {
                        id: dot
                        required property int index
                        width: 12
                        height: 12
                        color: [Theme.pink, Theme.orange, Theme.yellow, Theme.green, Theme.blue][index % 5]
                        NumberAnimation on scale { from: 0; to: 1; duration: 200 * Theme.pace; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.outCurve }

                        // They take turns while it's being checked
                        SequentialAnimation on opacity {
                            running: root.checking
                            loops: Animation.Infinite
                            alwaysRunToEnd: true
                            PauseAnimation { duration: dot.index * 45 * Theme.pace }
                            NumberAnimation { to: 0.25; duration: 180 * Theme.pace }
                            NumberAnimation { to: 1; duration: 180 * Theme.pace }
                            PauseAnimation { duration: (21 - dot.index) * 12 * Theme.pace }
                        }
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: input.forceActiveFocus()
            }
        }
        Tile {
            column: 9; row: tiles.tall; across: 1; turn: 3
            fill: Theme.green
            pressable: true
            onPressed: {
                root.send();
                input.forceActiveFocus();
            }
            Icon {
                anchors.centerIn: parent
                color: Theme.ink
                glyph: ({ fill: "M11 3l7 7-7 7z", line: "M2 10h11" })
            }
        }

        Tile {
            id: person
            visible: root.people.length > 1
            column: 0; row: tiles.tall + 1; across: 5; turn: 3
            pressable: true
            onPressed: root.nextPerson()
            Icon {
                color: Theme.white
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                glyph: ({ fill: "M6 2h8v8H6zM2 12h16v6H2z", line: "" })
            }
            Label {
                color: Theme.white
                // Keeps the last name while it folds away
                property string name: ""
                readonly property string now: root.request?.selectedIdentity?.string ?? ""
                onNowChanged: if (now !== "") name = now
                Component.onCompleted: name = now
                x: 44
                width: parent.width - x - 12
                anchors.verticalCenter: parent.verticalCenter
                text: name
                elide: Text.ElideRight
            }
        }
        Tile {
            column: person.visible ? 5 : 0; row: tiles.tall + 1; across: person.visible ? 5 : 10; turn: 4
            pressable: true
            onPressed: root.cancel()
            Icon {
                color: Theme.white
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                name: "clear"
            }
            Label {
                color: Theme.white
                x: 44
                anchors.verticalCenter: parent.verticalCenter
                text: "Cancel"
            }
        }
    }

    // Takes the typing, but never shows it
    TextInput {
        id: input
        width: 1
        height: 1
        opacity: 0
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        readOnly: !root.request || root.checking || root.failed
        onAccepted: root.send()
        Keys.onEscapePressed: root.cancel()
    }
}
