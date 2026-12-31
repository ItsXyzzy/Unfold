import Quickshell.Services.SystemTray
import QtQuick
import qs.core
import qs.parts

// An app running in the background, in the row above your notifications.
Block {
    id: root

    required property var item
    property bool selected: false
    signal opened
    signal asked

    readonly property string name: item?.title || item?.tooltipTitle || item?.id || "App"

    hinge: "right"
    width: Theme.tile
    height: Theme.tile

    Rectangle {
        anchors.fill: parent
        color: press.containsMouse ? Theme.lift : Theme.smoke
        Behavior on color { ColorAnimation { duration: 120 * Theme.pace } }
    }
    Image {
        id: logo
        anchors.centerIn: parent
        width: 26
        height: 26
        source: root.item?.icon ?? ""
        sourceSize: Qt.size(64, 64)
        asynchronous: true
        mipmap: true
    }
    // For apps with no icon
    Label {
        anchors.centerIn: parent
        visible: logo.status !== Image.Ready && logo.status !== Image.Loading
        text: root.name.charAt(0).toUpperCase()
        color: Theme.paper
        font.pixelSize: 20
        weight: 700
    }
    // Most of these icons are made for dark bars, so the app's colour goes around the edge
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: Theme.stroke
        border.color: root.selected ? Theme.paper : Theme.colorFor(root.item?.id || root.name)
    }
    // It wants something
    Rectangle {
        anchors.right: parent.right
        width: 10
        height: 10
        visible: root.item?.status === Status.NeedsAttention
        color: Theme.paper
    }
    readonly property alias hovered: press.containsMouse
    MouseArea {
        id: press
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.MiddleButton)
                root.item.secondaryActivate();
            else if (event.button === Qt.RightButton || root.item.onlyMenu)
                root.asked();
            else
                root.opened();
        }
        onWheel: event => root.item.scroll(event.angleDelta.y, false)
    }
}
