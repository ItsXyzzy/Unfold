import QtQuick
import qs.core
import qs.parts
import qs.services

// The lyrics. Timed ones follow the song, and clicking a line jumps to it.
// Ones without timings just scroll.
Block {
    id: root

    width: 472
    height: 136
    held: Lyrics.state !== "found"

    Rectangle {
        anchors.fill: parent
        color: Theme.smoke
    }
    ListView {
        id: list
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        clip: true
        model: Lyrics.lines
        interactive: !Lyrics.synced
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: Lyrics.current
        header: Item { height: 12 }
        footer: Item { height: 12 }

        // Keeps the current line near the middle
        highlightRangeMode: Lyrics.synced ? ListView.ApplyRange : ListView.NoHighlightRange
        highlightFollowsCurrentItem: Lyrics.synced
        preferredHighlightBegin: 44
        preferredHighlightEnd: 92
        highlightMoveDuration: 380 * Theme.pace
        highlightMoveVelocity: -1

        delegate: Label {
            id: line
            required property var modelData
            required property int index
            readonly property bool now: index === Lyrics.current

            width: list.width
            topPadding: 4
            bottomPadding: 4
            text: modelData.text
            wrapMode: Text.WordWrap
            font.pixelSize: 20
            weight: 700
            opacity: now || !Lyrics.synced ? 1 : press.containsMouse ? 0.7 : 0.35
            Behavior on opacity { NumberAnimation { duration: 220 * Theme.pace } }

            MouseArea {
                id: press
                anchors.fill: parent
                enabled: Lyrics.synced && Media.length > 0 && (Media.player?.canSeek ?? false)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Media.seek(line.modelData.at / Media.length)
            }
        }
    }
}
