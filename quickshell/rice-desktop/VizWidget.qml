import Quickshell
import QtQuick

// Audio visualizer (cava), flat and without a glow. Styles (V9.4.0):
//   bars     straight bars like cava in a terminal, with a soft fade (their ends: Bar ends)
//   rounded  round at the top, straight at the edge of the screen
//   pills    pills around the middle that grow both ways
//   blocks   small round blocks on top of each other
//   peaks    rounded bars, and a cap that stays up for a moment and then falls
//   echo     rounded bars with their slower shadow behind them
//   hills    wide soft hills that overlap (V10)
//   stems    a thin stem with a round head (V10)
//   steps    one skyline without gaps, its corners round (V10)
//   liquid   one soft shape without bars, and its slower shadow behind it (LiquidWave.qml; V9.8.1)
// colors: accent (your theme color), gradient (it shifts along the bars), rainbow, mono (white, or black on a light wallpaper).
// flip: grow downwards instead of upwards.
Item {
    id: vz
    property bool running: true
    property string style: "rounded"
    property string colorMode: "accent"
    property bool flip: false
    property var pal: null            // the widget's palette: tells if the wallpaper behind is light
    property var bars: []
    // Edit mode > Visualizer: how many bars, their ends (square, rounded, pill) and the space between them
    property int nBars: 64
    property string shape: "square"
    property string spacing: "normal"
    property real gain: 1              // how tall the bars go (Edit mode > Visualizer > Height of the bars)
    onGainChanged: cv.requestPaint()
    readonly property int count: [16, 32, 48, 96, 128].indexOf(nBars) >= 0 ? nBars : 64
    readonly property real pitch: width / count
    readonly property real gapK: spacing === "thin" ? 0.16 : (spacing === "wide" ? 0.5 : 0.32)
    readonly property real gap: Math.max(count > 64 ? 1 : 2, Math.min(28, pitch * gapK))
    // the level of bar i: the loudest of the cava bars it covers
    function level(b, i) {
        // (more bars than cava has: the ones between two of them lie between, a little uneven, so it does not look like a ramp)
        if (count > 64) {
            const x = (i + 0.5) * 64 / count - 0.5, a = Math.max(0, Math.floor(x)), t = Math.max(0, x - a), v = (b[a] || 0) * (1 - t) + (b[Math.min(63, a + 1)] || 0) * t
            return Math.min(100, v * gain * (0.8 + 0.2 * Math.abs(Math.sin(i * 2.399))))
        }
        const k = 64 / count
        let m = 0
        for (let j = Math.floor(i * k); j < Math.floor((i + 1) * k); j++) if ((b[j] || 0) > m) m = b[j]
        return Math.min(100, m * gain)
    }
    onNBarsChanged: vz.refreshLater()
    onShapeChanged: cv.requestPaint()
    onSpacingChanged: cv.requestPaint()
    readonly property real bw: Math.max(1, (width - gap * (count - 1)) / count)

    readonly property bool lightBg: pal ? pal.light : false
    readonly property color acc: Look.accent
    readonly property real hue: acc.hslHue < 0 ? 0 : acc.hslHue
    readonly property real sat: acc.hslSaturation < 0.08 ? acc.hslSaturation : Math.max(0.5, Math.min(0.95, acc.hslSaturation))
    readonly property real tone: lightBg ? 0.38 : 0.72
    // the color of bar i (0..count-1)
    function colorAt(i) {
        const t = count > 1 ? i / (count - 1) : 0
        switch (colorMode) {
        case "gradient": return Qt.hsla((hue + 0.22 * t) % 1, Math.max(sat, 0.55), tone, 1)
        case "rainbow": return Qt.hsla(t * 0.85, 0.75, lightBg ? 0.42 : 0.68, 1)
        case "mono": return lightBg ? Qt.rgba(0.08, 0.08, 0.1, 1) : Qt.rgba(1, 1, 1, 1)
        default: return Qt.hsla(hue, sat, tone, 1)
        }
    }
    // the colour of every bar, worked out once (when the theme, the colours or the number of bars change), not
    // 30 times a second for every bar
    property var cols: []
    function refresh() {
        const o = []
        for (let i = 0; i < count; i++) { const k = colorAt(i); o.push("rgb(" + Math.round(k.r * 255) + "," + Math.round(k.g * 255) + "," + Math.round(k.b * 255) + ")") }
        cols = o
        cv.requestPaint()
    }
    Component.onCompleted: refresh()
    // the colours are worked out after the change has gone through everything (Qt.callLater): read straight from
    // the accent's change signal, hue and sat were still the old ones, so the bars kept the previous wallpaper's
    // colour until the next change
    function refreshLater() { Qt.callLater(vz.refresh) }
    onColorModeChanged: vz.refreshLater()
    onStyleChanged: cv.requestPaint()
    onFlipChanged: cv.requestPaint()
    onWidthChanged: cv.requestPaint()
    onHeightChanged: cv.requestPaint()
    onLightBgChanged: vz.refreshLater()
    onAccChanged: vz.refreshLater()
    onHueChanged: vz.refreshLater()
    onSatChanged: vz.refreshLater()
    onToneChanged: vz.refreshLater()

    readonly property bool listening: running && visible
    CavaUser { active: vz.listening }
    Connections {
        target: CavaFeed
        enabled: vz.listening
        function onFrame() {
            const p = CavaFeed.bands
            if (p.length === 0) return
            if (vz.style === "liquid") { const g = p.map(function(v) { return Math.min(100, v * vz.gain) }); liq.take(g); liqB.take(g); return }
            // rises at once, falls softly
            const o = vz.bars, q = []
            let loud = 0
            for (let i = 0; i < p.length; i++) { const a = o[i] !== undefined ? o[i] : 0; const v = p[i] >= a ? p[i] : a * 0.8 + p[i] * 0.2; q.push(v); if (v > loud) loud = v }
            // the caps (peaks) and the shadow (echo): they hold for a moment, then fall faster and faster
            if (vz.style === "peaks" || vz.style === "echo") {
                const n = vz.count, T = vz.tops.length === n ? vz.tops.slice() : new Array(n).fill(0), V = vz.fall.length === n ? vz.fall.slice() : new Array(n).fill(0)
                const wait = vz.style === "peaks" ? -7 : 0, g = vz.style === "peaks" ? 0.16 : 0.12
                for (let i = 0; i < n; i++) {
                    const v = vz.level(q, i)
                    if (v >= T[i]) { T[i] = v; V[i] = wait } else { V[i] += 1; if (V[i] > 0) T[i] = Math.max(v, T[i] - V[i] * g) }
                    if (T[i] > loud) loud = T[i]
                }
                vz.tops = T; vz.fall = V
            }
            // silence: draw the empty picture once, then nothing (no work 30 times a second for no sound)
            if (loud < 0.5 && vz.quiet) return
            vz.quiet = loud < 0.5
            vz.bars = q
            cv.requestPaint()
        }
    }

    property var tops: []
    property var fall: []
    // liquid: two shapes the graphics card draws. The one behind falls more slowly
    readonly property var five: colorMode === "accent" || colorMode === "mono" ? [colorAt(0)] : [0, 0.25, 0.5, 0.75, 1].map(function(t) { return vz.colorAt(t * (vz.count - 1)) })
    LiquidWave { id: liqB; visible: vz.style === "liquid"; anchors.fill: parent; mode: vz.flip ? "top" : "bottom"; points: liq.points; floor: 0.03; fall: 0.93; cs: vz.five; fillA: 0.3 }
    LiquidWave { id: liq; visible: vz.style === "liquid"; anchors.fill: parent; mode: vz.flip ? "top" : "bottom"; points: Math.max(12, Math.min(32, vz.count / 2)); gain: 0.86; floor: 0.03; cs: vz.five; fillA: 0.92 }
    // the others are drawn here
    property bool quiet: false
    Canvas {
        id: cv
        visible: vz.style !== "liquid"
        anchors.fill: parent
        onVisibleChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const n = vz.count, W = width, H = height, b = vz.bars, sty = vz.style, up = !vz.flip
            if (!b || b.length === 0) return
            const cols = vz.cols, w = Math.max(1, Math.round(vz.bw))
            const one = vz.colorMode === "accent" || vz.colorMode === "mono"
            const X = [], L = []
            for (let i = 0; i < n; i++) { X.push(Math.round(i * (vz.bw + vz.gap))); L.push(Math.max(0, Math.min(1, vz.level(b, i) / 100))) }
            // every bar in its color; with one color all of them are one path (one fill a frame)
            function each(draw) {
                if (one) { c.fillStyle = cols[0] || "#fff"; c.beginPath() }
                for (let i = 0; i < n; i++) {
                    if (!one) { c.fillStyle = cols[i] || "#fff"; c.beginPath() }
                    draw(i, X[i])
                    if (!one) c.fill()
                }
                if (one) c.fill()
            }
            function box(x, y, w2, h2, r) { if (h2 <= 0) return; r = Look.sq ? 0 : Look.rk * Math.min(r, w2 / 2, h2 / 2); if (r > 0.5) c.roundedRect(x, y, w2, h2, r, r); else c.rect(x, y, w2, h2) }
            // round only at the end that points into the screen
            function dome(x, h) {
                const r = Look.sq ? 0 : Look.rk * Math.min(w / 2, 16, h)
                if (up) { c.moveTo(x, H); c.lineTo(x, H - h + r); c.arcTo(x, H - h, x + r, H - h, r); c.lineTo(x + w - r, H - h); c.arcTo(x + w, H - h, x + w, H - h + r, r); c.lineTo(x + w, H) }
                else { c.moveTo(x, 0); c.lineTo(x, h - r); c.arcTo(x, h, x + r, h, r); c.lineTo(x + w - r, h); c.arcTo(x + w, h, x + w, h - r, r); c.lineTo(x + w, 0) }
                c.closePath()
            }
            if (sty === "pills") {
                each(function(i, x) { const h = Math.max(Math.min(w, 18), L[i] * H); box(x, (H - h) / 2, w, h, w / 2) })
            } else if (sty === "blocks") {
                const s = Math.max(5, Math.min(14, Math.round(vz.bw * 0.62))), g = Math.max(2, Math.round(s * 0.35))
                each(function(i, x) {
                    const k = Math.max(1, Math.round(L[i] * H / (s + g)))
                    for (let j = 0; j < k; j++) box(x, up ? H - s - j * (s + g) : j * (s + g), w, s, s * 0.4)
                })
            } else if (sty === "peaks") {
                const cap = Math.max(4, Math.min(8, Math.round(w * 0.4))), room = H - cap - 5
                each(function(i, x) { dome(x, Math.max(cap, L[i] * room)) })
                each(function(i, x) { const p = Math.min(1, (vz.tops[i] || 0) / 100) * room; box(x, up ? H - Math.max(cap, p) - 5 - cap : Math.max(cap, p) + 5, w, cap, cap / 2) })
            } else if (sty === "echo") {
                c.globalAlpha = 0.34
                each(function(i, x) { dome(x, Math.max(4, Math.min(1, (vz.tops[i] || 0) / 100) * H)) })
                c.globalAlpha = 1
                each(function(i, x) { dome(x, Math.max(4, L[i] * H * 0.86)) })
            } else if (sty === "hills") {
                // every other one, twice as wide and half see-through: where two meet it is denser
                c.globalAlpha = 0.5
                const st = n > 32 ? 4 : 2, hw = (vz.bw + vz.gap) * st * 1.15
                for (let i = 0; i < n; i += st) {
                    let m = 0
                    for (let j = i; j < Math.min(n, i + st); j++) m = Math.max(m, L[j])
                    const h = Math.max(6, m * H), x = X[i] + (vz.bw + vz.gap) * st / 2, y0 = up ? H : 0, y1 = up ? H - h : h
                    c.fillStyle = cols[one ? 0 : i] || "#fff"; c.beginPath()
                    if (Look.sq) { c.rect(x - hw / 2, Math.min(y0, y1), hw, h); c.fill(); continue }
                    c.moveTo(x - hw, y0); c.bezierCurveTo(x - hw * 0.45, y0, x - hw * 0.5, y1, x, y1); c.bezierCurveTo(x + hw * 0.5, y1, x + hw * 0.45, y0, x + hw, y0); c.closePath(); c.fill()
                }
                c.globalAlpha = 1
            } else if (sty === "stems") {
                const hd = Math.max(6, Math.min(26, w)), sw = Math.max(2, Math.round(hd * 0.22))
                each(function(i, x) {
                    const h = Math.max(hd, L[i] * H), m = x + w / 2
                    if (h > hd) box(m - sw / 2, up ? H - h + hd * 0.7 : 0, sw, h - hd * 0.7, 0)
                })
                each(function(i, x) { const h = Math.max(hd, L[i] * H); box(x + w / 2 - hd / 2, up ? H - h : h - hd, hd, hd, hd / 2) })
            } else if (sty === "steps") {
                const p = vz.bw + vz.gap, y = function(i) { const h = Math.max(4, i < 0 || i >= n ? 0 : L[i] * H); return up ? H - h : h }, base = up ? H : 0
                if (one) {
                    c.fillStyle = cols[0] || "#fff"; c.beginPath(); c.moveTo(0, base); c.lineTo(0, y(0))
                    for (let i = 0; i < n; i++) {
                        const xe = i === n - 1 ? W : (i + 1) * p, a = y(i), z = i === n - 1 ? base : y(i + 1), r = Look.sq ? 0 : Look.rk * Math.min(p / 2, 12, Math.abs(z - a) / 2), s = z > a ? 1 : -1
                        if (r < 0.5) { c.lineTo(xe, a); c.lineTo(xe, z) }
                        else { c.lineTo(xe - r, a); c.quadraticCurveTo(xe, a, xe, a + s * r); c.lineTo(xe, z - s * r); if (i < n - 1) c.quadraticCurveTo(xe, z, xe + r, z); else c.lineTo(xe, z) }
                    }
                    c.closePath(); c.fill()
                } else for (let i = 0; i < n; i++) { const a = y(i); c.fillStyle = cols[i] || "#fff"; c.fillRect(Math.floor(i * p), Math.min(a, base), Math.ceil(p) + 1, Math.abs(base - a)) }
            } else if (sty === "bars") {
                const rr = vz.shape === "pill" ? 0.5 : (vz.shape === "rounded" ? 0.3 : 0), r = Math.min(w / 2, w * rr, 14)
                each(function(i, x) { const h = Math.max(Math.max(2, r * 2), Math.round(L[i] * H)); box(x, up ? H - h : 0, w, h, r) })
                // one soft fade over the whole height: a little dimmer at the base, brightest in the middle, fading toward the tip
                c.globalCompositeOperation = "destination-in"
                const g = c.createLinearGradient(0, up ? 0 : H, 0, up ? H : 0)
                g.addColorStop(0, "rgba(0,0,0,0.3)"); g.addColorStop(0.5, "rgba(0,0,0,1)"); g.addColorStop(1, "rgba(0,0,0,0.82)")
                c.fillStyle = g
                c.fillRect(0, 0, W, H)
                c.globalCompositeOperation = "source-over"
            } else {
                each(function(i, x) { dome(x, Math.max(Math.min(w / 2, 8), L[i] * H)) })
            }
        }
    }
}
