pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

Singleton {
    id: root

    // playerctld only repeats what the real players say
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.includes("playerctld"))

    // Whatever's playing wins, then the one you picked, then the last one that played
    property string picked: ""
    property string recent: ""
    readonly property var player: {
        const playing = players.filter(p => p.isPlaying);
        const pool = playing.length > 0 ? playing : players;
        return pool.find(p => p.dbusName === picked) ?? pool.find(p => p.dbusName === recent) ?? pool[0] ?? null;
    }
    readonly property bool playing: player?.isPlaying ?? false
    // Remembered a moment later, so choosing a player never depends on itself
    onPlayingChanged: Qt.callLater(remember)
    onPlayerChanged: Qt.callLater(remember)

    function remember(): void {
        if (player?.isPlaying && recent !== player.dbusName)
            recent = player.dbusName;
    }

    readonly property string title: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist || player?.trackAlbum || ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property real length: player?.lengthSupported ? player.length : 0
    readonly property real position: player?.positionSupported ? player.position : 0
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0

    function pick(which: var): void {
        for (const other of players) {
            if (other !== which && other.isPlaying && other.canPause)
                other.pause();
        }
        picked = which.dbusName;
        if (which.canPlay && !which.isPlaying)
            which.play();
    }

    function seek(to: real): void {
        if (player?.canSeek && length > 0)
            player.position = Math.max(0, Math.min(1, to)) * length;
    }

    function clock(seconds: real): string {
        const s = Math.max(0, Math.floor(seconds));
        const minutes = Math.floor(s / 60) % 60;
        const hours = Math.floor(s / 3600);
        const tail = `${String(s % 60).padStart(2, "0")}`;
        return hours > 0 ? `${hours}:${String(minutes).padStart(2, "0")}:${tail}` : `${minutes}:${tail}`;
    }

    // Players don't announce their position, so it has to be asked for
    Timer {
        running: root.playing
        interval: 1000
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // Low notes on the left, high on the right, each from 0 to 1.
    // cava does the listening. It asks for sound in small quick pieces, and everything
    // that's playing has to change step when it joins or leaves, which you can hear.
    // So it stays for as long as there's a player, whether the bars are on screen or not.
    readonly property int bars: 22 // the same number as in cava.conf
    // How many things on screen want the bars, and how many sections are open
    property int watchers: 0
    property int opened: 0
    readonly property bool around: player !== null
    // Players can vanish for a moment between tracks
    property bool lingering: false
    onAroundChanged: {
        lingering = !around;
        if (!around)
            leaving.restart();
    }
    Timer {
        id: leaving
        interval: 60000
        onTriggered: root.lingering = false
    }
    readonly property bool listening: around || lingering
    onWatchersChanged: if (watchers === 0) levels = Array(bars).fill(0)
    property var levels: Array(bars).fill(0)
    property bool cavaMissing: false

    Process {
        command: ["cava", "-p", Quickshell.shellPath("cava.conf")]
        running: root.listening
        onRunningChanged: {
            root.cavaMissing = !running && root.listening;
            if (!running)
                root.levels = Array(root.bars).fill(0);
        }
        stdout: SplitParser {
            onRead: line => {
                // Nobody's looking, so don't spend anything on it
                if (root.watchers === 0)
                    return;
                const heard = line.split(";");
                if (heard.length >= root.bars)
                    root.levels = heard.slice(0, root.bars).map(n => Math.min(1, n / 100));
            }
        }
    }
}
