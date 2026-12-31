import QtQuick

// V10: the widgets Shapes and Companion, and the photo as a Polaroid (Looks.js has their names). They move only while you can see them.
LookBase {
    id: w
    parts: ({ "photo-polaroid": polaroid, "art-bloom": bloom, "art-mosaic": mosaic, "art-bubbles": bubbles, "art-life": life, "pet-cat": cat, "pet-ghost": ghost, "pet-fish": fish })
    component Num: T { kind: "number"; color: w.fg; font.weight: Font.Bold }

    Component { id: polaroid; Item { implicitWidth: 270; implicitHeight: 318
        Rectangle { x: 9; y: 7; width: 252; height: 304; rotation: -3; radius: Look.sq ? 0 : 8; color: "#fbf9f4"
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
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : 90; color: w.soft }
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
            onPaint: { const c = getContext("2d"); c.reset(); for (let i = 0; i < g.length; i++) { if (!g[i]) continue; const x = (i % cx) * 15, y = Math.floor(i / cx) * 15; c.fillStyle = w.rgb(g[i] < 3 ? c2 : c1); c.beginPath(); const r = Look.sq ? 0 : g[i] < 3 ? 6.5 : 4; c.roundedRect(x + 1, y + 1, 13, 13, r, r); c.fill() } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); gl.sow() } } } } }

    // ================= a companion =================
    // it blinks now and then
    component Blink: Timer { id: bl; property bool shut: false; interval: shut ? 150 : 2600 + Math.random() * 3600; repeat: true; running: w.live; onTriggered: shut = !shut }
    Component { id: cat; Item { id: ct; implicitWidth: 250; implicitHeight: 200; readonly property bool sleeps: (w.now.getHours() < 7 || w.now.getHours() >= 22) && !petted; property bool petted: false; property real tail: 0; property real breath: 0; readonly property color fur: w.acc; readonly property color furD: Qt.darker(w.acc, 1.14)
        Blink { id: cb } Timer { interval: 60; repeat: true; running: w.live; onTriggered: { ct.breath = (ct.breath + 0.05) % 6.2832; ct.tail = (ct.tail + (ct.sleeps ? 0.02 : 0.07)) % 6.2832 } } Timer { id: pt; interval: 5000; onTriggered: ct.petted = false }
        Canvas { id: tl; anchors.fill: parent; property real a: ct.tail; property color c1: ct.furD; onAChanged: requestPaint(); onC1Changed: requestPaint(); onPaint: { const c = getContext("2d"); c.reset(); c.strokeStyle = w.rgb(c1); c.lineWidth = 20; c.lineCap = "round"; c.beginPath(); c.moveTo(186, 178); c.bezierCurveTo(236, 180, 240 + Math.sin(a) * 8, 142, 214 + Math.sin(a) * 20, 104 + Math.cos(a) * 6); c.stroke() } }
        Rectangle { x: 46; y: 84 - 2 * Math.sin(ct.breath); width: 158; height: 110 + 2 * Math.sin(ct.breath); topLeftRadius: 74; topRightRadius: 74; bottomLeftRadius: 40; bottomRightRadius: 40; color: ct.fur } Rectangle { x: 70; y: 176; width: 42; height: 22; radius: 11; color: ct.furD } Rectangle { x: 122; y: 176; width: 42; height: 22; radius: 11; color: ct.furD }
        Item { x: 28; y: (ct.sleeps ? 52 : 18) + Math.sin(ct.breath); width: 128; height: 104; rotation: ct.petted ? -7 : 0; Behavior on y { NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } } Behavior on rotation { NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            Blob { x: 4; y: -14; width: 46; height: 46; kind: "triangle"; color: ct.fur; rotation: -14 } Blob { x: 78; y: -14; width: 46; height: 46; kind: "triangle"; color: ct.fur; rotation: 14 } Blob { x: 15; y: -2; width: 24; height: 24; kind: "triangle"; color: w.acc2; rotation: -14 } Blob { x: 89; y: -2; width: 24; height: 24; kind: "triangle"; color: w.acc2; rotation: 14 }
            Rectangle { y: 8; width: 128; height: 96; radius: 48; color: ct.fur }
            Repeater { model: 2; Item { required property int index; readonly property bool shut: ct.sleeps || ct.petted || cb.shut; x: index ? 80 : 30; y: 46; width: 18; height: 20; Rectangle { anchors.centerIn: parent; width: parent.shut ? 20 : 15; height: parent.shut ? 4 : 20; radius: 8; color: w.ink; Rectangle { visible: !parent.parent.shut; x: 8; y: 4; width: 5; height: 5; radius: 3; color: "white" } } } }
            Rectangle { x: 57; y: 69; width: 14; height: 9; radius: 5; color: w.acc2 } Repeater { model: 4; Rectangle { required property int index; x: index % 2 ? 104 : -6; y: 66 + Math.floor(index / 2) * 11; width: 30; height: 3; radius: 1.5; color: w.a(w.ink, 0.45); rotation: (index % 2 ? 1 : -1) * (index < 2 ? -6 : 6) } } }
        Repeater { model: ct.sleeps ? 3 : 0; Num { required property int index; readonly property real f: (ct.breath / 6.2832 + index / 3) % 1; x: 150 + f * 34; y: 52 - f * 48; text: "z"; font.pixelSize: 15 + f * 17; opacity: Math.min(1, f * 4, (1 - f) * 3); color: w.fg } }
        Repeater { model: ct.petted ? 3 : 0; Blob { required property int index; readonly property real f: (ct.breath / 3.1416 + index / 3) % 1; x: 128 + index * 18; y: 40 - f * 40; width: 18; height: 18; kind: "heart"; color: w.acc2; opacity: Math.min(1, f * 4, (1 - f) * 3) } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { ct.petted = true; pt.restart() } } } }
    Component { id: ghost; Item { id: gh; implicitWidth: 190; implicitHeight: 230; property real a: 0; property real lx: 0; property bool shy: false; Blink { id: gb } Timer { interval: 50; repeat: true; running: w.live; onTriggered: gh.a = (gh.a + 0.045) % 6.2832 } Timer { interval: 2400; repeat: true; running: w.live; onTriggered: gh.lx = Math.random() * 2 - 1 } Timer { id: st; interval: 2200; onTriggered: gh.shy = false }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 212; width: 92 + 14 * Math.sin(gh.a); height: 12; radius: 6; color: Qt.rgba(0, 0, 0, 0.2) }
        Item { x: 15; y: 16 - 12 * Math.sin(gh.a); width: 160; height: 176; opacity: gh.shy ? 0.35 : 1; Behavior on opacity { NumberAnimation { duration: 320 } }
            Canvas { anchors.fill: parent; property real a: gh.a; property color c1: w.light ? "#ffffff" : "#f1eff6"; onAChanged: requestPaint(); onPaint: { const c = getContext("2d"); c.reset(); c.fillStyle = w.rgb(c1); c.beginPath(); c.moveTo(4, 80); c.arc(80, 80, 76, Math.PI, 0); c.lineTo(156, 156); for (let i = 0; i <= 38; i++) c.lineTo(156 - i * 4, 158 + 11 * Math.sin(i / 38 * Math.PI * 6 + a * 2)); c.closePath(); c.fill() } }
            Repeater { model: 2; Rectangle { required property int index; x: (index ? 94 : 46) + gh.lx * 7; y: gb.shut || gh.shy ? 74 : 62; width: 21; height: gb.shut || gh.shy ? 5 : 30; radius: 10; color: "#26232e"; Behavior on x { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } } } }
            Rectangle { x: 71 + gh.lx * 7; y: 104; width: 18; height: gh.shy ? 7 : 14; radius: 7; color: "#26232e"; Behavior on x { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } } } Rectangle { x: 26 + gh.lx * 5; y: 92; width: 21; height: 12; radius: 6; color: w.a(w.acc2, 0.6) } Rectangle { x: 113 + gh.lx * 5; y: 92; width: 21; height: 12; radius: 6; color: w.a(w.acc2, 0.6) } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { gh.shy = true; st.restart() } } } }
    Component { id: fish; Item { id: fi; implicitWidth: 250; implicitHeight: 240; property real a: 0; property real fx: 0.2; property int way: 1; property bool fed: false
        Timer { interval: 45; repeat: true; running: w.live; onTriggered: { fi.a = (fi.a + 0.09) % 6.2832; fi.fx += fi.way * (fi.fed ? 0.012 : 0.0042); if (fi.fx > 1) { fi.fx = 1; fi.way = -1 } else if (fi.fx < 0) { fi.fx = 0; fi.way = 1 } } } Timer { id: fe; interval: 4000; onTriggered: fi.fed = false }
        Rectangle { x: 9; y: 6; width: 232; height: 232; radius: 116; color: w.a(w.soft, Math.min(1, w.soft.a * 0.9)); border.width: 4; border.color: w.a(w.fg, 0.22) }
        Canvas { x: 9; y: 6; width: 232; height: 232; property real a: fi.a; property color c1: w.acc; onAChanged: requestPaint(); onPaint: { const c = getContext("2d"); c.reset(); c.beginPath(); c.arc(116, 116, 108, 0, 7); c.clip(); c.fillStyle = w.rgb(w.a(c1, 0.34)); c.beginPath(); c.moveTo(0, 232); for (let x = 0; x <= 232; x += 8) c.lineTo(x, 66 + 5 * Math.sin(x / 30 + a)); c.lineTo(232, 232); c.closePath(); c.fill(); c.fillStyle = w.rgb(w.a(c1, 0.55)); c.beginPath(); c.ellipse(16, 190, 200, 70); c.fill() } }
        Repeater { model: 3; Rectangle { required property int index; readonly property real h: 44 + index * 14; x: 158 + index * 13; y: 200 - h; width: 9; height: h; radius: 4.5; color: "#5fb98a"; rotation: 7 * Math.sin(fi.a + index); transformOrigin: Item.Bottom } }
        Item { x: 44 + fi.fx * 108; y: 116 + 14 * Math.sin(fi.a * 0.7); width: 62; height: 38; transform: Scale { origin.x: 31; xScale: fi.way > 0 ? 1 : -1 }
            Blob { x: -13; y: 5; width: 28; height: 28; kind: "heart"; color: Qt.darker(w.acc2, 1.12); rotation: 90 + 18 * Math.sin(fi.a * 3) } Rectangle { width: 60; height: 38; radius: 19; color: w.acc2 } Rectangle { x: 23; y: 3; width: 6; height: 32; radius: 3; color: Qt.rgba(1, 1, 1, 0.45) } Rectangle { x: 43; y: 10; width: 9; height: 9; radius: 5; color: "#1d1b22"; Rectangle { x: 4; y: 1; width: 3; height: 3; radius: 2; color: "white" } } }
        Repeater { model: 5; Rectangle { required property int index; readonly property real f: ((fi.a / 6.2832) + index * 0.21) % 1; x: 70 + index * 24 + 5 * Math.sin(f * 9 + index); y: 190 - f * 112; width: 5 + index % 3 * 2; height: width; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.55); opacity: Math.min(1, f * 5, (1 - f) * 5) } }
        Repeater { model: fi.fed ? 5 : 0; Rectangle { required property int index; x: 92 + index * 15; y: 78 + (index % 2) * 9; width: 6; height: 6; radius: 3; color: "#c98d4a" } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { fi.fed = true; fe.restart() } } } }
}
