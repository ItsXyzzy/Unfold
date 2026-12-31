import Quickshell
import QtQuick
import qs.core
import qs.parts

// Drag a box or click a window. The screen's frozen while you choose, so menus stay put.
Item {
    id: root

    readonly property bool choosing: Capture.state === "choosing"
    readonly property bool counting: Capture.state === "counting"
    readonly property bool outlined: counting || Capture.recording && Capture.area !== null
    readonly property bool busy: choosing || outlined || dim.opacity > 0 || noted || noteFold > 0 || flash.opacity > 0
    readonly property color accent: Capture.video ? Theme.pink : Theme.violet

    // What's picked out so far: [x, y, width, height]
    property var box: [0, 0, 0, 0]
    // Slides between windows, but keeps up with the mouse when dragging
    property bool gliding: false
    property bool dragging: false
    property bool whole: false

    component Glide: NumberAnimation {
        duration: 220 * Theme.pace
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.outCurve
    }

    onChoosingChanged: {
        if (!choosing)
            return;
        noted = false;
        dragging = false;
        gliding = false;
        whole = false;
        point(Capture.windows[0] ?? [0, 0, width, height], false);
        keys.forceActiveFocus();
    }
    onCountingChanged: if (counting) counter.begin()

    function point(at: var, glide: bool): void {
        gliding = glide;
        box = at.map(Math.round);
    }
    function under(x: real, y: real): var {
        return Capture.windows.find(one => x >= one[0] && y >= one[1] && x < one[0] + one[2] && y < one[1] + one[3]) ?? null;
    }

    function take(): void {
        if (!choosing || box[2] < 2 || box[3] < 2)
            return;
        if (Capture.video) {
            const [x, y, w, h] = box;
            const all = whole || x <= 0 && y <= 0 && w >= width && h >= height;
            // Video needs even sizes
            Capture.count(all ? null : [x, y, w - w % 2, h - h % 2]);
            return;
        }
        // In the screen's real pixels, whatever the scaling
        const scale = frozen.sourceSize.width / width;
        cutter.cut = [Math.round(box[0] * scale), Math.round(box[1] * scale), Math.round(box[2] * scale), Math.round(box[3] * scale)];
        const file = Capture.newPicture();
        const ok = cutter.grabToImage(result => Capture.keep(file, result.saveToFile(file)), Qt.size(cutter.width, cutter.height));
        if (!ok)
            Capture.failed("Couldn't save it");
        flown = ok;
        flash.go();
        Capture.cancel();
        if (ok)
            flying.restart();
    }

    // The note in the corner
    readonly property alias note: note
    property bool noted: false
    property real noteFold: 0
    property bool flown: false
    property bool trouble: false
    property string title: ""
    property string detail: ""
    property string file: ""
    property string picture: ""
    function show(title: string, detail: string, file: string, picture: string): void {
        root.title = title;
        root.detail = detail;
        root.file = file;
        root.picture = picture;
        noted = true;
        staying.restart();
    }
    Connections {
        target: Capture
        function onFinished(title: string, detail: string, file: string, picture: string): void {
            root.trouble = false;
            root.flown = picture === "" && title === "Copied";
            root.show(title, detail, file, picture);
        }
        function onFailed(why: string): void {
            root.trouble = true;
            root.flown = false;
            root.show("Didn't work", why, "", "");
        }
    }
    Timer {
        id: staying
        interval: root.trouble ? 7000 : 4500
        onTriggered: noteHover.hovered ? restart() : root.noted = false
    }
    onNotedChanged: folding.restart()
    SequentialAnimation {
        id: folding
        PauseAnimation { duration: root.noted && root.flown ? 300 * Theme.pace : 0 }
        NumberAnimation {
            target: root
            property: "noteFold"
            to: root.noted ? 1 : 0
            duration: root.noted ? Theme.swingTime : 160 * Theme.pace
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.noted ? Theme.swingCurve : Theme.inCurve
        }
    }

    // Just for cutting pictures out of
    Item {
        id: cutter
        property var cut: [0, 0, 1, 1]
        // Out of sight, but it has to be drawable for this to work
        x: -width - 100
        width: cut[2]
        height: cut[3]
        clip: true
        Image {
            x: -cutter.cut[0]
            y: -cutter.cut[1]
            source: frozen.source
            smooth: false
        }
    }
    Image {
        id: frozen
        anchors.fill: parent
        // Kept after choosing, for the picture that flies to the corner
        source: Capture.shot === "" || Capture.state === "getting" || !root.busy ? "" : `file://${Capture.shot}`
        opacity: root.choosing ? 1 : 0
        smooth: sourceSize.width !== width
    }

    // Dark everywhere but the box
    Item {
        id: dim
        anchors.fill: parent
        opacity: root.choosing ? 0.6 : 0
        Behavior on opacity { NumberAnimation { duration: 180 * Theme.pace } }

        Rectangle { color: Theme.ink; width: parent.width; height: Math.max(0, frame.y) }
        Rectangle { color: Theme.ink; y: frame.y + frame.height; width: parent.width; height: Math.max(0, parent.height - y) }
        Rectangle { color: Theme.ink; y: frame.y; width: Math.max(0, frame.x); height: frame.height }
        Rectangle { color: Theme.ink; x: frame.x + frame.width; y: frame.y; width: Math.max(0, parent.width - x); height: frame.height }
    }
    Item {
        id: frame
        readonly property var at: root.outlined ? Capture.area ?? [0, 0, root.width, root.height] : root.box
        x: at[0]
        y: at[1]
        width: at[2]
        height: at[3]
        Behavior on x { enabled: root.gliding; Glide {} }
        Behavior on y { enabled: root.gliding; Glide {} }
        Behavior on width { enabled: root.gliding; Glide {} }
        Behavior on height { enabled: root.gliding; Glide {} }

        // Goes around the outside, so it's never in the recording
        Rectangle {
            anchors.fill: parent
            anchors.margins: -Theme.stroke
            visible: root.choosing || root.outlined
            color: "transparent"
            border.width: Theme.stroke
            border.color: root.outlined ? Theme.red : root.accent
        }
        Rectangle {
            readonly property bool inside: frame.y < height + 16
            x: inside ? Theme.gap : -Theme.stroke
            y: inside ? Theme.gap : -height - Theme.gap - Theme.stroke
            width: size.implicitWidth + 24
            height: 32
            visible: root.choosing
            color: root.accent
            Label {
                id: size
                readonly property real scale_: frozen.sourceSize.width > 0 ? frozen.sourceSize.width / root.width : 1
                x: 12
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: `${Math.round(root.box[2] * scale_)} x ${Math.round(root.box[3] * scale_)}`
                color: Theme.ink
                font.pixelSize: 15
            }
        }

        Rectangle {
            id: flash
            anchors.fill: parent
            color: Theme.white
            opacity: 0
            function go(): void {
                opacity = 0.85;
                fading.restart();
            }
            NumberAnimation { id: fading; target: flash; property: "opacity"; to: 0; duration: 320 * Theme.pace; easing.type: Easing.OutQuad }
        }

        Label {
            color: Theme.white
            id: counter
            property int number: 0
            property real lean: 0
            function begin(): void {
                number = 3;
                turning.restart();
            }
            anchors.centerIn: parent
            visible: root.counting
            text: number
            font.pixelSize: Math.max(48, Math.min(160, frame.height * 0.6))
            weight: 700
            style: Text.Outline
            styleColor: Theme.ink
            transform: Rotation {
                origin.x: counter.width / 2
                origin.y: counter.height / 2
                axis { x: 1; y: 0; z: 0 }
                angle: counter.lean
            }
            SequentialAnimation {
                id: turning
                running: false
                NumberAnimation { target: counter; property: "lean"; from: -90; to: 0; duration: 260 * Theme.pace; easing.type: Easing.OutBack }
                PauseAnimation { duration: 300 * Theme.pace }
                NumberAnimation { target: counter; property: "lean"; to: 90; duration: 120 * Theme.pace; easing.type: Easing.InQuad }
                onFinished: {
                    if (!root.counting)
                        return;
                    if (--counter.number > 0)
                        restart();
                    else
                        gone.restart();
                }
            }
            // A moment for the number to be off the screen
            Timer {
                id: gone
                interval: 60
                onTriggered: Capture.record()
            }
        }
    }

    MouseArea {
        id: mouse
        property point from
        anchors.fill: parent
        enabled: root.choosing
        visible: enabled
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.CrossCursor
        onPressed: event => {
            if (event.button === Qt.RightButton)
                Capture.cancel();
            else
                from = Qt.point(event.x, event.y);
        }
        onPositionChanged: event => {
            const x = Math.max(0, Math.min(width, event.x));
            const y = Math.max(0, Math.min(height, event.y));
            if (pressedButtons & Qt.LeftButton) {
                const wide = Math.abs(x - from.x);
                const tall = Math.abs(y - from.y);
                if (!root.dragging && wide + tall < 8)
                    return;
                root.dragging = true;
                root.point([Math.min(x, from.x), Math.min(y, from.y), wide, tall], false);
                return;
            }
            const window = root.under(x, y) ?? [0, 0, width, height];
            if (window.some((side, i) => Math.round(side) !== root.box[i]))
                root.point(window, true);
        }
        onReleased: event => {
            if (event.button !== Qt.LeftButton || !root.choosing)
                return;
            // A click takes whatever's lit up
            if (!root.dragging)
                root.point(root.under(event.x, event.y) ?? [0, 0, width, height], false);
            root.dragging = false;
            root.take();
        }
    }

    // One button along the bottom
    component Key: Item {
        id: key
        required property int step
        property string icon
        property string label: ""
        property bool on: false
        property color color: Theme.violet
        property bool shown: true
        readonly property bool out: root.choosing && !root.dragging && shown
        property real fold: 0
        signal pressed

        width: label === "" ? Theme.tile : words.implicitWidth + 58
        height: Theme.tile
        visible: fold > 0
        onOutChanged: swinging.restart()
        SequentialAnimation {
            id: swinging
            PauseAnimation { duration: key.out ? key.step * Theme.openStep : 0 }
            NumberAnimation {
                target: key
                property: "fold"
                to: key.out ? 1 : 0
                duration: key.out ? Theme.swingTime : Theme.closeTime
                easing.type: Easing.BezierSpline
                easing.bezierCurve: key.out ? Theme.swingCurve : Theme.inCurve
            }
        }
        transform: Rotation {
            origin.x: key.width / 2
            origin.y: key.height
            axis { x: 1; y: 0; z: 0 }
            angle: (1 - key.fold) * 90
        }

        Rectangle {
            anchors.fill: parent
            color: key.on ? key.color : press.containsMouse ? "#3A2F56" : "#2B2145"
            Behavior on color { ColorAnimation { duration: 140 * Theme.pace } }
        }
        Icon {
            x: 10
            y: 10
            name: key.icon
            color: key.on ? Theme.ink : Theme.white
        }
        Label {
            id: words
            x: 42
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: key.label
            font.pixelSize: 16
            color: key.on ? Theme.ink : Theme.white
        }
        MouseArea {
            id: press
            anchors.fill: parent
            hoverEnabled: true
            enabled: key.out
            cursorShape: Qt.PointingHandCursor
            onClicked: key.pressed()
        }
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 64
        spacing: Theme.gap

        Key { step: 0; icon: "camera"; on: !Capture.video; onPressed: Capture.video = false }
        Key { step: 1; icon: "film"; color: Theme.pink; on: Capture.video; onPressed: Capture.video = true }
        Item { width: Theme.gap; height: 1 }
        Key {
            step: 2
            icon: "screen"
            label: "Whole screen"
            onPressed: root.takeAll()
        }
        Key { step: 3; shown: Capture.video; icon: Capture.sound ? "volume" : "muted"; label: "Sound"; color: Theme.green; on: Capture.sound; onPressed: Capture.choose(!Capture.sound, Capture.mic) }
        Key { step: 4; shown: Capture.video; icon: "mic"; label: "Mic"; color: Theme.green; on: Capture.mic; onPressed: Capture.choose(Capture.sound, !Capture.mic) }
        Key { step: 5; icon: "clear"; onPressed: Capture.cancel() }
    }
    function takeAll(): void {
        point([0, 0, width, height], true);
        whole = true;
        sweeping.restart();
    }
    // Long enough to see it reach the edges
    Timer {
        id: sweeping
        interval: 240 * Theme.pace
        onTriggered: root.take()
    }

    Item {
        id: keys
        Keys.onPressed: event => {
            event.accepted = true;
            if (event.key === Qt.Key_Escape)
                Capture.cancel();
            else if (!root.choosing)
                return;
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                root.take();
            else if (event.key === Qt.Key_Tab)
                Capture.video = !Capture.video;
            else if (event.key === Qt.Key_Space)
                root.takeAll();
        }
    }

    Item {
        id: note
        x: parent.width - width - Theme.gap
        y: parent.height - height - Theme.gap
        width: 328
        height: 88
        visible: root.noteFold > 0
        antialiasing: true
        layer.enabled: root.noteFold > 0 && root.noteFold !== 1
        layer.smooth: true
        layer.samples: 4
        transform: Rotation {
            origin.x: note.width
            axis { x: 0; y: 1; z: 0 }
            angle: (1 - root.noteFold) * -90
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.smoke
        }
        Rectangle {
            width: 136
            height: parent.height
            color: root.trouble ? Theme.red : root.accent
            Icon {
                anchors.centerIn: parent
                size: 32
                name: root.trouble ? "clear" : Capture.video ? "film" : "camera"
                color: Theme.ink
            }
            Image {
                anchors.fill: parent
                source: root.picture === "" ? "" : `file://${root.picture}`
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Label {
            x: 148
            y: 18
            width: parent.width - x - 10
            text: root.title
            weight: 700
            elide: Text.ElideRight
        }
        Label {
            x: 148
            y: 42
            width: parent.width - x - 10
            text: root.detail
            font.pixelSize: 15
            lineHeight: 0.95
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        HoverHandler { id: noteHover }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.file !== "")
                    Quickshell.execDetached(["xdg-open", root.file]);
                root.noted = false;
            }
        }
    }

    // The picture you took, shrinking into the note
    Item {
        id: flyer
        property real way: 0
        readonly property var from: root.box
        readonly property var to: [note.x, note.y, 136, 88]
        function between(i: int): real {
            return from[i] + (to[i] - from[i]) * way;
        }
        x: between(0)
        y: between(1)
        width: between(2)
        height: between(3)
        clip: true
        visible: root.flown && !root.choosing && (flying.running || root.noteFold > 0)
        opacity: flying.running ? 1 : root.noteFold

        Image {
            readonly property real fill: Math.max(flyer.width / Math.max(1, flyer.from[2]), flyer.height / Math.max(1, flyer.from[3]))
            source: frozen.source
            mipmap: true
            width: root.width * fill
            height: root.height * fill
            x: (flyer.width - flyer.from[2] * fill) / 2 - flyer.from[0] * fill
            y: (flyer.height - flyer.from[3] * fill) / 2 - flyer.from[1] * fill
        }
        NumberAnimation {
            id: flying
            target: flyer
            property: "way"
            from: 0
            to: 1
            duration: 520 * Theme.pace
            easing.type: Easing.InOutCubic
        }
    }
}
