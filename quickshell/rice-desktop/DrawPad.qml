import QtQuick

// V10: what you draw on: the sketch in the tools and the board over the whole screen (Board.qml) are both this.
// A drawing is a list of strokes: { k: kind, c: color, w: width, p: [x, y, x, y, ...], t: text }
Item {
    id: dp
    property string tool: "pen"                // pen | marker | line | arrow | rect | circle | erase | text | laser
    property color ink: "#ff5a5a"
    property real size: 4
    property bool fill: false
    property real smooth: 0.5                  // how much a shaky hand is evened out, 0 .. 0.9
    property int step: 0                       // lines and shapes catch on a grid this wide (0: no)
    property var strokes: []
    property var gone: []                      // what undo took away
    property var cur: null
    property string font: "sans"
    readonly property bool canUndo: strokes.length > 0
    readonly property bool canRedo: gone.length > 0
    signal changed()
    signal wantText(real x, real y)
    function undo() { if (!strokes.length) return; const s = strokes[strokes.length - 1]; gone = gone.concat([s]); strokes = s.erased ? strokes.slice(0, -1).concat(s.erased) : strokes.slice(0, -1); done.requestPaint(); changed() }
    function redo() { if (!gone.length) return; const s = gone[gone.length - 1]; gone = gone.slice(0, -1); if (s.erased) strokes = strokes.filter(function(x) { return s.erased.indexOf(x) < 0 }).concat([s]); else strokes = strokes.concat([s]); done.requestPaint(); changed() }
    function clear() { const l = strokes.filter(function(s) { return !s.erased }); if (!l.length) return; push({ erased: l }, []) }
    function push(s, keep) { gone = []; strokes = (keep || strokes).concat([s]); done.requestPaint(); changed() }
    function put(l) { strokes = l; gone = []; done.requestPaint() }
    function text(x, y, t) { if (t.trim() !== "") push({ k: "text", c: String(ink), w: size, p: [x, y], t: t }) }

    function trace(c, s) {
        const p = s.p
        if (!p || p.length < 2) return
        c.save()
        c.strokeStyle = s.c; c.fillStyle = s.c; c.lineWidth = s.w; c.lineCap = "round"; c.lineJoin = "round"
        if (s.k === "marker") { c.globalAlpha = 0.38; c.lineWidth = s.w * 4.5; c.lineCap = "square" }
        const x0 = p[0], y0 = p[1], x1 = p[p.length - 2], y1 = p[p.length - 1]
        c.beginPath()
        switch (s.k) {
        case "text": c.font = Math.round(s.w * 5 + 12) + "px \"" + dp.font + "\""; c.textBaseline = "top"; s.t.split("\n").forEach(function(l, i) { c.fillText(l, x0, y0 + i * (s.w * 5 + 12) * 1.25) }); break
        case "line": c.moveTo(x0, y0); c.lineTo(x1, y1); c.stroke(); break
        case "arrow": {
            const a = Math.atan2(y1 - y0, x1 - x0), L = Math.min(Math.hypot(x1 - x0, y1 - y0) * 0.6, 12 + s.w * 3)
            c.moveTo(x0, y0); c.lineTo(x1 - Math.cos(a) * L * 0.7, y1 - Math.sin(a) * L * 0.7); c.stroke()
            c.beginPath(); c.moveTo(x1, y1); c.lineTo(x1 - Math.cos(a - 0.45) * L, y1 - Math.sin(a - 0.45) * L); c.lineTo(x1 - Math.cos(a + 0.45) * L, y1 - Math.sin(a + 0.45) * L); c.closePath(); c.fill(); break }
        case "rect": { const x = Math.min(x0, x1), y = Math.min(y0, y1), w = Math.abs(x1 - x0), h = Math.abs(y1 - y0); c.roundedRect(x, y, w, h, Math.min(10, w / 4), Math.min(10, h / 4)); if (s.f) c.fill(); else c.stroke(); break }
        case "circle": c.ellipse(Math.min(x0, x1), Math.min(y0, y1), Math.abs(x1 - x0), Math.abs(y1 - y0)); if (s.f) c.fill(); else c.stroke(); break
        default:
            if (p.length < 5) { c.arc(x0, y0, c.lineWidth / 2, 0, 7); c.fill(); break }
            c.moveTo(x0, y0)
            for (let i = 2; i < p.length - 2; i += 2) c.quadraticCurveTo(p[i], p[i + 1], (p[i] + p[i + 2]) / 2, (p[i + 1] + p[i + 3]) / 2)
            c.lineTo(x1, y1); c.stroke()
        }
        c.restore()
    }
    // the finished ones once, and the one you draw on a sheet of its own: a long drawing stays as quick as an empty one
    Canvas { id: done; anchors.fill: parent; renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
        onPaint: { const c = getContext("2d"); c.reset(); for (const s of dp.strokes) if (!s.erased) dp.trace(c, s) } }
    Canvas { id: live; anchors.fill: parent; renderStrategy: Canvas.Cooperative
        onPaint: { const c = getContext("2d"); c.reset(); if (dp.cur) dp.trace(c, dp.cur); for (const l of dp.light) { c.globalAlpha = l.a; dp.trace(c, l) } } }
    // the laser: a line that goes away by itself
    property var light: []
    Timer { interval: 40; repeat: true; running: dp.light.length > 0; onTriggered: { dp.light = dp.light.map(function(l) { return Object.assign({}, l, { a: l.a - 0.05 }) }).filter(function(l) { return l.a > 0 }); live.requestPaint() } }

    function near(s, x, y) {
        const r = Math.max(10, size * 2) + (s.w || 0) / 2, p = s.p
        if (s.k === "text") return x > p[0] - 8 && y > p[1] - 8 && x < p[0] + s.t.length * s.w * 3.4 + 20 && y < p[1] + s.w * 7 + 20
        if (s.k === "rect" || s.k === "circle") { const a = Math.min(p[0], p[2]), b = Math.min(p[1], p[3]), c = Math.max(p[0], p[2]), d = Math.max(p[1], p[3]); return x > a - r && x < c + r && y > b - r && y < d + r && (s.f || x < a + r || x > c - r || y < b + r || y > d - r) }
        for (let i = 0; i < p.length - 2 || i === 0; i += 2) {
            const x0 = p[i], y0 = p[i + 1], x1 = p[i + 2] === undefined ? x0 : p[i + 2], y1 = p[i + 3] === undefined ? y0 : p[i + 3], q = (x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)
            const t = q ? Math.max(0, Math.min(1, ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / q)) : 0
            if (Math.hypot(x - x0 - t * (x1 - x0), y - y0 - t * (y1 - y0)) < r) return true
        }
        return false
    }
    function rub(x, y) { const hit = strokes.filter(function(s) { return !s.erased && near(s, x, y) }); if (hit.length) push({ erased: hit }, strokes.filter(function(s) { return hit.indexOf(s) < 0 })) }
    MouseArea {
        anchors.fill: parent; preventStealing: true; hoverEnabled: false
        cursorShape: dp.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
        property real lx: 0
        property real ly: 0
        readonly property bool free: dp.tool === "pen" || dp.tool === "marker" || dp.tool === "laser"
        function grid(v) { return dp.step > 0 ? Math.round(v / dp.step) * dp.step : v }
        onPressed: function(m) {
            if (dp.tool === "text") { dp.wantText(m.x, m.y); return }
            if (dp.tool === "erase") { dp.rub(m.x, m.y); return }
            lx = m.x; ly = m.y
            const x = free ? m.x : grid(m.x), y = free ? m.y : grid(m.y)
            dp.cur = { k: dp.tool === "laser" ? "pen" : dp.tool, c: dp.tool === "laser" ? "#ff3b3b" : String(dp.ink), w: dp.size, f: dp.fill, p: free ? [x, y] : [x, y, x, y] }
            live.requestPaint()
        }
        onPositionChanged: function(m) {
            if (!pressed) return
            if (dp.tool === "erase") { dp.rub(m.x, m.y); return }
            if (!dp.cur) return
            const p = dp.cur.p
            if (free && !(m.modifiers & Qt.ShiftModifier)) {
                lx += (m.x - lx) * (1 - dp.smooth); ly += (m.y - ly) * (1 - dp.smooth)
                if (Math.hypot(lx - p[p.length - 2], ly - p[p.length - 1]) > 1.5) p.push(lx, ly)
            } else {
                let x = grid(m.x), y = grid(m.y)
                // Shift: straight lines, even shapes
                if (m.modifiers & Qt.ShiftModifier) { const dx = x - p[0], dy = y - p[1]
                    if (dp.tool === "rect" || dp.tool === "circle") { const s = Math.max(Math.abs(dx), Math.abs(dy)); x = p[0] + (dx < 0 ? -s : s); y = p[1] + (dy < 0 ? -s : s) }
                    else { const a = Math.round(Math.atan2(dy, dx) / (Math.PI / 12)) * Math.PI / 12, L = Math.hypot(dx, dy); x = p[0] + Math.cos(a) * L; y = p[1] + Math.sin(a) * L } }
                dp.cur.p = [p[0], p[1], x, y]
            }
            live.requestPaint()
        }
        onReleased: {
            if (!dp.cur) return
            const s = dp.cur; dp.cur = null
            if (dp.tool === "laser") dp.light = dp.light.concat([Object.assign(s, { a: 1 })]); else if (s.p.length > 4 || free || Math.hypot(s.p[2] - s.p[0], s.p[3] - s.p[1]) > 3) dp.push(s)
            live.requestPaint()
        }
        onCanceled: { dp.cur = null; live.requestPaint() }
    }
}
