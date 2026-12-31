import QtQuick
import QtQuick.Shapes
import qs.core

// Square icons drawn on a 20x20 grid. "fill" is solid, "line" is stroked.
Item {
    id: root

    property string name
    property color color: Theme.paper
    property real size: 20
    // Draws a simpler way. On the lock screen the usual way loses icons once nothing's moving.
    property bool steady: false

    readonly property var glyphs: ({
            timer: { fill: "M4 1h12v3H4zM4 16h12v3H4zM6 5h8l-3 5 3 5H6l3-5z", line: "" },
            focus: { fill: "M8 8h4v4H8z", line: "M3 3h14v14H3z" },
            watch: { fill: "M7 0h6v3H7z", line: "M4 5h12v13H4zM10 8v5" },
            world: { fill: "", line: "M3 3h14v14H3zM3 10h14M10 3v14" },
            soon: { fill: "M4 2h2v4H4zM14 2h2v4h-2zM6 11h4v3H6z", line: "M3 5h14v12H3z" },
            flag: { fill: "M6 3h11v8H6z", line: "M4 2v17" },
            menu: { fill: "M3 3h6v6H3zM11 3h6v6h-6zM3 11h6v6H3zM11 11h6v6h-6z", line: "" },
            picture: { fill: "M12 6h3v3h-3z", line: "M2 3h16v14H2zM2 15l5-5 4 4 2-2 5 4" },
            clips: { fill: "M7 1h6v4H7zM6 8h8v2H6zM6 12h5v2H6z", line: "M7 3H3v15h14V3h-4" },
            camera: { fill: "M8 9h4v4H8z", line: "M2 6h16v10H2zM7 6V3h6v3" },
            film: { fill: "M13 10l5-4v8z", line: "M2 5h11v10H2z" },
            screen: { fill: "", line: "M2 3h16v11H2zM6 18h8" },
            mic: { fill: "M7 1h6v10H7z", line: "M4 9v5h12V9M10 14v5" },
            find: { fill: "", line: "M3 3h10v10H3zM13 13l5 5" },
            terminal: { fill: "", line: "M2 4l6 6-6 6M10 16h8" },
            calculator: { fill: "M6 5h8v3H6zM6 11h3v2H6zM11 11h3v2h-3zM6 14h3v2H6zM11 14h3v2h-3z", line: "M3 2h14v16H3z" },
            sun: { fill: "M6 6h8v8H6zM9 0h2v4H9zM9 16h2v4H9zM0 9h4v2H0zM16 9h4v2h-4z", line: "" },
            cloud: { fill: "M6 4h7v4h5v8H2V9h4z", line: "" },
            rain: { fill: "M3 3h14v7H3z", line: "M5 12v5M10 13v5M15 12v5" },
            snow: { fill: "M3 3h14v7H3zM4 12h3v3H4zM9 15h3v3H9zM14 12h3v3h-3z", line: "" },
            storm: { fill: "M3 2h14v7H3zM10 9h4l-3 4h3l-6 7 2-5H7z", line: "" },
            fog: { fill: "M3 3h14v3H3zM1 8h14v3H1zM5 13h14v3H5z", line: "" },
            wind: { fill: "", line: "M1 6h11V2M1 10h16V6M1 14h9v4" },
            sunset: { fill: "M5 8h10v5H5zM9 2h2v4H9zM1 15h18v3H1z", line: "" },
            thermometer: { fill: "M7 12h6v6H7zM9 5h2v8H9z", line: "M7 12V2h6v10" },
            sliders: { fill: "M2 11h5v4H2zM8 4h5v4H8zM14 9h4v4h-4z", line: "M4.5 2v16M10.5 2v16M16 2v16" },
            flat: { fill: "", line: "M3 4v12M17 4v12M3 10h14" },
            volume: { fill: "M2 7h4l5-4v14l-5-4H2z", line: "M14 7v6M17.5 4v12" },
            muted: { fill: "M2 7h4l5-4v14l-5-4H2z", line: "M13.5 7l5 6M18.5 7l-5 6" },
            speaker: { fill: "M8 4h4v3H8zM7 10h6v6H7z", line: "M4 2h12v16H4z" },
            previous: { fill: "M13 3v14L4 10z", line: "" },
            next: { fill: "M7 3v14l9-7z", line: "" },
            wifi: { fill: "M10 14l3 3-3 3-3-3z", line: "M5 13.500l5-5 5 5M2.500 10l7.500-7 7.500 7" },
            bluetooth: { fill: "", line: "M5 6l10 8-5 4V2l5 4-10 8" },
            battery: { fill: "M4 8h8v4H4zM18 8h2v4h-2z", line: "M2 5.5h15v9H2z" },
            bolt: { fill: "M11 1L3 12h6l-1 7 9-11h-6z", line: "" },
            moon: { fill: "M3 3h7v7h7v7H3z", line: "" },
            square: { fill: "M4 4h12v12H4z", line: "" },
            lock: { fill: "M3 9h14v9H3z", line: "M6 9V3h8v6" },
            mouse: { fill: "M9 5h2v5H9z", line: "M5 2h10v16H5z" },
            keyboard: { fill: "M5 8h2v2H5zM9 8h2v2H9zM13 8h2v2h-2zM6 12h8v1.5H6z", line: "M2 5h16v11H2z" },
            gamepad: { fill: "M7 2h6v5h5v6h-5v5H7v-5H2V7h5z", line: "" },
            phone: { fill: "M8 14h4v2H8z", line: "M5 2h10v16H5z" },
            music: { fill: "M3 13h5v5H3zM12 11h5v5h-5z", line: "M7 15V4h9v9" },
            play: { fill: "M4 2v16l13-8z", line: "" },
            pause: { fill: "M4 3h4v14H4zM12 3h4v14h-4z", line: "" },
            back: { fill: "M3 3h3v14H3zM17 3v14L7 10z", line: "" },
            skip: { fill: "M14 3h3v14h-3zM3 3v14l10-7z", line: "" },
            bell: { fill: "M4 3h12v9h2v3H2v-3h2zM8 16.5h4v2H8z", line: "" },
            clear: { fill: "", line: "M4 4l12 12M16 4L4 16" },
            drive: { fill: "M12 11h3v2h-3z", line: "M2 5h16v10H2zM5 8h5" },
            finger: { fill: "", line: "M3 13V3h14v14M6.5 18V6.5h7V18M10 10v9M3 16v3" },
            eye: { fill: "M8 8h4v4H8z", line: "M1 10l4-5h10l4 5-4 5H5z" },
            plus: { fill: "M8.5 3h3v5.5H17v3h-5.5V17h-3v-5.5H3v-3h5.5z", line: "" },
            layers: { fill: "M2 3h16v4H2zM2 8.5h16v4H2zM2 14h16v4H2z", line: "" },
            chip: { fill: "M8 8h4v4H8z", line: "M4.5 4.5h11v11h-11zM8 1v3.500M12 1v3.500M8 15.500V19M12 15.500V19M1 8h3.500M1 12h3.500M15.500 8H19M15.500 12H19" },
            down: { fill: "M8.5 2h3v9H16l-6 7-6-7h4.500z", line: "" },
            up: { fill: "M8.5 18h3V9H16l-6-7-6 7h4.500z", line: "" },
            power: { fill: "", line: "M10 1.5v9M6 5H3v12h14V5h-3" },
            restart: { fill: "M10 0l5 4.5L10 9z", line: "M11 4.5H4v12h12V9" },
            folder: { fill: "M2 3h7v3h9v11H2z", line: "" },
            code: { fill: "", line: "M7 5l-5 5 5 5M13 5l5 5-5 5" },
            text: { fill: "", line: "M4 2h12v16H4zM7 7h6M7 12h4" },
            chat: { fill: "M2 3h16v11h-8l-4 4v-4H2z", line: "" },
            mail: { fill: "", line: "M2 4h16v12H2zM2 5l8 6 8-6" },
            shield: { fill: "M3 2h14v9l-7 7-7-7z", line: "" },
            box: { fill: "M2 3h16v4H2zM8 10h4v2H8z", line: "M4 7v10h12V7" },
            printer: { fill: "M5 2h10v4H5zM2 7h16v7H2z", line: "M6 14v4h8v-4" },
            book: { fill: "M3 2h4v16H3z", line: "M3 3h13v14H3z" },
            done: { fill: "M2 10l2.500-2.500 3.500 3.500 7.500-7.500 2.500 2.500-10 10z", line: "" },
            ticks: { fill: "M2 3h5v5H2zM10 4.500h8v2h-8zM10 13.500h8v2h-8z", line: "M3 13h3v3H3z" },
            pencil: { fill: "M13 2l5 5L7 18H2v-5z", line: "" },
            pulse: { fill: "", line: "M1 10h4l3-7 4 14 3-7h4" },
            columns: { fill: "M3 3h6v14H3z", line: "M3 3h14v14H3z" },
            chart: { fill: "M3 11h3v6H3zM8.5 7h3v10h-3zM14 3h3v14h-3z", line: "" },
            key: { fill: "", line: "M3 3h7v7H3zM10 10l8 8M14 14l3-3" },
            headphones: { fill: "M1 11h5v8H1zM14 11h5v8h-5z", line: "M3 12V3h14v9" }
        })
    // Can be set directly, for a drawing that isn't in the list
    property var glyph: glyphs[name] ?? { fill: "", line: "" }

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 20
        height: 20
        scale: root.size / 20
        transformOrigin: Item.TopLeft
        preferredRendererType: root.steady ? Shape.GeometryRenderer : Shape.CurveRenderer
        // That way has rough edges, so smooth them here
        layer.enabled: root.steady
        layer.samples: 4
        layer.smooth: true
        layer.mipmap: true
        layer.textureSize: Qt.size(160, 160)

        ShapePath {
            fillColor: root.color
            strokeWidth: -1
            PathSvg { path: root.glyph.fill }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: 2
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.glyph.line }
        }
    }
}
