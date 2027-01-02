import Quickshell
import Quickshell.Widgets
import QtQuick

// V10: glass where the window manager cannot blur (sway, DriftWM): the piece of the wallpaper that lies behind a surface, small and
// soft (rice-soft), put under that surface. `under`: the surface; it goes below its color by itself.
Item {
    id: fg
    property Item under: null
    property real r: under && under.radius !== undefined ? under.radius : 0
    property bool on: true
    // the sides with square corners (it is one piece with the edge of the screen, or with the bar)
    property bool flatL: false
    property bool flatR: false
    property bool flatT: false
    property bool flatB: false
    readonly property var win: under && Look.fogged ? under.QsWindow.window : null
    readonly property var scr: win && win.screen ? win.screen : null
    readonly property string file: on && scr ? Walls.softOf(scr.name) : ""
    parent: under
    z: -1
    anchors.fill: parent
    clip: flatL || flatR || flatT || flatB
    visible: file !== ""
    Loader {
        readonly property real b: Math.min(fg.r, fg.width / 2, fg.height / 2)
        x: fg.flatL ? -b : 0; y: fg.flatT ? -b : 0
        width: fg.width - x + (fg.flatR ? b : 0); height: fg.height - y + (fg.flatB ? b : 0)
        active: fg.file !== "" && fg.width > 2 && fg.height > 2
        sourceComponent: ClippingRectangle {
            id: pane
            color: "transparent"; radius: Math.min(fg.r, width / 2, height / 2)
            Image {
                // where the surface is: every step up to the window counts, so it stays right while something moves
                readonly property point at: { let x = 0, y = 0; for (let p = fg.under; p; p = p.parent) { x += p.x; y += p.y } const o = Look.spotOf(fg.win); return Qt.point(x + o.x, y + o.y) }
                x: -at.x - pane.parent.x; y: -at.y - pane.parent.y; width: fg.scr ? fg.scr.width : 1; height: fg.scr ? fg.scr.height : 1
                source: "file://" + fg.file; fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: false
            }
        }
    }
}
