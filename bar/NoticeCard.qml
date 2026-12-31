import Quickshell.Services.Notifications
import QtQuick
import qs.core
import qs.parts
import qs.services

// One notification. Unfolds from the bell when it arrives, folds away again,
// and stays in the bell's list until it's dismissed.
Block {
    id: root

    required property var notice

    readonly property string app: notice?.appName || "Notification"
    readonly property bool urgent: notice?.urgency === NotificationUrgency.Critical
    readonly property color accent: urgent ? Theme.red : Theme.colorFor(app)
    readonly property var buttons: [...(notice?.actions ?? [])].filter(a => a.identifier !== "default" && a.text).slice(0, 2)
    readonly property bool leaving: going.running

    readonly property var mark: Notices.mark(notice)
    readonly property string icon: mark ? mark.logo : Notices.icon(notice)
    // Someone's face, a screenshot, a cover. Most don't have one.
    readonly property string photo: Notices.photo(notice)
    readonly property bool pictured: photo !== "" && picture.status !== Image.Error
    // The words stop short of it
    readonly property int textEnd: width - (pictured ? picture.width : 0)

    hinge: "right"
    width: 344
    height: buttons.length > 0 ? 136 : 88
    held: leaving

    function popUp(): void {
        pop = true;
        const time = Notices.stay(notice);
        if (time > 0) {
            stay.interval = time;
            stay.restart();
        }
    }

    // Folds away first, then really goes
    function dismiss(wait: int): void {
        if (going.running)
            return;
        going.interval = wait + Theme.closeTime + 60;
        folding.interval = Math.max(1, wait);
        folding.restart();
        going.restart();
    }

    function press(): void {
        const main = [...(notice?.actions ?? [])].find(a => a.identifier === "default");
        const app = Notices.sender(notice);
        const home = Desktop.windowOf([notice?.desktopEntry, notice?.appName, app?.id, app?.startupClass]);
        if (main)
            main.invoke();
        // It can't show itself from inside a special workspace, so open that too
        if (Desktop.tucked(home))
            Desktop.jumpTo(home);
        dismiss(0);
    }

    Timer {
        id: stay
        onTriggered: {
            // Don't snatch it away while someone's reading it
            if (hover.hovered)
                restart();
            else if (root.notice?.transient)
                root.dismiss(0);
            else
                root.pop = false;
        }
    }
    Timer {
        id: folding
        onTriggered: root.pop = false
    }
    Timer {
        id: going
        onTriggered: root.notice?.dismiss()
    }
    HoverHandler { id: hover }

    // An app can rewrite a notification that's already here
    Connections {
        target: root.notice
        function onSummaryChanged(): void { if (!Notices.quiet) root.popUp(); }
        function onBodyChanged(): void { if (!Notices.quiet) root.popUp(); }
    }

    Behavior on y {
        enabled: root.visible
        NumberAnimation { duration: 220 * Theme.pace; easing.type: Easing.OutCubic }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.smoke
    }
    Image {
        id: picture
        x: root.width - width
        width: 88
        height: 88
        visible: root.pictured
        source: root.photo
        sourceSize: Qt.size(176, 176)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }
    // The app
    Rectangle {
        width: Theme.tile
        height: Theme.tile
        color: root.accent

        Image {
            id: logo
            anchors.centerIn: parent
            width: root.mark ? 22 : 26
            height: width
            source: root.icon
            sourceSize: Qt.size(64, 64)
            asynchronous: true
            mipmap: true
        }
        Icon {
            anchors.centerIn: parent
            visible: name !== ""
            name: root.mark?.glyph ?? ""
            color: Theme.ink
        }
        // For apps with no icon
        Label {
            anchors.centerIn: parent
            visible: !root.mark?.glyph && logo.status !== Image.Ready && logo.status !== Image.Loading
            text: root.app.charAt(0).toUpperCase()
            color: Theme.ink
            font.pixelSize: 20
            weight: 700
        }
    }
    Label {
        x: 50
        width: root.textEnd - x - 60
        height: Theme.tile
        verticalAlignment: Text.AlignVCenter
        text: Notices.plain(root.notice?.summary ?? "") || root.app
        weight: 700
        elide: Text.ElideRight
    }
    Label {
        x: root.textEnd - width - 12
        height: Theme.tile
        verticalAlignment: Text.AlignVCenter
        text: Notices.age(root.notice)
        font.pixelSize: 14
        opacity: 0.7
    }
    Label {
        x: 50
        y: 42
        width: root.textEnd - x - 14
        text: Notices.plain(root.notice?.body ?? "") || root.app
        font.pixelSize: 15
        lineHeight: 0.95
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }
    Rectangle {
        anchors.fill: parent
        visible: root.urgent
        color: "transparent"
        border.width: Theme.stroke
        border.color: root.accent
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.LeftButton ? root.press() : root.dismiss(0)
    }

    Row {
        x: 50
        y: 92
        spacing: Theme.gap
        Repeater {
            model: root.buttons
            Rectangle {
                id: button
                required property var modelData

                width: (root.width - 50 - 10 - Theme.gap * (root.buttons.length - 1)) / root.buttons.length
                height: 36
                color: press.containsPress ? root.accent : "transparent"
                border.width: press.containsPress ? 0 : Theme.stroke
                border.color: Theme.idle

                Label {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: button.modelData?.text ?? ""
                    color: press.containsPress ? Theme.ink : Theme.paper
                    font.pixelSize: 15
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: press
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        button.modelData.invoke();
                        root.dismiss(0);
                    }
                }
            }
        }
    }
}
