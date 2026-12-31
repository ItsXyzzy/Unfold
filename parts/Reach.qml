import Quickshell
import qs.core

// Where a section can be clicked: its tile, plus any blocks that are out.
// Everywhere else, clicks go through to the windows below.
Region {
    id: root

    required property Section section
    readonly property bool up: section.visible && !section.away

    x: section.x
    y: section.y
    width: up ? section.width : 0
    height: up ? section.height : 0

    Region {
        x: root.section.x + root.section.reachLeft
        y: root.section.y + (Prefs.low ? -height : root.section.height)
        width: !root.up ? 0 : root.section.open ? root.section.spanWidth : root.section.popWidth
        height: Math.max(0, (root.section.open ? root.section.spanHeight + root.section.extra : root.section.popHeight) - root.section.height)
    }
}
