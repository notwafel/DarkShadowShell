import QtQuick

// The numbers of the performance overlay (Hud.qml on the screen, Settings > Gaming as its preview): only what you
// picked, in your order. What belongs together shares a line: CPU use, its heat, its clock.
// The same file is in rice-desktop and rice-settings (tests/same.sh).
Rectangle {
    id: hp
    property var d: ({})                  // the last line of rice-hud perf
    property var frames: []               // the last frame times, in ms
    property var items: []
    property bool inRow: false            // everything side by side, one line
    property real size: 1
    property real back: 0.62
    property color accent: "#8fe0c8"
    property string font: "Inter"
    property string numFont: "Inter"
    property bool sharp: false            // no round corners (Minimal mode)
    property real rk: 1                   // how round its corners are
    property string now: ""
    readonly property color ink: "#F3F5F6"
    readonly property color soft: Qt.rgba(1, 1, 1, 0.62)
    readonly property var kinds: ({ fps: "FPS", ft: "FPS", graph: "graph", cpu: "CPU", ctemp: "CPU", cclock: "CPU", cpower: "CPU",
        gpu: "GPU", gtemp: "GPU", gclock: "GPU", gpower: "GPU", gfan: "GPU", vram: "VRAM", ram: "RAM", swap: "SWAP", net: "NET", disk: "DISK", bat: "BAT", time: "" })
    // [{ name, keys }], in the order of the first of each
    readonly property var lines: {
        const o = [], at = {}
        for (const i of items) {
            const n = kinds[i]
            if (n === undefined) continue
            if (i === "graph" || at[n] === undefined) { at[n] = o.length; o.push({ name: n, keys: [i] }) } else o[at[n]].keys.push(i)
        }
        return o
    }
    function gb(v) { return v === undefined || v === null ? "–" : v.toFixed(1) }
    function speed(v) { v = v || 0; return v >= 1e6 ? (v / 1048576).toFixed(1) + "M" : Math.round(v / 1024) + "K" }
    function n(v, u) { return v === undefined || v === null ? "–" : Math.round(v) + (u || "") }
    function val(k) {
        switch (k) {
        case "fps": return n(d.fps)
        case "ft": return d.ft ? d.ft.toFixed(1) + " ms" : "–"
        case "cpu": case "gpu": return n(d[k], "%")
        case "ctemp": case "gtemp": return n(d[k], "°")
        case "cclock": case "gclock": return d[k] ? (d[k] >= 1000 ? (d[k] / 1000).toFixed(1) + " GHz" : Math.round(d[k]) + " MHz") : "–"
        case "cpower": case "gpower": return n(d[k], " W")
        case "gfan": return n(d.gfan, d.fanpc ? "%" : "")
        case "vram": return gb(d.vram) + (d.vramt ? " / " + Math.round(d.vramt) + " GB" : "")
        case "ram": return gb(d.ram) + (d.ramt ? " / " + Math.round(d.ramt) + " GB" : "")
        case "swap": return gb(d.swap) + " GB"
        case "net": return "↓ " + speed(d.rx) + "  ↑ " + speed(d.tx)
        case "disk": return "R " + speed(d.dr) + "  W " + speed(d.dw)
        case "bat": return n(d.bat, "%") + (d.charging ? " +" : "")
        case "time": return hp.now
        }
        return ""
    }
    // too warm, or slow: the number says so by itself
    function tint(k) {
        if ((k === "ctemp" || k === "gtemp") && d[k] >= 85) return "#FF8A80"
        if (k === "fps") return d.fps > 0 ? accent : soft
        return ink
    }
    readonly property real u: 13 * size
    implicitWidth: body.implicitWidth + u * 1.7; implicitHeight: body.implicitHeight + u * 1.2
    width: implicitWidth; height: implicitHeight
    radius: sharp ? 0 : rk * Math.min(height / 2, u * 1.15)
    color: Qt.rgba(0.045, 0.05, 0.06, back)

    component Part: Row {
        id: pt
        required property var modelData
        spacing: hp.u * 0.7
        Text { visible: text !== ""; text: pt.modelData.name; color: hp.accent; font.family: hp.font; font.pixelSize: hp.u * 0.78; font.weight: Font.Bold; font.letterSpacing: 0.4
            width: hp.inRow ? undefined : hp.u * 2.7; anchors.baseline: vals.baseline }
        Row {
            id: vals
            spacing: hp.u * 0.75
            baselineOffset: hp.u * 1.02
            Repeater {
                model: pt.modelData.keys
                // room for the widest value: the box does not jump while the numbers change
                Text { required property string modelData
                    text: hp.val(modelData); color: hp.tint(modelData)
                    font.family: hp.numFont; font.pixelSize: hp.u * (modelData === "fps" ? 1.24 : 1); font.weight: modelData === "fps" ? Font.Bold : Font.DemiBold
                    font.features: ({ "tnum": 1 })
                    width: Math.max(implicitWidth, hp.u * (({ fps: 2.4, ft: 3.6, cpu: 2.4, gpu: 2.4, ctemp: 1.7, gtemp: 1.7, cclock: 4.1, gclock: 4.1, cpower: 2.7, gpower: 2.7, net: 7.2, disk: 7.2 })[modelData] || 1))
                    anchors.baseline: parent.top; anchors.baselineOffset: hp.u * 1.02
                }
            }
            height: hp.u * 1.45
        }
    }
    component Graph: Canvas {
        id: gr
        width: hp.inRow ? hp.u * 7 : Math.max(hp.u * 12, 40); height: hp.u * (hp.inRow ? 1.4 : 2.2)
        property var f: hp.frames
        property color a: hp.accent
        onFChanged: requestPaint()
        onAChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset()
            const w = width, h = height, m = 60, l = f.slice(-m)
            c.lineJoin = "round"; c.lineCap = "round"
            if (l.length < 2) { c.strokeStyle = Qt.rgba(1, 1, 1, 0.22); c.lineWidth = 1.5; c.beginPath(); c.moveTo(1, h - 3); c.lineTo(w - 1, h - 3); c.stroke(); return }
            // the middle of the graph is the usual frame: a slow one stands out as a spike, whatever your frame rate
            const s = l.slice().sort(function(x, y) { return x - y }), mid = Math.max(0.5, s[Math.floor(s.length / 2)])
            const y = function(v) { return h - 2 - Math.min(1, v / (mid * 2.6)) * (h - 4) }
            c.beginPath()
            for (let i = 0; i < l.length; i++) { const x = w - 1 - (l.length - 1 - i) * (w - 2) / (m - 1); if (i === 0) c.moveTo(x, y(l[i])); else c.lineTo(x, y(l[i])) }
            c.strokeStyle = a; c.lineWidth = Math.max(1.4, hp.u * 0.13); c.stroke()
            c.lineTo(w - 1, h); c.lineTo(w - 1 - (l.length - 1) * (w - 2) / (m - 1), h); c.closePath()
            const g = c.createLinearGradient(0, 0, 0, h); g.addColorStop(0, Qt.rgba(a.r, a.g, a.b, 0.34)); g.addColorStop(1, Qt.rgba(a.r, a.g, a.b, 0))
            c.fillStyle = g; c.fill()
        }
    }
    Grid {
        id: body
        x: hp.u * 0.85; y: hp.u * 0.6
        columns: hp.inRow ? 99 : 1
        rowSpacing: hp.u * 0.12; columnSpacing: hp.u * 1.1
        verticalItemAlignment: Grid.AlignVCenter
        Repeater {
            model: hp.lines
            Loader {
                id: ld
                required property var modelData
                sourceComponent: modelData.name === "graph" ? grC : ptC
                Component { id: grC; Graph { } }
                Component { id: ptC; Part { modelData: ld.modelData } }
            }
        }
        Text { visible: hp.lines.length === 0; text: "…"; color: hp.soft; font.pixelSize: hp.u }
    }
}
