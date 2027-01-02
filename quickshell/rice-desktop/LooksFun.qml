import QtQuick

// V10: the widget Shapes, and the photo as a Polaroid (Looks.js has their names). They move only while you can see them.
LookBase {
    id: w
    parts: ({ "photo-polaroid": polaroid, "art-bloom": bloom, "art-mosaic": mosaic, "art-bubbles": bubbles, "art-life": life })
    component Num: T { kind: "number"; color: w.fg; font.weight: Font.Bold }

    Component { id: polaroid; Item { implicitWidth: 270; implicitHeight: 318
        Rectangle { x: 9; y: 7; width: 252; height: 304; rotation: -3; radius: Look.sq ? 0 : Look.rk * 8; color: "#fbf9f4"
            PhotoWidget { x: 16; y: 16; width: 220; height: 230; pal: w.pal; bg: 0; running: w.running; shape: "square"; photo: w.conf.photo || ""; every: w.conf.every !== undefined ? w.conf.every : 10; scale: 1.13 }
            T { y: 262; width: 252; horizontalAlignment: Text.AlignHCenter; text: w.now.toLocaleDateString(Tr.loc, "d MMMM yyyy"); font.pixelSize: 16; font.weight: Font.Medium; color: "#4b4740" } }
        Rectangle { x: 88; y: 0; width: 94; height: 26; rotation: -5; color: w.a(w.acc, 0.6) } } }

    // ================= shapes =================
    Component { id: bloom; Item { implicitWidth: 300; implicitHeight: 300
        Repeater { model: [["clover8", 1, w.a(w.acc, 0.28), 90000], ["flower", 0.8, w.a(w.acc, 0.5), -70000], ["cookie12", 0.6, w.acc, 60000], ["sun", 0.4, w.acc2, -50000], ["cookie4", 0.2, w.ink2, 40000]]
            Blob { required property var modelData; anchors.centerIn: parent; width: 300 * modelData[1]; height: width; kind: modelData[0]; color: modelData[2]; SlowSpin { turn: parent.modelData[3] > 0 ? 360 : -360; period: Math.abs(parent.modelData[3]); running: w.live } } } } }
    // tiles that turn into another shape, one at a time
    Component { id: mosaic; Item { id: mo; implicitWidth: 340; implicitHeight: 272
        readonly property var kinds: ["circle", "cookie", "clover", "flower", "arch", "pill", "gem", "sun", "heart", "semicircle", "puffy", "square", "fan", "bun"]
        property var tiles: { const l = []; for (let i = 0; i < 20; i++) l.push([i * 5 + 2, i * 7]); return l }
        Timer { interval: 1300; repeat: true; running: w.live; onTriggered: { const l = mo.tiles.slice(), i = Math.floor(Math.random() * 20); l[i] = [Math.floor(Math.random() * 97), Math.floor(Math.random() * 97)]; mo.tiles = l } }
        Repeater { model: 20; Item { id: q; required property int index; readonly property var d: mo.tiles[index]; x: (index % 5) * 68; y: Math.floor(index / 5) * 68; width: 64; height: 64
            property var shown: d; onDChanged: if (d !== shown) sw.restart()
            SequentialAnimation { id: sw; NumberAnimation { target: b; property: "scale"; to: 0; duration: Look.ms(220); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.accel } ScriptAction { script: q.shown = q.d } NumberAnimation { target: b; property: "scale"; to: 1; duration: Look.ms(560); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            Blob { id: b; anchors.centerIn: parent; width: 60; height: 60; kind: mo.kinds[q.shown[0] % mo.kinds.length]; rotation: (q.shown[1] % 4) * 90; color: [w.acc, w.acc2, w.soft, w.a(w.acc, 0.5)][q.shown[1] % 4] } } } } }
    Component { id: bubbles; Item { implicitWidth: 180; implicitHeight: 330
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 90; color: w.soft }
        Item { anchors.fill: parent; Repeater { model: 9; Rectangle { id: q; required property int index; property real f: (index * 0.29) % 1; readonly property real s: 22 + (index * 17) % 40; x: 90 - s / 2 + Math.sin(f * 5 + index * 1.7) * (60 - s / 2); y: 280 - f * 236 - s / 2 + 12; width: s; height: s * (1 + 0.12 * Math.sin(f * 20)); radius: s / 2; color: index % 3 ? w.acc : w.acc2; opacity: Math.min(1, f * 7, (1 - f) * 7) * 0.92
            Timer { interval: 50; repeat: true; running: w.live; onTriggered: q.f = (q.f + 0.0022 + (q.index % 4) * 0.0009) % 1 } } } } } }
    // Conway's game of life; it starts again when nothing happens any more. A click does too
    Component { id: life; Item { implicitWidth: 360; implicitHeight: 240
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Canvas { id: gl; x: 15; y: 15; width: 330; height: 210; readonly property int cx: 22; readonly property int cy: 14; property var g: []; property var last: []; property int calm: 0; property color c1: w.acc; property color c2: w.acc2; onC1Changed: requestPaint()
            function sow() { const l = []; for (let i = 0; i < cx * cy; i++) l.push(Math.random() < 0.3 ? 1 : 0); g = l; calm = 0; requestPaint() }
            function step() { const n = []; let alike = 0; for (let y = 0; y < cy; y++) for (let x = 0; x < cx; x++) { let s = 0; for (let a = -1; a < 2; a++) for (let b = -1; b < 2; b++) if (a || b) s += g[((y + a + cy) % cy) * cx + (x + b + cx) % cx] ? 1 : 0; const o = g[y * cx + x]; n.push(o ? (s === 2 || s === 3 ? Math.min(9, o + 1) : 0) : s === 3 ? 1 : 0) }
                for (let i = 0; i < n.length; i++) if (!!n[i] === !!last[i]) alike++; last = g; g = n; calm = alike > n.length - 3 ? calm + 1 : 0; if (calm > 8) sow(); requestPaint() }
            Component.onCompleted: sow(); Timer { interval: 420; repeat: true; running: w.live; onTriggered: gl.step() }
            onPaint: { const c = getContext("2d"); c.reset(); for (let i = 0; i < g.length; i++) { if (!g[i]) continue; const x = (i % cx) * 15, y = Math.floor(i / cx) * 15; c.fillStyle = w.rgb(g[i] < 3 ? c2 : c1); c.beginPath(); const r = Look.sq ? 0 : Look.rk * (g[i] < 3 ? 6.5 : 4); c.roundedRect(x + 1, y + 1, 13, 13, r, r); c.fill() } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); gl.sow() } } } } }
}
