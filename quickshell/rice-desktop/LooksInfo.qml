import Quickshell
import QtQuick

// V10: more looks for the weather, and the widgets Sun, Moon and Outside (Looks.js has their names). The weather is rice-weather's; the
// moon is worked out here.
LookBase {
    id: w
    parts: ({ "sky-pill": spill, "sky-big": sbig, "sky-hours": shours, "sky-window": swin, "sun-arc": sarc, "sun-bar": sbar, "sun-ring": suring,
        "moon-disc": mdisc, "moon-card": mcard, "moon-strip": mstrip, "meteo-tiles": mtiles, "meteo-dials": mdials, "meteo-list": mlist })
    component Num: T { kind: "number"; color: w.fg; font.weight: Font.Bold }
    readonly property var wx: BarSvc.wx
    Timer { interval: 900000; repeat: true; triggeredOnStart: true; running: w.running && w.wid !== "moon" && (BarSvc.wx === null || !BarSvc.shown); onTriggered: BarSvc.refreshWx() }
    readonly property string temp: wx ? wx.temp + "°" : "--°"
    readonly property string cond: wx ? Tr.wx(wx.cond) : Tr.t("Looking outside...")
    readonly property int rise: { const v = wx ? mins(wx.sunrise) : -1; return v < 0 ? 420 : v }
    readonly property int down: { const v = wx ? mins(wx.sunset) : -1; return v < 0 ? 1140 : v }
    readonly property bool dark: nowM < rise || nowM > down
    readonly property real sunAt: Math.max(0, Math.min(1, (nowM - rise) / Math.max(1, down - rise)))

    // ================= the weather =================
    Component { id: spill; Item { implicitWidth: Math.max(200, sr.implicitWidth + 40); implicitHeight: 66
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 33; color: w.soft }
        Row { id: sr; x: 9; anchors.verticalCenter: parent.verticalCenter; spacing: 12
            Item { width: 48; height: 48; Blob { anchors.fill: parent; kind: Look.shape; color: w.acc; SlowSpin { turn: 360; period: 60000; running: w.live } } WxIcon { anchors.centerIn: parent; size: 27; cond: w.wx ? w.wx.cond : ""; night: w.dark; color: w.ink } }
            Num { anchors.verticalCenter: parent.verticalCenter; text: w.temp; font.pixelSize: 30 } T { anchors.verticalCenter: parent.verticalCenter; text: w.cond; font.pixelSize: 15; font.weight: Font.Medium; color: w.fg2 } } } }
    Component { id: sbig; Item { implicitWidth: Math.max(330, bt.implicitWidth + 120); implicitHeight: 214
        Num { id: bt; text: w.temp; font.pixelSize: 164; font.weight: Font.Black; height: 160; verticalAlignment: Text.AlignVCenter } WxIcon { anchors.left: bt.right; anchors.leftMargin: 4; y: 10; size: 78; cond: w.wx ? w.wx.cond : ""; night: w.dark; color: w.acc }
        T { x: 6; y: 160; text: w.cond; font.pixelSize: 24; font.weight: Font.Bold; color: w.fg } T { x: 6; y: 189; text: w.wx ? w.wx.place + "  ·  ↑ " + w.wx.hi + "°  ↓ " + w.wx.lo + "°" : ""; font.pixelSize: 15; color: w.fg2 } } }
    Component { id: shours; Item { id: sh; implicitWidth: 420; implicitHeight: 212
        readonly property var hs: w.wx ? [{ h: -1, t: w.wx.temp, c: w.wx.cond, rain: 0 }].concat(w.wx.hours || []).slice(0, 6) : []
        readonly property real lo: hs.length ? Math.min.apply(null, hs.map(function(h) { return h.t })) : 0
        readonly property real hi: hs.length ? Math.max.apply(null, hs.map(function(h) { return h.t })) : 1
        readonly property real dx: hs.length > 1 ? 340 / (hs.length - 1) : 340
        function py(t) { return 96 - (t - lo) / Math.max(1, hi - lo) * 34 }
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        T { x: 22; y: 14; text: w.wx ? w.wx.place : w.cond; font.pixelSize: 16; font.weight: Font.Bold; color: w.fg } T { anchors.right: parent.right; anchors.rightMargin: 22; y: 16; text: w.wx ? w.cond : ""; font.pixelSize: 13; color: w.fg2 }
        Canvas { x: 0; y: 40; width: 420; height: 120; property var hs: sh.hs; property color c1: w.acc; onHsChanged: requestPaint(); onC1Changed: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); const h = hs; if (h.length < 2) return
                function way() { c.beginPath(); c.moveTo(40, sh.py(h[0].t)); for (let i = 1; i < h.length; i++) { const x0 = 40 + (i - 1) * sh.dx, x1 = 40 + i * sh.dx, m = (x0 + x1) / 2; c.bezierCurveTo(m, sh.py(h[i - 1].t), m, sh.py(h[i].t), x1, sh.py(h[i].t)) } }
                way(); c.lineTo(40 + (h.length - 1) * sh.dx, 116); c.lineTo(40, 116); c.closePath(); const g = c.createLinearGradient(0, 50, 0, 116); g.addColorStop(0, w.rgb(w.a(c1, 0.35))); g.addColorStop(1, w.rgb(w.a(c1, 0))); c.fillStyle = g; c.fill()
                way(); c.strokeStyle = w.rgb(c1); c.lineWidth = 5; c.lineCap = "round"; c.stroke() } }
        Repeater { model: sh.hs; Item { required property var modelData; required property int index; x: 40 + index * sh.dx
            Rectangle { x: -7; y: 40 + sh.py(parent.modelData.t) - 7; width: 14; height: 14; radius: Look.sq ? 0 : Look.rk * 7; color: parent.index ? w.acc : w.acc2; border.width: 3; border.color: Qt.rgba(w.soft.r, w.soft.g, w.soft.b, 1) } Num { x: -width / 2; y: 40 + sh.py(parent.modelData.t) - 32; text: parent.modelData.t + "°"; font.pixelSize: 16 }
            WxIcon { x: -width / 2; y: 154; size: 20; cond: parent.modelData.c; night: parent.index ? parent.modelData.h < 6 || parent.modelData.h >= 20 : w.dark; color: w.fg2 } T { x: -width / 2; y: 180; text: parent.index ? w.two(parent.modelData.h) + ":00" : Tr.t("Now"); font.pixelSize: 12; color: w.dim } } } } }
    // a window: the sky as it is now, with the sun or the moon where it stands, clouds, rain and snow
    Component { id: swin; Item { id: win; implicitWidth: 236; implicitHeight: 300; readonly property int kind: wk.kind
        WxIcon { id: wk; visible: false; cond: w.wx ? w.wx.cond : ""; night: w.dark }
        readonly property bool grey: kind === 1 || kind >= 3
        readonly property real low: w.dark ? 0 : Math.max(0, 1 - Math.min(w.nowM - w.rise, w.down - w.nowM) / 70)      // near sunrise and sunset
        Rectangle { id: pane; anchors.fill: parent; topLeftRadius: Look.sq ? 0 : Look.rk * 118; topRightRadius: topLeftRadius; bottomLeftRadius: Look.sq ? 0 : Look.rk * 34; bottomRightRadius: bottomLeftRadius; clip: false
            gradient: Gradient { GradientStop { position: 0; color: w.dark ? (win.grey ? "#1c2230" : "#10162e") : win.grey ? "#7f93a8" : Qt.tint("#5aa7ee", Qt.rgba(0.35, 0.2, 0.55, 0.5 * win.low)) }
                GradientStop { position: 1; color: w.dark ? (win.grey ? "#39425a" : "#2c3a6b") : win.grey ? "#c0ccd8" : Qt.tint("#cfe9ff", Qt.rgba(1, 0.55, 0.3, 0.75 * win.low)) } } }
        Item { id: scene; anchors.fill: parent
            Repeater { model: w.dark && win.kind !== 1 ? 14 : 0; Rectangle { required property int index; x: 30 + (index * 67) % 176; y: 34 + (index * 41) % 118; width: 2 + index % 3; height: width; radius: width / 2; color: "white"; opacity: 0.35 + (index % 4) * 0.18 } }
            Item { readonly property real p: w.dark ? 0.62 : w.sunAt; x: 40 + p * 118; y: 128 - Math.sin(Math.PI * p) * 84; width: 46; height: 46; opacity: win.kind === 1 || win.kind >= 3 ? 0.35 : 1
                Blob { visible: !w.dark; anchors.centerIn: parent; width: 62; height: 62; kind: "sun"; color: "#ffd873"; SlowSpin { turn: 360; period: 40000; running: w.live } } Rectangle { visible: w.dark; anchors.fill: parent; radius: 23; color: "#f3efe0"; Rectangle { x: 10; y: 12; width: 9; height: 9; radius: 5; color: "#d9d4c0" } Rectangle { x: 25; y: 25; width: 12; height: 12; radius: 6; color: "#d9d4c0" } } }
            Repeater { model: win.kind === 0 ? 0 : win.kind === 2 ? 1 : 3; Item { id: cl; required property int index; property real go: index * 0.33; width: 92; height: 38; x: -70 + ((go % 1) * 330); y: 74 + index * 27; scale: 1 - index * 0.13; opacity: x > 126 ? Math.max(0, 1 - (x - 126) / 40) : Math.max(0, Math.min(1, (x + 30) / 46))
                Timer { interval: 60; repeat: true; running: w.live; onTriggered: cl.go = (cl.go + 0.0011) % 1 }
                readonly property color c: w.dark ? "#7c87a3" : win.kind >= 3 ? "#e3e9ef" : "white"; Rectangle { y: 16; width: 92; height: 22; radius: 11; color: cl.c } Rectangle { x: 16; y: 3; width: 32; height: 32; radius: 16; color: cl.c } Rectangle { x: 40; y: -5; width: 38; height: 38; radius: 19; color: cl.c } } }
            Repeater { model: win.kind === 3 || win.kind === 5 ? 16 : win.kind === 4 ? 14 : 0; Rectangle { id: dr; required property int index; readonly property bool snow: win.kind === 4; property real f: (index * 0.37) % 1; x: 26 + (index * 53) % 184 + (snow ? Math.sin(f * 7 + index) * 7 : -f * 10); y: 128 + f * 108; width: snow ? 6 : 3; height: snow ? 6 : 13; radius: width / 2; color: snow ? "white" : "#a9d3ff"; opacity: f > 0.85 ? (1 - f) / 0.15 : Math.min(1, f * 6)
                Timer { interval: 45; repeat: true; running: w.live; onTriggered: dr.f = (dr.f + (dr.snow ? 0.007 : 0.035)) % 1 } } } }
        Rectangle { y: 226; width: 236; height: 74; bottomLeftRadius: Look.sq ? 0 : Look.rk * 34; bottomRightRadius: bottomLeftRadius; color: w.dark ? "#141a2b" : win.kind === 4 ? "#eef3f8" : "#3c6b57"
            Num { x: 20; anchors.verticalCenter: parent.verticalCenter; text: w.temp; font.pixelSize: 36; color: !w.dark && win.kind === 4 ? "#1d2733" : "white" } T { x: 104; width: 120; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: w.cond; font.pixelSize: 13; font.weight: Font.DemiBold; color: !w.dark && win.kind === 4 ? "#1d2733" : "white" } } } }

    // ================= the sun =================
    readonly property string sunSay: { const l = dark ? (nowM > down ? rise + 1440 - nowM : rise - nowM) : down - nowM, t = Math.floor(l / 60) + " " + Tr.t("h") + " " + two(l % 60) + " min"; return (dark ? Tr.t("Sunrise in") : Tr.t("Sunset in")) + " " + t }
    Component { id: sarc; Item { implicitWidth: 350; implicitHeight: 206
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Canvas { id: ac; x: 0; y: 0; width: 350; height: 160; property real p: w.sunAt; property bool d: w.dark; property color c0: w.track; property color c1: w.acc; onPChanged: requestPaint(); onDChanged: requestPaint(); onC0Changed: requestPaint(); onC1Changed: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); c.lineCap = "round"; c.lineWidth = 7; const a0 = Math.PI * 1.07, a1 = Math.PI * 1.93; c.strokeStyle = w.rgb(c0); c.beginPath(); c.arc(175, 172, 138, a0, a1); c.stroke(); if (d) return; c.strokeStyle = w.rgb(c1); c.beginPath(); c.arc(175, 172, 138, a0, a0 + (a1 - a0) * Math.max(0.001, p)); c.stroke() } }
        Item { readonly property real an: Math.PI * (1.07 + 0.86 * w.sunAt); visible: !w.dark; x: 175 + 138 * Math.cos(an) - 22; y: 172 + 138 * Math.sin(an) - 22; width: 44; height: 44; Blob { anchors.fill: parent; kind: "sun"; color: w.acc2; SlowSpin { turn: 360; period: 30000; running: w.live } } }
        Column { anchors.horizontalCenter: parent.horizontalCenter; y: 92; spacing: 0; MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 30; name: w.dark ? "bedtime" : "wb_twilight"; glyph: ""; color: w.acc } T { anchors.horizontalCenter: parent.horizontalCenter; text: w.sunSay; font.pixelSize: 15; font.weight: Font.DemiBold; color: w.fg } }
        Num { x: 24; y: 172; text: "↑ " + w.hm(w.rise); font.pixelSize: 16 } Num { anchors.right: parent.right; anchors.rightMargin: 24; y: 172; text: "↓ " + w.hm(w.down); font.pixelSize: 16 } } }
    Component { id: sbar; Item { implicitWidth: 420; implicitHeight: 100
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        T { x: 22; y: 14; text: w.sunSay; font.pixelSize: 15; font.weight: Font.DemiBold; color: w.fg } Num { anchors.right: parent.right; anchors.rightMargin: 22; y: 14; text: w.hm(w.rise) + " – " + w.hm(w.down); font.pixelSize: 14; color: w.fg2 }
        Rectangle { x: 20; y: 52; width: 380; height: 24; radius: Look.sq ? 0 : Look.rk * 12; color: w.track; Rectangle { x: 380 * w.rise / 1440; width: 380 * (w.down - w.rise) / 1440; height: 24; radius: Look.sq ? 0 : Look.rk * 12; color: w.acc } Item { x: 380 * w.nowM / 1440 - 17; y: -5; width: 34; height: 34; Blob { anchors.fill: parent; kind: w.dark ? "circle" : "sun"; color: w.acc2 } } } } }
    Component { id: suring; Item { implicitWidth: 230; implicitHeight: 230
        Canvas { anchors.fill: parent; property int m: w.nowM; property int r0: w.rise; property int d0: w.down; property color c0: w.track; property color c1: w.acc; onMChanged: requestPaint(); onR0Changed: requestPaint(); onD0Changed: requestPaint(); onC0Changed: requestPaint(); onC1Changed: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); c.lineCap = "round"; const an = function(v) { return v / 1440 * 2 * Math.PI + Math.PI / 2 }; c.lineWidth = 16; c.strokeStyle = w.rgb(c0); c.beginPath(); c.arc(115, 115, 98, 0, 7); c.stroke(); c.strokeStyle = w.rgb(c1); c.beginPath(); c.arc(115, 115, 98, an(r0), an(d0)); c.stroke() } }
        Item { readonly property real an: w.nowM / 1440 * 2 * Math.PI + Math.PI / 2; x: 115 + 98 * Math.cos(an) - 18; y: 115 + 98 * Math.sin(an) - 18; width: 36; height: 36; Blob { anchors.fill: parent; kind: w.dark ? "circle" : "sun"; color: w.acc2 } }
        Column { anchors.centerIn: parent; spacing: 2; MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 30; name: w.dark ? "bedtime" : "light_mode"; glyph: ""; color: w.acc2 } Num { anchors.horizontalCenter: parent.horizontalCenter; text: "↑ " + w.hm(w.rise); font.pixelSize: 19 } Num { anchors.horizontalCenter: parent.horizontalCenter; text: "↓ " + w.hm(w.down); font.pixelSize: 19 } } } }

    // ================= the moon =================
    // days since a new moon (6 January 2000), in a month of 29.53 days: 0 new .. 0.5 full .. 1 new
    function phase(t) { const v = ((t.getTime() - Date.UTC(2000, 0, 6, 18, 14)) / 86400000 / 29.530588853) % 1; return v < 0 ? v + 1 : v }
    readonly property real ph: phase(now)
    function moonName(p) { return Tr.t(p < 0.03 || p > 0.97 ? "New moon" : p < 0.22 ? "Waxing crescent" : p < 0.28 ? "First quarter" : p < 0.47 ? "Waxing moon" : p < 0.53 ? "Full moon" : p < 0.72 ? "Waning moon" : p < 0.78 ? "Last quarter" : "Waning crescent") }
    readonly property int lit: Math.round((1 - Math.cos(ph * 2 * Math.PI)) / 2 * 100)
    component Moon: Canvas { property real p: w.ph; property bool plain: false; onPChanged: requestPaint(); onWidthChanged: requestPaint()
        onPaint: { const c = getContext("2d"); c.reset(); const r = width / 2 - 1, x = width / 2; c.fillStyle = "#3a3d49"; c.beginPath(); c.arc(x, x, r, 0, 7); c.fill()
            // the bright side: half a circle and half an ellipse
            const right = p < 0.5, q = Math.cos(p * 2 * Math.PI); c.fillStyle = "#f2eede"; c.beginPath(); c.moveTo(x, x - r)
            for (let i = 0; i <= 40; i++) { const a = -Math.PI / 2 + Math.PI * i / 40; c.lineTo(x + (right ? 1 : -1) * r * Math.cos(a), x + r * Math.sin(a)) }
            for (let i = 40; i >= 0; i--) { const a = -Math.PI / 2 + Math.PI * i / 40; c.lineTo(x + (right ? 1 : -1) * r * Math.cos(a) * q, x + r * Math.sin(a)) } c.closePath(); c.fill()
            if (plain) return; c.save(); c.beginPath(); c.arc(x, x, r, 0, 7); c.clip(); c.fillStyle = "rgba(120,112,92,0.22)"; for (const m of [[-0.3, -0.35, 0.24], [0.22, -0.15, 0.17], [-0.12, 0.3, 0.2], [0.42, 0.36, 0.13], [-0.55, 0.1, 0.1], [0.1, -0.62, 0.1]]) { c.beginPath(); c.arc(x + m[0] * r, x + m[1] * r, m[2] * r, 0, 7); c.fill() } c.restore() } }
    Component { id: mdisc; Item { implicitWidth: 210; implicitHeight: 262; Moon { x: 5; width: 200; height: 200 } T { y: 208; width: 210; horizontalAlignment: Text.AlignHCenter; text: w.moonName(w.ph); font.pixelSize: 18; font.weight: Font.Bold; color: w.fg } T { y: 234; width: 210; horizontalAlignment: Text.AlignHCenter; text: w.lit + "% " + Tr.t("lit"); font.pixelSize: 14; color: w.fg2 } } }
    Component { id: mcard; Item { implicitWidth: 350; implicitHeight: 146; readonly property int full: Math.round(((0.5 - w.ph + 1) % 1) * 29.53)
        Card { anchors.fill: parent; k: w.bg; pal: w.pal } Moon { x: 20; y: 20; width: 106; height: 106 }
        Column { x: 146; anchors.verticalCenter: parent.verticalCenter; width: 190; spacing: 1; T { width: 190; wrapMode: Text.WordWrap; text: w.moonName(w.ph); font.pixelSize: 20; font.weight: Font.Bold; color: w.fg } T { text: w.lit + "% " + Tr.t("lit"); font.pixelSize: 14; color: w.fg2 } T { width: 190; wrapMode: Text.WordWrap; text: Tr.t("Full moon") + ": " + Holi.inDays(parent.parent.full); font.pixelSize: 14; color: w.acc } } } }
    Component { id: mstrip; Item { implicitWidth: 420; implicitHeight: 124
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Row { x: 18; y: 18; spacing: 6; Repeater { model: 7; Column { id: q; required property int index; readonly property var d: new Date(w.now.getTime() + index * 86400000); width: 50; spacing: 8; Moon { anchors.horizontalCenter: parent.horizontalCenter; width: 44; height: 44; plain: true; p: w.phase(q.d) } T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.week(false)[(q.d.getDay() + 6) % 7]; font.pixelSize: 13; font.weight: q.index ? Font.Medium : Font.Bold; color: q.index ? w.fg2 : w.acc } Num { anchors.horizontalCenter: parent.horizontalCenter; y: -4; text: q.d.getDate(); font.pixelSize: 11; font.weight: Font.Medium; color: w.dim } } } } } }

    // ================= outside =================
    readonly property var facts: [["air", Tr.t("Wind"), wx ? wx.wind + (wx.unit === "F" ? " mph" : " km/h") : "--", wx ? Math.min(1, wx.wind / 80) : 0], ["humidity_percentage", Tr.t("Humidity"), wx ? wx.hum + "%" : "--", wx ? wx.hum / 100 : 0],
        ["device_thermostat", Tr.t("Feels"), wx ? wx.feels + "°" : "--", wx ? Math.max(0, Math.min(1, ((wx.unit === "F" ? (wx.feels - 32) / 1.8 : wx.feels) + 20) / 60)) : 0], ["sunny", "UV", wx && wx.uv !== undefined ? String(wx.uv) : "--", wx ? Math.min(1, (wx.uv || 0) / 11) : 0]]
    Component { id: mtiles; Item { implicitWidth: 320; implicitHeight: 236
        Repeater { model: w.facts; Item { id: q; required property var modelData; required property int index; x: (index % 2) * 164; y: Math.floor(index / 2) * 122; width: 156; height: 114
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (index % 3 === 0 ? 40 : 28); readonly property int index: q.index; color: index % 3 === 0 ? w.acc : w.soft } MIcon { x: 18; y: 16; size: 25; name: q.modelData[0]; glyph: ""; color: q.index % 3 === 0 ? w.ink : w.acc } Num { x: 18; y: 46; text: q.modelData[2]; font.pixelSize: 26; color: q.index % 3 === 0 ? w.ink : w.fg } T { x: 18; y: 82; text: q.modelData[1]; font.pixelSize: 13; font.weight: Font.Medium; color: q.index % 3 === 0 ? w.ink : w.fg2; opacity: 0.85 } } } } }
    Component { id: mdials; Item { implicitWidth: 470; implicitHeight: 146
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Row { x: 19; y: 18; spacing: 12; Repeater { model: w.facts; Item { id: q; required property var modelData; required property int index; width: 99; height: 112
            WavyArc { x: 8; width: 83; height: 83; thick: 7; waves: 12; moving: false; value: Math.max(0.01, q.modelData[3]); color: q.index % 2 ? w.acc2 : w.acc; track: w.track } MIcon { x: 8; width: 83; y: 28; height: 27; size: 26; name: q.modelData[0]; glyph: ""; color: w.fg } Num { y: 88; width: 99; horizontalAlignment: Text.AlignHCenter; text: q.modelData[2]; font.pixelSize: 16 } } } } } }
    Component { id: mlist; Item { implicitWidth: 250; implicitHeight: 172
        Column { spacing: 9; Repeater { model: w.facts; Row { required property var modelData; spacing: 12; MIcon { anchors.verticalCenter: parent.verticalCenter; size: 26; name: parent.modelData[0]; glyph: ""; color: w.acc } Num { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[2]; font.pixelSize: 26 } T { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[1]; font.pixelSize: 15; color: w.fg2 } } } } } }
}
