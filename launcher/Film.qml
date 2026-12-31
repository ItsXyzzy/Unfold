import QtMultimedia
import QtQuick

// A video wallpaper. Always silent, and shows nothing until it has a picture.
Item {
    id: root

    property string file: ""
    property bool playing: false
    readonly property bool started: output.visible

    onPlayingChanged: go()
    onFileChanged: {
        output.visible = false;
        player.stop();
        player.source = file;
        go();
    }
    function go(): void {
        if (file === "")
            return;
        if (playing)
            player.play();
        // Not before it's begun, or it would never have a frame to hold
        else if (player.playbackState === MediaPlayer.PlayingState)
            player.pause();
    }

    MediaPlayer {
        id: player
        videoOutput: output
        loops: MediaPlayer.Infinite
        onErrorOccurred: (error, why) => console.warn("Couldn't play the wallpaper:", why)
    }
    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        visible: false
    }
    Connections {
        target: output.videoSink
        function onVideoFrameChanged(): void {
            if (player.playbackState !== MediaPlayer.StoppedState)
                output.visible = true;
        }
    }
}
