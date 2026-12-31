import QtQuick

// V10: what you draw on: the sketch in the tools (SketchTool.qml) and the board over the whole screen (Board.qml) are both this.
// A drawing is a list of things, the last one on top:
//   { k: kind, c: color, w: width, f: filled, p: [x, y, x, y, ...], t: text, src: file }      kinds: pen marker line arrow rect circle text img
// Their places are on an endless sheet. vx, vy: what of it stands in the upper left corner; zoom: how big it is drawn.
Item {
    id: dp
    property string tool: "pen"                // pen | marker | line | arrow | rect | circle | erase | text | laser | pick | hand
    property color ink: "#ff5a5a"
    property real size: 4
    property bool fill: false
    property real smooth: 0.5                  // how much a shaky hand is evened out, 0 .. 0.9
    property int step: 0                       // lines and shapes catch on a grid this wide (0: no)
    property var strokes: []
    property var past: []                      // undo: the lists as they were (they share their things, so this costs next to nothing)
    property var gone: []                      // what undo took away
    property var cur: null
    property string font: "sans"
    property bool roam: false                  // it can be zoomed and moved
    property bool dots: false
    property color dotInk: "#33ffffff"
    property real zoom: 1
    property real vx: 0
    property real vy: 0
    property bool grab: false                  // Space is held: the hand
    property int picked: -1
    readonly property var held: picked >= 0 && picked < strokes.length ? strokes[picked] : null
    readonly property bool canUndo: past.length > 0
    readonly property bool canRedo: gone.length > 0
    readonly property bool empty: strokes.length === 0
    signal changed()
    signal wantText(real x, real y)
    onToolChanged: if (tool !== "pick") picked = -1
    onRoamChanged: if (!roam) { zoom = 1; vx = 0; vy = 0 }

    function set(l) { past = past.concat([strokes]).slice(-120); gone = []; strokes = l; done.requestPaint(); changed() }
    function undo() { if (!past.length) return; gone = gone.concat([strokes]); strokes = past[past.length - 1]; past = past.slice(0, -1); picked = -1; done.requestPaint(); changed() }
    function redo() { if (!gone.length) return; past = past.concat([strokes]); strokes = gone[gone.length - 1]; gone = gone.slice(0, -1); picked = -1; done.requestPaint(); changed() }
    function clear() { if (strokes.length) { picked = -1; set([]) } }
    function push(s) { set(strokes.concat([s])) }
    function put(l) { strokes = (l || []).filter(function(s) { return s && s.k && s.p }); past = []; gone = []; picked = -1; done.requestPaint() }
    function text(x, y, t) { if (t.trim() !== "") push({ k: "text", c: String(ink), w: size, p: [wx(x), wy(y)], t: t }) }
    function drop() { if (held) { const i = picked; picked = -1; set(strokes.filter(function(s, j) { return j !== i })) } }
    function twice() { if (held) { const s = Object.assign({}, held, { p: held.p.map(function(v) { return v + 24 / zoom }) }); push(s); picked = strokes.length - 1 } }

    // ---------- the view ----------
    function wx(x) { return x / zoom + vx }
    function wy(y) { return y / zoom + vy }
    function zoomAt(f, x, y) {
        const z = Math.max(0.08, Math.min(16, zoom * f)), a = wx(x), b = wy(y)
        glide.stop(); zoom = z; vx = a - x / z; vy = b - y / z
    }
    // softly: to a zoom around the middle, or to a place
    function to(z, x, y) { glide.stop(); const g = glide; g.z0 = zoom; g.x0 = vx; g.y0 = vy; g.z1 = z; g.x1 = x; g.y1 = y; g.k = 0; g.restart() }
    function zoomTo(z) { z = Math.max(0.08, Math.min(16, z)); to(z, wx(width / 2) - width / 2 / z, wy(height / 2) - height / 2 / z) }
    function fit() {
        const b = bounds(strokes)
        if (!b) { to(1, 0, 0); return }
        const z = Math.max(0.08, Math.min(2, (width - 48) / Math.max(1, b.w), (height - 48) / Math.max(1, b.h)))
        to(z, b.x + b.w / 2 - width / 2 / z, b.y + b.h / 2 - height / 2 / z)
    }
    NumberAnimation { id: glide; target: glide; property: "k"; to: 1; duration: Look.ms(380); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph
        property real k: 0; property real z0: 1; property real x0: 0; property real y0: 0; property real z1: 1; property real x1: 0; property real y1: 0
        onKChanged: { if (!running) return; dp.zoom = z0 * Math.pow(z1 / z0, k); const m = Math.abs(z1 - z0) < 1e-6 ? k : (1 / z0 - 1 / dp.zoom) / (1 / z0 - 1 / z1); dp.vx = x0 + (x1 - x0) * m; dp.vy = y0 + (y1 - y0) * m }
        onFinished: { dp.zoom = z1; dp.vx = x1; dp.vy = y1 } }
    // While it moves the picture that is there is moved along, and it is drawn anew a few times a second: a long drawing stays smooth
    onZoomChanged: look()
    onVxChanged: look()
    onVyChanged: look()
    function look() { if (!lookT.running) lookT.start(); live.requestPaint() }
    Timer { id: lookT; interval: 70; onTriggered: { done.requestPaint(); if (dp.dots) grd.requestPaint() } }

    // ---------- how big things are ----------
    function box(s) {
        const p = s.p
        if (s.k === "text") { const l = s.t.split("\n"), h = s.w * 5 + 12; let n = 1; for (const x of l) n = Math.max(n, x.length); return { x: p[0], y: p[1], w: n * h * 0.56, h: l.length * h * 1.25 } }
        let a = 1e9, b = 1e9, c = -1e9, d = -1e9
        for (let i = 0; i + 1 < p.length; i += 2) { a = Math.min(a, p[i]); c = Math.max(c, p[i]); b = Math.min(b, p[i + 1]); d = Math.max(d, p[i + 1]) }
        const m = s.k === "img" ? 0 : s.w * (s.k === "marker" ? 2.3 : s.k === "arrow" ? 2 : 0.5)
        return { x: a - m, y: b - m, w: c - a + 2 * m, h: d - b + 2 * m }
    }
    function bounds(l) {
        let a = 1e9, b = 1e9, c = -1e9, d = -1e9
        for (const s of l) { const q = box(s); a = Math.min(a, q.x); b = Math.min(b, q.y); c = Math.max(c, q.x + q.w); d = Math.max(d, q.y + q.h) }
        return l.length ? { x: a, y: b, w: c - a, h: d - b } : null
    }
    // the same thing in another box
    function fitted(s, q, n) {
        const fx = n.w / Math.max(0.01, q.w), fy = n.h / Math.max(0.01, q.h)
        const o = Object.assign({}, s, { p: s.p.map(function(v, i) { return i % 2 ? n.y + (v - q.y) * fy : n.x + (v - q.x) * fx }) })
        if (s.k === "text") o.w = Math.max(0.2, ((s.w * 5 + 12) * fy - 12) / 5)
        else if (s.k !== "img") o.w = Math.max(0.4, s.w * Math.sqrt(Math.abs(fx * fy)))
        return o
    }

    // ---------- pictures ----------
    // It comes in the middle of what you see, as big as it is, smaller when it would not fit
    function addImage(file) { const u = String(file).indexOf("file:") === 0 ? String(file) : "file://" + String(file).split("/").map(encodeURIComponent).join("/"); probe.source = ""; probe.source = u }
    Image { id: probe; visible: false; asynchronous: true
        onStatusChanged: {
            if (status !== Image.Ready || source == "") return
            const dpr = Math.max(1, Screen.devicePixelRatio), f = Math.min(1 / dpr, dp.width * 0.86 / dp.zoom / implicitWidth, dp.height * 0.86 / dp.zoom / implicitHeight), w = implicitWidth * f, h = implicitHeight * f
            const x = dp.wx(dp.width / 2) - w / 2, y = dp.wy(dp.height / 2) - h / 2
            dp.push({ k: "img", c: "", w: 0, p: [x, y, x + w, y + h], src: String(source), n: implicitWidth }); dp.tool = "pick"; dp.picked = dp.strokes.length - 1; source = ""
        } }

    function trace(c, s, cv) {
        const p = s.p
        if (!p || p.length < 2) return
        if (s.k === "img") { if (cv.isImageLoaded(s.src)) c.drawImage(s.src, p[0], p[1], p[2] - p[0], p[3] - p[1]); else if (!cv.isImageError(s.src)) cv.loadImage(s.src); return }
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
    // The pictures lie under what is drawn, each an item of its own: sharp at every size, and moving them costs nothing
    readonly property var pics: { const l = []; for (let i = 0; i < strokes.length; i++) if (strokes[i].k === "img") l.push(i); return l }
    Item { anchors.fill: parent; clip: dp.roam
    Canvas { id: grd; width: parent.width; height: parent.height; visible: dp.dots; renderStrategy: Canvas.Cooperative
        property real pz: 1; property real px: 0; property real py: 0
        transform: [Scale { xScale: dp.zoom / grd.pz; yScale: dp.zoom / grd.pz }, Translate { x: (grd.px - dp.vx) * dp.zoom; y: (grd.py - dp.vy) * dp.zoom }]
        onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), z = dp.zoom, X = dp.vx, Y = dp.vy, r = 1.1
            c.reset(); pz = z; px = X; py = Y; if (!dp.dots) return
            let s = 32; while (s * z < 20) s *= 2; while (s * z > 64) s /= 2
            c.fillStyle = dp.dotInk
            for (let x = Math.ceil(X / s) * s; x < X + width / z; x += s) for (let y = Math.ceil(Y / s) * s; y < Y + height / z; y += s) c.fillRect((x - X) * z - r, (y - Y) * z - r, 2 * r, 2 * r)
        } }
    Repeater { model: dp.pics.length
        Image { required property int index; readonly property int at: dp.pics[index] === undefined ? -1 : dp.pics[index]; readonly property var s: at < 0 ? null : at === dp.picked && dp.drag ? dp.drag : dp.strokes[at]
            source: s ? s.src : ""; asynchronous: true; mipmap: true; smooth: true; x: s ? (s.p[0] - dp.vx) * dp.zoom : 0; y: s ? (s.p[1] - dp.vy) * dp.zoom : 0; width: s ? (s.p[2] - s.p[0]) * dp.zoom : 0; height: s ? (s.p[3] - s.p[1]) * dp.zoom : 0
            opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Look.ms(200) } } } }
    Canvas { id: done; width: parent.width; height: parent.height; renderStrategy: Canvas.Cooperative
        property real pz: 1; property real px: 0; property real py: 0
        transform: [Scale { xScale: dp.zoom / done.pz; yScale: dp.zoom / done.pz }, Translate { x: (done.px - dp.vx) * dp.zoom; y: (done.py - dp.vy) * dp.zoom }]
        onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), z = dp.zoom, X = dp.vx, Y = dp.vy
            c.reset(); pz = z; px = X; py = Y
            c.scale(z, z); c.translate(-X, -Y)
            // (only what can be seen)
            for (let i = 0; i < dp.strokes.length; i++) { const s = dp.strokes[i]; if (s.k === "img" || (i === dp.picked && dp.drag)) continue; const b = dp.box(s); if (b.x < X + width / z && b.y < Y + height / z && b.x + b.w > X && b.y + b.h > Y) dp.trace(c, s, done) }
        } }
    Canvas { id: live; anchors.fill: parent; renderStrategy: Canvas.Cooperative
        onPaint: { const c = getContext("2d"); c.reset(); if (!dp.cur && !dp.light.length && !dp.drag) return; c.scale(dp.zoom, dp.zoom); c.translate(-dp.vx, -dp.vy); if (dp.drag && dp.drag.k !== "img") dp.trace(c, dp.drag, live); if (dp.cur) dp.trace(c, dp.cur, live); for (const l of dp.light) { c.globalAlpha = l.a; dp.trace(c, l, live) } } }
    }
    // the laser: a line that goes away by itself
    property var light: []
    Timer { interval: 40; repeat: true; running: dp.light.length > 0; onTriggered: { dp.light = dp.light.map(function(l) { return Object.assign({}, l, { a: l.a - 0.05 }) }).filter(function(l) { return l.a > 0 }); live.requestPaint() } }

    function near(s, x, y) {
        const r = Math.max(10, size * 2) / zoom + (s.w || 0) / 2, p = s.p
        if (s.k === "text" || s.k === "img") { const b = box(s), m = s.k === "img" ? 0 : 8; return x > b.x - m && y > b.y - m && x < b.x + b.w + m && y < b.y + b.h + m }
        if (s.k === "rect" || s.k === "circle") { const a = Math.min(p[0], p[2]), b = Math.min(p[1], p[3]), c = Math.max(p[0], p[2]), d = Math.max(p[1], p[3]); return x > a - r && x < c + r && y > b - r && y < d + r && (s.f || x < a + r || x > c - r || y < b + r || y > d - r) }
        for (let i = 0; i < p.length - 2 || i === 0; i += 2) {
            const x0 = p[i], y0 = p[i + 1], x1 = p[i + 2] === undefined ? x0 : p[i + 2], y1 = p[i + 3] === undefined ? y0 : p[i + 3], q = (x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)
            const t = q ? Math.max(0, Math.min(1, ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / q)) : 0
            if (Math.hypot(x - x0 - t * (x1 - x0), y - y0 - t * (y1 - y0)) < r) return true
        }
        return false
    }
    // the eraser takes what is drawn, never a picture under it (pick that and delete it)
    property bool rubbing: false
    function rub(x, y) {
        const l = strokes.filter(function(s) { return s.k === "img" || !near(s, x, y) })
        if (l.length === strokes.length) return
        if (rubbing) { strokes = l; done.requestPaint(); changed() } else { rubbing = true; set(l) }       // (one stroke of the eraser: one undo)
    }

    // ---------- one that is picked: it moves and changes its size ----------
    property var drag: null                    // how it looks while you hold it
    function dropDrag() { if (!drag) return; const i = picked, s = drag; drag = null; set(strokes.map(function(x, j) { return j === i ? s : x })); picked = i; live.requestPaint() }
    onDragChanged: if (drag === null || !wasDrag) { done.requestPaint(); wasDrag = drag !== null }
    property bool wasDrag: false

    MouseArea {
        id: ma
        anchors.fill: parent; preventStealing: true; hoverEnabled: false; acceptedButtons: dp.roam ? Qt.LeftButton | Qt.MiddleButton : Qt.LeftButton
        readonly property bool handy: dp.roam && (dp.tool === "hand" || dp.grab)
        cursorShape: panning ? Qt.ClosedHandCursor : handy ? Qt.OpenHandCursor : dp.tool === "text" ? Qt.IBeamCursor : dp.tool === "pick" ? Qt.ArrowCursor : Qt.CrossCursor
        property bool panning: false
        property real lx: 0
        property real ly: 0
        property real mx: 0
        property real my: 0
        readonly property bool free: dp.tool === "pen" || dp.tool === "marker" || dp.tool === "laser"
        function grid(v) { return dp.step > 0 ? Math.round(v / dp.step) * dp.step : v }
        onPressed: function(m) {
            mx = m.x; my = m.y; glide.stop()
            if (m.button === Qt.MiddleButton || handy) { panning = true; return }
            const X = dp.wx(m.x), Y = dp.wy(m.y)
            if (dp.tool === "text") { dp.wantText(m.x, m.y); return }
            if (dp.tool === "erase") { dp.rubbing = false; dp.rub(X, Y); return }
            if (dp.tool === "pick") { let i = dp.strokes.length - 1; while (i >= 0 && (dp.strokes[i].k === "img" || !dp.near(dp.strokes[i], X, Y))) i--; if (i < 0) { i = dp.strokes.length - 1; while (i >= 0 && (dp.strokes[i].k !== "img" || !dp.near(dp.strokes[i], X, Y))) i-- } dp.picked = i; lx = X; ly = Y; return }
            lx = X; ly = Y
            const x = free ? X : grid(X), y = free ? Y : grid(Y)
            dp.cur = { k: dp.tool === "laser" ? "pen" : dp.tool, c: dp.tool === "laser" ? "#ff3b3b" : String(dp.ink), w: dp.size / dp.zoom, f: dp.fill, p: free ? [x, y] : [x, y, x, y] }
            live.requestPaint()
        }
        onPositionChanged: function(m) {
            if (!pressed) return
            if (panning) { dp.vx -= (m.x - mx) / dp.zoom; dp.vy -= (m.y - my) / dp.zoom; mx = m.x; my = m.y; return }
            const X = dp.wx(m.x), Y = dp.wy(m.y)
            if (dp.tool === "erase") { dp.rub(X, Y); return }
            if (dp.tool === "pick") {
                if (!dp.held || (!dp.drag && Math.hypot(m.x - mx, m.y - my) < 4)) return
                dp.drag = Object.assign({}, dp.held, { p: dp.held.p.map(function(v, i) { return v + (i % 2 ? Y - ma.ly : X - ma.lx) }) }); live.requestPaint(); return
            }
            if (!dp.cur) return
            const p = dp.cur.p
            if (free && !(m.modifiers & Qt.ShiftModifier)) {
                lx += (X - lx) * (1 - dp.smooth); ly += (Y - ly) * (1 - dp.smooth)
                if (Math.hypot(lx - p[p.length - 2], ly - p[p.length - 1]) > 1.5 / dp.zoom) p.push(lx, ly)
            } else {
                let x = grid(X), y = grid(Y)
                // Shift: straight lines, even shapes
                if (m.modifiers & Qt.ShiftModifier) { const dx = x - p[0], dy = y - p[1]
                    if (dp.tool === "rect" || dp.tool === "circle") { const s = Math.max(Math.abs(dx), Math.abs(dy)); x = p[0] + (dx < 0 ? -s : s); y = p[1] + (dy < 0 ? -s : s) }
                    else { const a = Math.round(Math.atan2(dy, dx) / (Math.PI / 12)) * Math.PI / 12, L = Math.hypot(dx, dy); x = p[0] + Math.cos(a) * L; y = p[1] + Math.sin(a) * L } }
                dp.cur.p = [p[0], p[1], x, y]
            }
            live.requestPaint()
        }
        onReleased: {
            if (panning) { panning = false; return }
            dp.rubbing = false
            if (dp.tool === "pick") { dp.dropDrag(); return }
            if (!dp.cur) return
            const s = dp.cur; dp.cur = null
            if (dp.tool === "laser") dp.light = dp.light.concat([Object.assign(s, { a: 1 })]); else if (s.p.length > 4 || free || Math.hypot(s.p[2] - s.p[0], s.p[3] - s.p[1]) > 3 / dp.zoom) dp.push(s)
            live.requestPaint()
        }
        onCanceled: { panning = false; dp.cur = null; dp.drag = null; live.requestPaint() }
    }
    // the wheel zooms where the pointer is; two fingers move the sheet, with Ctrl (or apart) they zoom
    WheelHandler { enabled: dp.roam; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; target: null
        onWheel: function(e) {
            const pad = e.pixelDelta.x !== 0 || e.pixelDelta.y !== 0, dx = pad ? e.pixelDelta.x : e.angleDelta.x / 2, dy = pad ? e.pixelDelta.y : e.angleDelta.y / 2
            if ((e.modifiers & Qt.ControlModifier) || (!pad && !(e.modifiers & Qt.ShiftModifier))) dp.zoomAt(Math.pow(1.0022, pad ? dy * 2 : e.angleDelta.y), point.position.x, point.position.y)
            else if (e.modifiers & Qt.ShiftModifier && !pad) dp.vx -= dy / dp.zoom
            else { dp.vx -= dx / dp.zoom; dp.vy -= dy / dp.zoom }
        } }
    PinchHandler { enabled: dp.roam; target: null; property real was: 1
        onActiveChanged: was = 1
        onActiveScaleChanged: if (active) { dp.zoomAt(activeScale / was, centroid.position.x, centroid.position.y); was = activeScale } }
    DropArea { anchors.fill: parent; enabled: dp.roam; onDropped: function(d) { for (const u of d.urls) if (/\.(png|jpe?g|webp|bmp|gif|svg)$/i.test(String(u))) { dp.addImage(u); d.accept(); break } } }

    // the frame round the picked one
    Item {
        id: fr
        readonly property var s: dp.drag || dp.held
        readonly property var b: s ? dp.box(s) : ({ x: 0, y: 0, w: 0, h: 0 })
        visible: s !== null && dp.tool === "pick"
        x: (b.x - dp.vx) * dp.zoom - 4; y: (b.y - dp.vy) * dp.zoom - 4; width: b.w * dp.zoom + 8; height: b.h * dp.zoom + 8
        Rectangle { anchors.fill: parent; color: "transparent"; border.width: 2; border.color: Look.accentHi; radius: 6 }
        Repeater { model: fr.visible ? ["tl", "tr", "bl", "br"] : []
            Rectangle { id: hd; required property string modelData; readonly property bool r: modelData[1] === "r"; readonly property bool d: modelData[0] === "b"
                width: 14; height: 14; radius: 7; color: "#F6F5F4"; border.width: 2; border.color: "#101012"; x: (r ? parent.width : 0) - 7; y: (d ? parent.height : 0) - 7
                MouseArea { anchors.fill: parent; anchors.margins: -8; preventStealing: true; cursorShape: hd.r === hd.d ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                    property var b0: null; property var s0: null
                    onPressed: { s0 = dp.held; b0 = dp.box(s0) }
                    onPositionChanged: function(m) {
                        if (!pressed || !s0) return
                        const q = mapToItem(dp, m.x, m.y), X = dp.wx(q.x), Y = dp.wy(q.y), ax = hd.r ? b0.x : b0.x + b0.w, ay = hd.d ? b0.y : b0.y + b0.h
                        let w = Math.max(12 / dp.zoom, hd.r ? X - ax : ax - X), h = Math.max(12 / dp.zoom, hd.d ? Y - ay : ay - Y)
                        // pictures, letters and what is drawn by hand keep their shape; boxes and lines only with Shift
                        const keep = ["img", "text", "pen", "marker"].indexOf(s0.k) >= 0 ? !(m.modifiers & Qt.ShiftModifier) || s0.k === "text" : m.modifiers & Qt.ShiftModifier
                        if (keep) { const f = Math.max(w / Math.max(0.01, b0.w), h / Math.max(0.01, b0.h)); w = b0.w * f; h = b0.h * f }
                        dp.drag = dp.fitted(s0, b0, { x: hd.r ? ax : ax - w, y: hd.d ? ay : ay - h, w: w, h: h }); live.requestPaint()
                    }
                    onReleased: { dp.dropDrag(); s0 = null } } } }
    }

    // ---------- the whole drawing as a picture, not only what you see. then(ok) ----------
    function snap(file, paper, then) {
        const b = bounds(strokes)
        if (!b || out.busy) { then(false); return }
        // twice as big as drawn, or as big as the pictures on it really are
        const m = 24, f = Math.min(strokes.reduce(function(a, s) { return s.k === "img" && s.n ? Math.max(a, Math.min(8, s.n / Math.max(1, s.p[2] - s.p[0]))) : a }, 2), 7000 / Math.max(b.w + 2 * m, b.h + 2 * m))
        out.job = { x: b.x - m, y: b.y - m, f: f, paper: paper, file: file, then: then }; out.busy = true
        out.width = Math.ceil((b.w + 2 * m) * f); out.height = Math.ceil((b.h + 2 * m) * f)
        for (const s of strokes) if (s.k === "img") out.loadImage(s.src)
        out.requestPaint(); outT.restart()
    }
    Item { width: 1; height: 1; clip: true; visible: out.busy
        Canvas { id: out; property bool busy: false; property var job: null; renderStrategy: Canvas.Immediate; onImageLoaded: requestPaint()
            onPaint: { const j = job, c = getContext("2d"); c.reset(); if (!j) return; if (j.paper !== "") { c.fillStyle = j.paper; c.fillRect(0, 0, width, height) } c.scale(j.f, j.f); c.translate(-j.x, -j.y); for (const s of dp.strokes) if (s.k === "img") dp.trace(c, s, out); for (const s of dp.strokes) if (s.k !== "img") dp.trace(c, s, out) } } }
    Timer { id: outT; interval: 320; onTriggered: {
        if (dp.strokes.some(function(s) { return s.k === "img" && !out.isImageLoaded(s.src) && !out.isImageError(s.src) })) { restart(); return }
        const j = out.job
        out.grabToImage(function(r) { const ok = r.saveToFile(j.file); out.busy = false; out.job = null; out.width = 1; out.height = 1; j.then(ok) }) } }
}
