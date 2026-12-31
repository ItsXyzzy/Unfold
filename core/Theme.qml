pragma Singleton

import Quickshell
import Quickshell.Services.UPower
import QtQuick

// Every colour, size and timing lives here.
Singleton {
    id: root

    // Grid: 40px tiles, 8px gaps
    readonly property int tile: 40
    readonly property int gap: 8
    readonly property int stroke: 3

    readonly property color ink: "#120C20"
    // Always white, for places that are always dark
    readonly property color white: "#FFFFFF"
    // What tiles are made of: smoke, glass, black or white. Set by Prefs.qml, like the speed below,
    // and Locker.qml says when it's locked. Nothing in here can go and ask them, or they'd each
    // be waiting on the other to start.
    property string tiles: "smoke"
    property bool locked: false
    property real speed: 1
    // Everything turns light if you pick white tiles, except the lock screen
    readonly property bool light: tiles === "white" && !locked
    // What's written on the tiles, and what's written on something filled with that
    property color paper: light ? ink : white
    property color reverse: light ? white : ink
    // Your six colours. The launcher's wallpaper switcher can use the wallpaper's instead.
    readonly property var yours: ({
            pink: "#FF6B97",
            orange: "#FF8F4A",
            yellow: "#FFD23F",
            green: "#4FE0A0",
            blue: "#58B4FF",
            violet: "#B08CFF"
        })
    // The six in use, set by Hues.qml
    property var picked: yours
    property color pink: picked.pink
    property color orange: picked.orange
    property color yellow: picked.yellow
    property color green: picked.green
    property color blue: picked.blue
    property color violet: picked.violet
    // Only for warnings, so it never changes
    readonly property color red: "#FF5A5A"

    property color smoke: light ? white : locked ? Qt.alpha(ink, 0.8) : ({ glass: Qt.alpha(ink, 0.52), black: "#000000" })[tiles] ?? Qt.alpha(ink, 0.8)
    property color idle: light ? Qt.alpha(ink, 0.28) : Qt.alpha(white, 0.34)
    // A tile with the mouse over it
    readonly property color lift: light ? "#E3DDEF" : "#3A2F56"
    readonly property real tint: 0.45

    // Pick one: chivo, barlow, archivo, schibsted, saira, chakra
    // Or try one without editing: UNFOLD_FONT=barlow qs -p ~/Github/unfold
    readonly property string fontChoice: Quickshell.env("UNFOLD_FONT") || "barlow"
    readonly property var fonts: ({
            chivo: ["ChivoMono.ttf"],
            barlow: ["Barlow-SemiBold.ttf", "Barlow-Bold.ttf"],
            archivo: ["Archivo.ttf"],
            schibsted: ["SchibstedGrotesk.ttf"],
            saira: ["Saira.ttf"],
            chakra: ["ChakraPetch-SemiBold.ttf", "ChakraPetch-Bold.ttf"]
        })
    readonly property var fontFiles: fonts[fontChoice] ?? fonts.barlow
    readonly property bool variableFont: fontFiles.length === 1
    readonly property bool fontReady: regular.status === FontLoader.Ready && (variableFont || bold.status === FontLoader.Ready)
    readonly property string font: fontReady ? regular.name : "sans-serif"

    // UNFOLD_SLOW=1 plays everything at a fifth of the speed
    readonly property real pace: Quickshell.env("UNFOLD_SLOW") ? 5 : speed

    // Receive notifications. UNFOLD_NOTIFY=0 leaves them to another shell.
    readonly property bool notifications: Quickshell.env("UNFOLD_NOTIFY") !== "0"

    // Tiles that change by themselves: weather, performance and music.
    // They keep still in power saver mode, to go easy on the battery.
    readonly property bool ticker: true
    readonly property bool lively: ticker && PowerProfiles.profile !== PowerProfile.PowerSaver

    // Look lyrics up on lrclib.net. It's sent the name of what you're playing.
    readonly property bool lyrics: true

    // Where the weather is for, like "Dublin". Empty guesses from your internet address.
    readonly property string place: ""

    // Where your notes are kept. Empty is Documents/Notes.
    readonly property string notes: ""

    // Use this lock screen for the Lock and Sleep buttons. False asks your other shell instead.
    // Practise first: see the README.
    readonly property bool lock: true

    // Your name on the lock screen. Empty uses your login name.
    // Or start it with UNFOLD_NAME=Sam in front, and leave this file alone.
    readonly property string me: Quickshell.env("UNFOLD_NAME") ?? ""

    // The folder of pictures to pick a wallpaper from, for the desktop and the lock screen
    readonly property string wallpapers: Quickshell.shellPath("Wallpaper")

    // The same name always gets the same colour
    function colorFor(name: string): color {
        return root[hueFor(name)];
    }
    function hueFor(name: string): string {
        const colors = ["pink", "orange", "yellow", "green", "blue", "violet"];
        let at = 0;
        for (const c of name)
            at = (at * 31 + c.charCodeAt(0)) % 9973;
        return colors[at % colors.length];
    }

    // Hover
    readonly property int openDelay: 70
    readonly property int closeDelay: 260

    // Motion, in ms
    readonly property int stretchTime: 260 * pace
    readonly property int swingTime: 380 * pace
    readonly property int fillTime: 420 * pace
    readonly property int openStep: 42 * pace
    readonly property int closeTime: 115 * pace
    readonly property int closeStep: 5 * pace

    readonly property list<real> outCurve: [0.2, 0.9, 0.3, 1, 1, 1]
    readonly property list<real> swingCurve: [0.2, 1.25, 0.35, 1, 1, 1]
    readonly property list<real> inCurve: [0.5, 0, 0.9, 0.5, 1, 1]

    // They fade from one set to the next, but not while starting up
    property bool fading: false
    component Fade: ColorAnimation { duration: 500 * root.pace; easing.type: Easing.InOutQuad }
    component Shade: ColorAnimation { duration: 220 * root.pace }
    Behavior on paper { enabled: root.fading; Shade {} }
    Behavior on reverse { enabled: root.fading; Shade {} }
    Behavior on smoke { enabled: root.fading; Shade {} }
    Behavior on idle { enabled: root.fading; Shade {} }
    Behavior on pink { enabled: root.fading; Fade {} }
    Behavior on orange { enabled: root.fading; Fade {} }
    Behavior on yellow { enabled: root.fading; Fade {} }
    Behavior on green { enabled: root.fading; Fade {} }
    Behavior on blue { enabled: root.fading; Fade {} }
    Behavior on violet { enabled: root.fading; Fade {} }

    FontLoader {
        id: regular
        source: Qt.resolvedUrl("../fonts/" + root.fontFiles[0])
    }
    // Some fonts keep bold in a second file
    FontLoader {
        id: bold
        source: root.fontFiles.length > 1 ? Qt.resolvedUrl("../fonts/" + root.fontFiles[1]) : ""
    }
}
