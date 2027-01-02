import QtQuick

// Your keys on the screen (Hud.qml in games, Settings > Gaming as its preview): each one lights up while you hold it,
// and leaves a trail as long as you held it. Under them: keys a second, the most there were, all of them.
// The same file is in rice-desktop and rice-settings (tests/same.sh).
Item {
    id: hk
    property var keys: []                 // [{ c: evdev code, l: label, x, y, w }], in key widths
    property bool count: true
    property var stats: []                // kps, avg, max, total, bpm
    property bool trail: true
    property real size: 1
    property real back: 0.62
    property color accent: "#8fe0c8"
    property color inkOn: "#0b2019"
    property string font: "Inter"
    property string numFont: "Inter"
    property bool sharp: false
    property real rk: 1                   // how round its corners are
    property bool asleep: false           // nothing can be read yet: drawn, but dim
    signal clicked(int code)
    property bool pickable: false

    readonly property real u: 46 * size
    readonly property real gap: 5 * size
    readonly property real cols: { let m = 1; for (const k of keys) m = Math.max(m, k.x + k.w); return m }
    readonly property real rows: { let m = 1; for (const k of keys) m = Math.max(m, k.y + 1); return m }
    readonly property real trailH: trail ? u * 2.1 : 0
    readonly property bool anyStat: stats.length > 0
    implicitWidth: cols * (u + gap) - gap
    implicitHeight: trailH + rows * (u + gap) - gap + (anyStat ? gap + u * 0.78 : 0)
    width: implicitWidth; height: implicitHeight
    opacity: asleep ? 0.5 : 1

    property var down: ({})
    property var hits: ({})
    property var stamps: []               // when the presses of the last second were
    property int total: 0
    property int kps: 0
    property int most: 0
    property double first: 0
    property double last: 0
    property real avg: 0
    signal pressed(int code)
    signal released(int code)
    function feed(code, on) {
        const d = Object.assign({}, down)
        if (on) {
            if (d[code]) return
            d[code] = true
            const h = Object.assign({}, hits); h[code] = (h[code] || 0) + 1; hits = h
            const t = Date.now()
            if (first === 0 || t - last > 8000) { first = t; run0 = total }       // a long rest does not count in the average
            last = t
            total++
            stamps.push(t); tally(); beat.running = true
            pressed(code)
        } else { delete d[code]; released(code) }
        down = d
    }
    property int run0: 0
    function tally() {
        const t = Date.now()
        while (stamps.length && t - stamps[0] > 1000) stamps.shift()
        kps = stamps.length; if (kps > most) most = kps
        avg = (total - run0) / Math.max(1, (Math.max(last, first + 1000) - first) / 1000)
    }
    function clear() { hits = {}; stamps = []; total = 0; kps = 0; most = 0; first = 0; avg = 0; run0 = 0; down = {} }
    Timer { id: beat; interval: 100; repeat: true; onTriggered: { hk.tally(); if (hk.stamps.length === 0) running = false } }

    // the trails: a bar grows out of the key while it is held, then flies up and fades
    Item {
        id: sky
        width: parent.width; height: hk.trailH
        visible: hk.trail
        clip: true
        Repeater {
            model: hk.trail ? hk.keys : []
            Item {
                id: lane
                required property var modelData
                x: modelData.x * (hk.u + hk.gap) + (width0 - width) / 2
                readonly property real width0: modelData.w * (hk.u + hk.gap) - hk.gap
                width: Math.min(width0, hk.u) * 0.56; height: sky.height
                readonly property real pace: hk.u * 0.0042                       // key widths a millisecond
                property var bars: []                                            // [{ a: down since, b: up since or 0 }]
                Connections {
                    target: hk
                    function onPressed(c) { if (c === lane.modelData.c) { lane.bars = lane.bars.concat([{ a: Date.now(), b: 0 }]).slice(-14); cv.requestPaint(); fa.running = true } }
                    function onReleased(c) { if (c === lane.modelData.c && lane.bars.length) { const l = lane.bars.slice(); const e = l[l.length - 1]; if (e.b === 0) l[l.length - 1] = { a: e.a, b: Date.now() }; lane.bars = l } }
                }
                // only while there is something to see
                FrameAnimation { id: fa; running: false; onTriggered: {
                    const t = Date.now(), l = lane.bars.filter(function(e) { return e.b === 0 || (t - e.b) * lane.pace < lane.height })
                    if (l.length !== lane.bars.length) lane.bars = l
                    if (l.length === 0) running = false
                    cv.requestPaint() } }
                Canvas {
                    id: cv; anchors.fill: parent
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        const t = Date.now(), w = width, h = height, r = hk.sharp ? 0 : hk.rk * w * 0.28
                        for (const e of lane.bars) {
                            const bot = e.b === 0 ? h : h - (t - e.b) * lane.pace, top = Math.max(-r, h - (t - e.a) * lane.pace)
                            if (bot <= 0) continue
                            c.beginPath(); c.roundedRect(0, top, w, Math.max(w * 0.22, bot - top), r, r)
                            const g = c.createLinearGradient(0, 0, 0, h); const a = hk.accent
                            g.addColorStop(0, Qt.rgba(a.r, a.g, a.b, 0)); g.addColorStop(1, Qt.rgba(a.r, a.g, a.b, 0.85))
                            c.fillStyle = g; c.fill()
                        }
                    }
                }
            }
        }
    }

    Repeater {
        model: hk.keys
        Rectangle {
            id: cap
            required property var modelData
            readonly property bool on: hk.down[modelData.c] === true
            x: modelData.x * (hk.u + hk.gap); y: hk.trailH + modelData.y * (hk.u + hk.gap)
            width: modelData.w * (hk.u + hk.gap) - hk.gap; height: hk.u
            // held: it goes round and takes your color
            radius: hk.sharp ? 0 : hk.rk * (on ? hk.u * 0.46 : hk.u * 0.26)
            color: on ? hk.accent : Qt.rgba(0.045, 0.05, 0.06, hk.back)
            border.width: on ? 0 : 1; border.color: Qt.rgba(1, 1, 1, 0.14)
            scale: on ? 0.93 : 1
            Behavior on radius { NumberAnimation { duration: cap.on ? 50 : 260; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: cap.on ? 40 : 260; easing.type: Easing.OutBack } }
            Behavior on color { ColorAnimation { duration: cap.on ? 30 : 220 } }
            readonly property int n: hk.hits[modelData.c] || 0
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: (parent.height - height) / 2 - (hk.count ? hk.u * 0.11 : 0)
                text: cap.modelData.l; color: cap.on ? hk.inkOn : "#F3F5F6"
                font.family: hk.font; font.weight: Font.Bold
                font.pixelSize: Math.min(hk.u * 0.36, (cap.width - hk.u * 0.28) / Math.max(1, cap.modelData.l.length) * 1.7)
            }
            Text {
                visible: hk.count
                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: hk.u * 0.1
                text: cap.n; color: cap.on ? hk.inkOn : Qt.rgba(1, 1, 1, 0.6)
                font.family: hk.numFont; font.pixelSize: hk.u * 0.22; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 })
            }
            MouseArea { anchors.fill: parent; enabled: hk.pickable; cursorShape: Qt.PointingHandCursor; onClicked: hk.clicked(cap.modelData.c) }
        }
    }
    Row {
        id: st
        visible: hk.anyStat
        y: hk.trailH + hk.rows * (hk.u + hk.gap); spacing: hk.gap
        Repeater {
            model: hk.stats
            Rectangle {
                id: sb
                required property string modelData
                width: (hk.width - (hk.stats.length - 1) * hk.gap) / hk.stats.length; height: hk.u * 0.78
                radius: hk.sharp ? 0 : hk.rk * hk.u * 0.26; color: Qt.rgba(0.045, 0.05, 0.06, hk.back)
                Column {
                    anchors.centerIn: parent; spacing: -hk.u * 0.03
                    Text { anchors.horizontalCenter: parent.horizontalCenter
                        text: sb.modelData === "kps" ? hk.kps : sb.modelData === "max" ? hk.most : sb.modelData === "total" ? hk.total : sb.modelData === "avg" ? hk.avg.toFixed(1) : Math.round(hk.kps * 15)
                        color: "#F3F5F6"; font.family: hk.numFont; font.pixelSize: hk.u * 0.32; font.weight: Font.Bold; font.features: ({ "tnum": 1 }) }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: sb.modelData.toUpperCase(); color: hk.accent; font.family: hk.font; font.pixelSize: hk.u * 0.17; font.weight: Font.Bold; font.letterSpacing: 0.5 }
                }
            }
        }
    }
}
