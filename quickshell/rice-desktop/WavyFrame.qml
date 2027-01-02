import QtQuick
import QtQuick.Shapes

// V10: the outline of a widget in Edit mode: a wave that runs all the way around it, like the line of a song that plays. z: one
// pixel of the screen in the units of whoever draws it (Edit mode shows the desktop smaller), phase: where the wave is.
Shape {
    id: wf
    property real r: 18
    property real z1: 1
    property real amp: 3
    property real wlen: 26
    property real thick: 2.5
    property color color: "white"
    property real phase: 0
    property bool wavy: Look.wavy
    property real a: wavy ? amp : 0
    Behavior on a { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    preferredRendererType: Shape.CurveRenderer
    // the calm outline: points, and which way is out at each of them
    readonly property var base: {
        const w = width, h = height, st = 3.2 * z1, rr = Math.max(0.01, Math.min(r, w / 2, h / 2)), o = []
        if (w < 2 || h < 2) return o
        const line = (x0, y0, x1, y1, nx, ny) => { const l = Math.hypot(x1 - x0, y1 - y0), n = Math.max(1, Math.round(l / st)); for (let i = 0; i < n; i++) o.push([x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, nx, ny]) }
        const turn = (cx, cy, a0) => { const n = Math.max(2, Math.round(rr * Math.PI / 2 / st)); for (let i = 0; i < n; i++) { const q = a0 + Math.PI / 2 * i / n, c = Math.cos(q), s = Math.sin(q); o.push([cx + rr * c, cy + rr * s, c, s]) } }
        line(rr, 0, w - rr, 0, 0, -1); turn(w - rr, rr, -Math.PI / 2); line(w, rr, w, h - rr, 1, 0); turn(w - rr, h - rr, 0)
        line(w - rr, h, rr, h, 0, 1); turn(rr, h - rr, Math.PI / 2); line(0, h - rr, 0, rr, -1, 0); turn(rr, rr, Math.PI)
        return o
    }
    readonly property int waves: Math.max(4, Math.round(base.length * 3.2 / wlen))
    ShapePath {
        strokeColor: wf.color; strokeWidth: wf.thick * wf.z1; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap
        PathPolyline {
            path: {
                const b = wf.base, n = b.length, m = wf.a * wf.z1, k = Math.PI * 2 * wf.waves / Math.max(1, n), f = wf.phase, o = []
                for (let i = 0; i < n; i++) { const p = b[i], d = m * Math.sin(i * k - f); o.push(Qt.point(p[0] + p[2] * d, p[1] + p[3] * d)) }
                if (n) o.push(o[0])
                return o
            }
        }
    }
}
