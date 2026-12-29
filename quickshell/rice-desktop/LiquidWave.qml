import QtQuick
import QtQuick.Shapes

// The music as one soft, liquid shape instead of bars (the visualizer's style Liquid; back in V9.8.1, now flat, in Material 3).
// The graphics card draws it (a Shape), so a frame costs a few dozen points, not a canvas full of pixels.
//   mode "bottom": it rises from the bottom edge; "top": it hangs from the top
// take(bands) feeds it one cava frame (CavaFeed.bands: 64 levels 0..100). The low notes are in the middle and the high ones toward
// both ends, so it is even on both sides.
Item {
    id: lw
    property string mode: "bottom"
    property int points: 24
    property real gain: 1
    property real floor: 0.05            // the quiet line (0: nothing shows in silence)
    property bool taper: true            // the ends close softly, like a drop
    property var cs: ["#9ec9bd"]         // the colors from left to right (one, or five)
    property real fillA: 0.6
    property real fall: 0.8              // how softly it falls back (rises at once)
    property var cur: []
    property var pts: []
    readonly property bool quiet: _quiet
    property bool _quiet: true

    function reset() { cur = []; rebuild() }
    // one cava frame -> `points` levels
    function take(b) {
        const n = Math.max(4, points), use = Math.max(8, Math.floor((b ? b.length : 0) * 0.78))
        if (!b || b.length < 8) return
        const half = Math.ceil(n / 2)
        const raw = []
        for (let i = 0; i < half; i++) {
            // more room for the low notes, where the beat is
            const a = Math.floor(use * Math.pow(i / half, 1.5)), e = Math.max(a + 1, Math.floor(use * Math.pow((i + 1) / half, 1.5)))
            let s = 0, m = 0
            for (let j = a; j < e; j++) { s += b[j]; if (b[j] > m) m = b[j] }
            raw.push(Math.min(1, Math.pow(((s / (e - a)) * 0.6 + m * 0.4) / 100 * gain, 0.8)))
        }
        const lv = raw.slice().reverse().concat(raw)
        if (lv.length > n) lv.splice(half - 1, 1)
        const o = cur, q = []
        let loud = 0
        for (let i = 0; i < lv.length; i++) {
            const a = o[i] !== undefined ? o[i] : 0, t = lv[i]
            const v = t >= a ? a + (t - a) * 0.7 : a * fall + t * (1 - fall)
            q.push(v); if (v > loud) loud = v
        }
        if (loud < 0.004 && _quiet) return
        _quiet = loud < 0.004
        cur = q
        rebuild()
    }

    // Catmull-Rom through the levels: a smooth line, a few steps between every two points
    function smooth(p, steps) {
        const o = []
        for (let i = 0; i < p.length - 1; i++) {
            const p0 = p[Math.max(0, i - 1)], p1 = p[i], p2 = p[i + 1], p3 = p[Math.min(p.length - 1, i + 2)]
            for (let s = 0; s < steps; s++) {
                const t = s / steps, t2 = t * t, t3 = t2 * t
                o.push(Qt.point(0.5 * (2 * p1.x + (-p0.x + p2.x) * t + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2 + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3),
                                0.5 * (2 * p1.y + (-p0.y + p2.y) * t + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2 + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3)))
            }
        }
        o.push(p[p.length - 1])
        return o
    }
    function rebuild() {
        const W = width, H = height
        if (W <= 0 || H <= 0) { pts = []; return }
        const c = cur.length >= 2 ? cur : [0, 0, 0, 0]
        const n = c.length, up = [], span = H
        for (let i = 0; i < n; i++) {
            const t = i / (n - 1)
            const k = taper ? Math.pow(Math.sin(Math.PI * (0.04 + 0.92 * t)), 0.6) : 1
            const v = Math.max(floor, c[i]) * k
            const x = W * t
            if (mode === "top") up.push(Qt.point(x, v * span))
            else up.push(Qt.point(x, H - v * span))
        }
        const a = smooth(up, 4)
        const base = mode === "top" ? 0 : H
        pts = [Qt.point(0, base)].concat(a).concat([Qt.point(W, base), Qt.point(0, base)])
    }
    onWidthChanged: rebuild()
    onHeightChanged: rebuild()
    onModeChanged: rebuild()
    Component.onCompleted: rebuild()

    function col(i) { const k = Qt.color(cs[Math.min(i, cs.length - 1)]); return Qt.rgba(k.r, k.g, k.b, fillA) }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: lw.width; y2: 0
                GradientStop { position: 0; color: lw.col(0) }
                GradientStop { position: 0.25; color: lw.col(1) }
                GradientStop { position: 0.5; color: lw.col(2) }
                GradientStop { position: 0.75; color: lw.col(3) }
                GradientStop { position: 1; color: lw.col(4) }
            }
            PathPolyline { path: lw.pts }
        }
    }
}
