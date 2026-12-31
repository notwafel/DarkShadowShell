import QtQuick
import QtQuick.Shapes

// V8.10: a soft inward corner: where a card meets the bar it grows out of, and under the ends of the Flow bar. It is the
// corner between two edges that meet at (0, 0); turn: 0 top left, 1 top right, 2 bottom right, 3 bottom left.
Item {
    id: e
    property color fill: "#141414"
    property real r: 20
    property real rx: r                        // V10: wider than tall: the long slope of a bar that hangs from the edge
    property int turn: 0
    width: rx; height: r
    visible: r > 0.5 && !Look.sq
    // the circle that is cut out of it (NiriBlur.qml: the blur has the same shape)
    readonly property Item ball: Item { parent: e; width: 2 * e.rx; height: 2 * e.r; x: e.turn === 0 || e.turn === 3 ? 0 : -e.rx; y: e.turn < 2 ? 0 : -e.r }
    // Scale a fixed contour so a changing radius does not rebuild the path.
    Item {
        width: 20; height: 20
        transform: Scale { xScale: e.rx / 20; yScale: e.r / 20 }
        Shape {
            width: parent.width; height: parent.height
            rotation: e.turn * 90
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1; strokeColor: "transparent"; fillColor: e.fill
                startX: 0; startY: 0
                PathLine { x: 20; y: 0 }
                PathArc { x: 0; y: 20; radiusX: 20; radiusY: 20; direction: PathArc.Counterclockwise }
                PathLine { x: 0; y: 0 }
            }
        }
    }
}
