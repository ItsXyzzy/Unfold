import QtQuick
import qs.core

// Draws the wallpaper. A new one unfolds over the old one, in a wave from the bar.
Item {
    id: root

    // The picture to show, as a url
    property string source: ""
    // Whether a video may run just now
    property bool playing: true

    // Three tiles of the bar's grid
    readonly property int block: 3 * (Theme.tile + Theme.gap)
    // An even number, so the wave has a middle to start from
    readonly property int columns: Math.ceil(width / block / 2) * 2
    readonly property int rows: Math.ceil(height / block)
    readonly property real inset: Math.round((width - columns * block) / 2)

    // What's up now, what's loading, and what's unfolding. Kept here because an Image
    // hands its source back with the spaces changed, so comparing with that never matches.
    property string up: ""
    property string loading: ""
    property string coming: ""
    readonly property bool unfolding: coming !== ""

    // Changing again halfway through waits its turn, and only the last one counts
    function check(): void {
        if (unfolding || source === "" || source === up)
            return;
        if (up === "")
            up = source;
        else {
            loading = source;
            if (next.status === Image.Ready)
                coming = source;
        }
    }
    function finish(): void {
        up = coming;
        coming = "";
        check();
    }
    onSourceChanged: check()
    Component.onCompleted: check()

    component Picture: Image {
        width: root.width
        height: root.height
        fillMode: Image.PreserveAspectCrop
        // No bigger than the screen needs
        sourceSize: Qt.size(Math.ceil(root.width * Screen.devicePixelRatio), Math.ceil(root.height * Screen.devicePixelRatio))
        asynchronous: true
    }

    Picture { source: root.up }
    // The video goes over its own first frame, so you can't see the join.
    // On its own like this, everything else still works without Qt's video support.
    Loader {
        id: film
        readonly property string file: Wallpapers.film(root.up)
        anchors.fill: parent
        active: file !== ""
        source: "Film.qml"
        onStatusChanged: if (status === Loader.Error) console.warn("Video wallpapers need qt6-multimedia and qt6-multimedia-ffmpeg")
        Binding { target: film.item; property: "file"; value: film.file; when: film.status === Loader.Ready }
        Binding { target: film.item; property: "playing"; value: root.playing; when: film.status === Loader.Ready }
    }
    // Loads out of sight, so the blocks have something to show from the start
    Picture {
        id: next
        visible: false
        source: root.loading
        onStatusChanged: if (status === Image.Ready) root.check()
    }

    // Long enough for the last block to land
    Timer {
        running: root.unfolding
        interval: ((root.rows - 1) * 88 + root.columns / 2 * 30 + 480) * Theme.pace
        onTriggered: root.finish()
    }

    Repeater {
        model: root.unfolding ? root.rows * root.columns : 0

        Item {
            id: piece
            required property int index
            readonly property int column: index % root.columns
            readonly property int row: Math.floor(index / root.columns)
            // 0 folded away, 1 flat
            property real fold: 0

            x: root.inset + column * root.block
            y: row * root.block
            width: root.block
            height: root.block
            clip: true
            visible: fold > 0
            // Hinged on its top edge. Squashing looks the same as turning from straight on,
            // and is far less work for a whole screen of blocks.
            transform: Scale { yScale: Math.cos(Math.max(0, 1 - piece.fold) * Math.PI / 2) }

            Picture {
                x: -piece.x
                y: -piece.y
                source: root.coming
            }
            Rectangle {
                anchors.fill: parent
                color: Theme.ink
                opacity: Math.max(0, 1 - piece.fold) * 0.55
            }

            SequentialAnimation on fold {
                PauseAnimation { duration: (piece.row * 88 + Math.abs(piece.column + 0.5 - root.columns / 2) * 30) * Theme.pace }
                NumberAnimation {
                    to: 1
                    duration: 420 * Theme.pace
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.swingCurve
                }
            }
        }
    }
}
