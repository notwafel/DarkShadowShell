import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick

// V10: more looks for the system, the storage, the battery and the internet; and the widgets Volume and brightness, Switches and Apps
// (Looks.js has their names).
LookBase {
    id: w
    parts: ({ "resources-tubes": tubes, "resources-dials": rdials, "resources-graph": graph, "resources-text": rtext, "storage-ring": sring, "storage-blocks": sblocks,
        "battery-cell": cell, "battery-ring": bring, "battery-number": bnum, "net-tides": tides, "net-big": nbig, "net-pill": npill,
        "dials-bars": dbars, "dials-knobs": dknobs, "dials-tall": dtall, "switches-tiles": stiles, "switches-round": sround, "switches-column": scol, "apps-grid": agrid, "apps-row": arow, "apps-shape": ashape })
    component Btn: LookBtn { of: w }
    component Num: T { kind: "number"; color: w.fg; font.weight: Font.Bold }
    StatsHold { on: (w.wid === "resources" || w.wid === "net") && w.running && !Look.covered; gpu: w.wid === "resources" }
    readonly property var st: Stats.st
    readonly property var four: [["CPU", st.cpu || 0, "%", acc, ink], ["RAM", st.ram || 0, "%", acc2, ink2]].concat(Stats.haveGpu ? [["GPU", st.gpu || 0, "%", acc, ink]] : []).concat(st.temp > 0 ? [["°C", st.temp, "°", st.temp > 85 ? warn : acc2, ink2]] : [])

    // ================= the system =================
    Component { id: tubes; Item { implicitWidth: 40 + w.four.length * 62 - 12; implicitHeight: 250
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Row { x: 20; y: 20; spacing: 12; Repeater { model: w.four.length; Column { id: q; required property int index; readonly property var d: w.four[index] || ["", 0, "", w.acc, w.ink]; spacing: 8
            Rectangle { width: 50; height: 178; radius: Look.sq ? 0 : Look.rk * 25; color: w.track; Rectangle { anchors.bottom: parent.bottom; width: 50; height: 50 + 128 * Math.min(1, q.d[1] / 100); radius: Look.sq ? 0 : Look.rk * 25; color: q.d[3]; Behavior on height { NumberAnimation { duration: Look.ms(900); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
                Num { anchors.horizontalCenter: parent.horizontalCenter; y: 13; text: Math.round(q.d[1]); font.pixelSize: 18; color: q.d[4] } } }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: q.d[0]; font.pixelSize: 13; font.weight: Font.DemiBold; color: w.fg2 } } } } } }
    // half a circle, open below
    component Dial: Item { id: dl; property real v: 0; property color c: w.acc; property string big: ""; property string small: ""; property real thick: 13; width: 124; height: 112
        property real shown: v; Behavior on shown { NumberAnimation { duration: Look.ms(800); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        Canvas { anchors.fill: parent; property real p: dl.shown; property color c0: w.track; property color c1: dl.c; onPChanged: requestPaint(); onC0Changed: requestPaint(); onC1Changed: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); c.lineCap = "round"; c.lineWidth = dl.thick; const r = Math.min(width, height * 1.12) / 2 - dl.thick / 2 - 1, x = width / 2, y = r + dl.thick / 2 + 1, a0 = Math.PI * 0.82, a1 = Math.PI * 2.18, a = a0 + (a1 - a0) * Math.max(0.001, Math.min(1, p))
                c.strokeStyle = w.rgb(c0); c.beginPath(); c.arc(x, y, r, a0, a1); c.stroke(); c.strokeStyle = w.rgb(c1); c.beginPath(); c.arc(x, y, r, a0, a); c.stroke() } }
        Num { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.29; text: dl.big; font.pixelSize: parent.height * 0.28 } T { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.68; text: dl.small; font.pixelSize: parent.height * 0.13; font.weight: Font.DemiBold; color: w.fg2 } }
    Component { id: rdials; Item { implicitWidth: 36 + w.four.length * 134 - 10; implicitHeight: 146
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Row { x: 18; y: 20; spacing: 10; Repeater { model: w.four.length; Dial { required property int index; readonly property var d: w.four[index] || ["", 0, "", w.acc]; v: d[1] / 100; c: d[3]; big: Math.round(d[1]) + d[2]; small: d[0] === "°C" ? Tr.t("Heat") : d[0] } } } } }
    Component { id: graph; Item { implicitWidth: 350; implicitHeight: 226
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Repeater { model: 2; Item { id: q; required property int index; readonly property bool cpu: index === 0; x: 20; y: 16 + index * 102; width: 310; height: 94
            T { text: q.cpu ? "CPU" : "RAM"; font.pixelSize: 14; font.weight: Font.Bold; color: w.fg2 } Num { anchors.right: parent.right; y: -6; text: q.cpu ? (w.st.cpu || 0) + "%" : (w.st.ramu || 0).toFixed(1) + " / " + Math.round(w.st.ramt || 0) + " GB"; font.pixelSize: q.cpu ? 25 : 18 }
            Sparkline { y: 28; width: 310; height: 62; values: q.cpu ? Stats.hist.cpu : Stats.hist.ram; color: q.cpu ? w.acc : w.acc2 } } } } }
    Component { id: rtext; Item { implicitWidth: 230; implicitHeight: w.four.length * 62
        Column { Repeater { model: w.four.length; Row { required property int index; readonly property var d: w.four[index] || ["", 0, "", w.acc]; spacing: 14; height: 62
            Num { width: 128; horizontalAlignment: Text.AlignRight; text: Math.round(parent.d[1]) + parent.d[2]; font.pixelSize: 54; font.weight: Font.Black; color: index % 2 ? w.fg : w.acc } T { anchors.verticalCenter: parent.verticalCenter; text: parent.d[0] === "°C" ? Tr.t("Heat") : parent.d[0]; font.pixelSize: 18; font.weight: Font.DemiBold; color: w.fg2 } } } } } }

    // ================= the storage =================
    component Disk: StorageWidget { visible: false; width: 1; height: 1; pal: w.pal; running: w.running }
    Component { id: sring; Item { implicitWidth: 210; implicitHeight: 210; Disk { id: dk }
        WavyArc { anchors.fill: parent; thick: 14; waves: 16; moving: false; value: Math.max(0.01, dk.frac); color: dk.frac > 0.9 ? w.warn : w.acc; track: w.track }
        Column { anchors.centerIn: parent; spacing: -3; Num { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(dk.frac * 100) + "%"; font.pixelSize: 44 } T { anchors.horizontalCenter: parent.horizontalCenter; text: dk.gb(dk.free) + " " + Tr.t("free"); font.pixelSize: 14; color: w.fg2 } } } }
    Component { id: sblocks; Item { implicitWidth: 344; implicitHeight: 150; Disk { id: dk }
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        T { x: 20; y: 14; text: Tr.t("Storage"); font.pixelSize: 15; font.weight: Font.Bold; color: w.fg } T { anchors.right: parent.right; anchors.rightMargin: 20; y: 16; text: dk.gb(dk.used) + " / " + dk.gb(dk.used + dk.free); font.pixelSize: 13; color: w.fg2 }
        Grid { x: 20; y: 46; columns: 12; spacing: 6; Repeater { model: 36; Rectangle { required property int index; readonly property bool on: index < Math.round(dk.frac * 36); width: 19.8; height: 24; radius: Look.sq ? 0 : Look.rk * (on ? 7 : 10); color: on ? (dk.frac > 0.9 ? w.warn : w.acc) : w.track } } } } }

    // ================= the battery =================
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBat: !!bat && bat.isLaptopBattery
    readonly property real charge: hasBat ? bat.percentage : 1
    readonly property bool plugged: !UPower.onBattery
    readonly property color batC: !plugged && charge < 0.16 ? warn : acc
    readonly property string batSay: !hasBat ? Tr.t("Plugged in") : plugged ? Tr.t("Charging") : Tr.t("On battery")
    Component { id: cell; Item { implicitWidth: 286; implicitHeight: 128
        Rectangle { width: 268; height: 128; radius: Look.sq ? 0 : Look.rk * 40; color: w.soft } Rectangle { x: 272; y: 42; width: 14; height: 44; topRightRadius: Look.sq ? 0 : Look.rk * 10; bottomRightRadius: topRightRadius; color: w.soft }
        Rectangle { x: 10; y: 10; height: 108; width: Math.max(62, 248 * w.charge); radius: Look.sq ? 0 : Look.rk * 31; color: w.batC; Behavior on width { NumberAnimation { duration: Look.ms(900); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
        Row { x: 28; anchors.verticalCenter: parent.verticalCenter; spacing: 8; MIcon { visible: w.plugged; anchors.verticalCenter: parent.verticalCenter; size: 34; name: "bolt"; glyph: ""; color: w.charge > 0.25 ? w.ink : w.fg } Num { text: Math.round(w.charge * 100) + "%"; font.pixelSize: 52; font.weight: Font.Black; color: w.charge > 0.55 ? w.ink : w.fg } } } }
    Component { id: bring; Item { implicitWidth: 190; implicitHeight: 190
        WavyArc { anchors.fill: parent; thick: 13; waves: 16; moving: w.plugged && w.live && w.hasBat; value: Math.max(0.01, w.charge); color: w.batC; track: w.track }
        Column { anchors.centerIn: parent; spacing: -2; MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 27; name: w.plugged ? "bolt" : "battery_full"; glyph: ""; color: w.batC } Num { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(w.charge * 100) + "%"; font.pixelSize: 40 } } } }
    Component { id: bnum; Item { implicitWidth: 290; implicitHeight: 132
        Num { text: Math.round(w.charge * 100) + "%"; font.pixelSize: 96; font.weight: Font.Black; color: w.batC; height: 104; verticalAlignment: Text.AlignVCenter } T { x: 4; y: 104; text: w.batSay; font.pixelSize: 19; font.weight: Font.Medium; color: w.fg2 } } }

    // ================= the internet =================
    function sp(b) { b = b || 0; return b >= 1048576 ? [(b / 1048576).toFixed(b >= 104857600 ? 0 : 1), "MB/s"] : [String(Math.round(b / 1024)), "kB/s"] }
    Component { id: tides; Item { implicitWidth: 350; implicitHeight: 176; readonly property var rx: Stats.hist.rx || []; readonly property var tx: Stats.hist.tx || []; readonly property real peak: Math.max(65536, Math.max.apply(null, rx.concat(tx).concat([0]))) * 1.08
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Sparkline { x: 18; y: 44; width: 314; height: 58; values: parent.rx; peak: parent.peak; color: w.acc } Sparkline { x: 18; y: 106; width: 314; height: 58; values: parent.tx; peak: parent.peak; color: w.acc2; transform: Scale { origin.y: 29; yScale: -1 } }
        Rectangle { x: 18; y: 103; width: 314; height: 2; radius: 1; color: w.track }
        T { x: 20; y: 14; text: "↓ " + w.sp(w.st.rx).join(" "); font.pixelSize: 16; font.weight: Font.Bold; color: w.acc } T { anchors.right: parent.right; anchors.rightMargin: 20; y: 14; text: "↑ " + w.sp(w.st.tx).join(" "); font.pixelSize: 16; font.weight: Font.Bold; color: w.acc2 } } }
    Component { id: nbig; Item { implicitWidth: 300; implicitHeight: 144
        Repeater { model: 2; Row { required property int index; readonly property var v: w.sp(index ? w.st.tx : w.st.rx); y: index * 72; spacing: 12; MIcon { anchors.verticalCenter: parent.verticalCenter; size: 38; name: index ? "north" : "south"; glyph: ""; color: index ? w.acc2 : w.acc } Num { id: bn; text: parent.v[0]; font.pixelSize: 58; font.weight: Font.Black } T { anchors.baseline: bn.baseline; text: parent.v[1]; font.pixelSize: 18; color: w.fg2 } } } } }
    Component { id: npill; Item { implicitWidth: 292; implicitHeight: 58
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 29; color: w.soft }
        Repeater { model: 2; Row { required property int index; x: 12 + index * 138; anchors.verticalCenter: parent.verticalCenter; spacing: 8; Rectangle { width: 36; height: 36; radius: Look.sq ? 0 : Look.rk * 18; color: index ? w.acc2 : w.acc; MIcon { anchors.centerIn: parent; size: 19; name: index ? "north" : "south"; glyph: ""; color: index ? w.ink2 : w.ink } } Num { anchors.verticalCenter: parent.verticalCenter; text: w.sp(index ? w.st.tx : w.st.rx).join(" "); font.pixelSize: 15 } } } } }

    // ================= volume and brightness =================
    readonly property var sink: wid === "dials" ? Pipewire.defaultAudioSink : null
    PwObjectTracker { objects: w.sink ? [w.sink] : [] }
    Timer { interval: 5000; repeat: true; triggeredOnStart: true; running: w.wid === "dials" && w.running && !Look.covered; onTriggered: Bright.read() }
    readonly property var two_: [{ n: Tr.t("Volume"), s: sink && sink.audio && sink.audio.muted ? "volume_off" : "volume_up", v: Vol.of(sink), k: 0 }].concat(Bright.pct >= 0 ? [{ n: Tr.t("Brightness"), s: "brightness_6", v: Bright.pct / 100, k: 1 }] : [])
    function turn(k, v) { v = Math.max(0, Math.min(1, v)); if (k === 0) Vol.set(sink, v); else Bright.put(v * 100) }
    Component { id: dbars; Item { implicitWidth: 350; implicitHeight: 24 + w.two_.length * 62
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Column { x: 18; y: 16; spacing: 10; Repeater { model: w.two_.length; Item { id: q; required property int index; readonly property var d: w.two_[index] || { v: 0, s: "", k: 0 }; width: 314; height: 52
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 18; color: w.track } Rectangle { height: 52; width: Math.max(52, 314 * q.d.v); radius: Look.sq ? 0 : Look.rk * 18; color: q.index ? w.acc2 : w.acc; MIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 24; name: q.d.s; glyph: ""; color: q.index ? w.ink2 : w.ink } }
            Num { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: Math.round(q.d.v * 100); font.pixelSize: 18; color: q.d.v > 0.86 ? (q.index ? w.ink2 : w.ink) : w.fg }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true; onPressed: function(m) { w.turn(q.d.k, m.x / width) } onPositionChanged: function(m) { if (pressed) w.turn(q.d.k, m.x / width) } onWheel: function(e) { w.turn(q.d.k, q.d.v + (e.angleDelta.y > 0 ? 0.04 : -0.04)) } } } } } } }
    Component { id: dknobs; Item { implicitWidth: 30 + w.two_.length * 156; implicitHeight: 190
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Row { x: 23; y: 18; spacing: 16; Repeater { model: w.two_.length; Item { id: q; required property int index; readonly property var d: w.two_[index] || { v: 0, s: "", n: "", k: 0 }; readonly property real an: -135 + 270 * d.v; width: 140; height: 156
            Dial { width: 140; height: 125; thick: 10; v: q.d.v; c: q.index ? w.acc2 : w.acc }
            Blob { x: 27; y: 21; width: 86; height: 86; kind: "cookie12"; color: w.fill_; rotation: q.an } Rectangle { x: 67; y: 28; width: 6; height: 22; radius: 3; color: q.index ? w.acc2 : w.acc; transform: Rotation { origin.x: 3; origin.y: 36; angle: q.an } } Num { x: 27; y: 50; width: 86; horizontalAlignment: Text.AlignHCenter; text: Math.round(q.d.v * 100); font.pixelSize: 24 }
            T { width: 140; y: 130; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: q.d.n; font.pixelSize: 14; font.weight: Font.DemiBold; color: w.fg2 }
            MouseArea { width: 140; height: 125; cursorShape: Qt.PointingHandCursor; preventStealing: true; function go(m) { let a = Math.atan2(m.x - 70, 64 - m.y) * 180 / Math.PI; w.turn(q.d.k, (Math.max(-135, Math.min(135, a)) + 135) / 270) } onPressed: function(m) { go(m) } onPositionChanged: function(m) { if (pressed) go(m) } onWheel: function(e) { w.turn(q.d.k, q.d.v + (e.angleDelta.y > 0 ? 0.04 : -0.04)) } } } } } } }
    readonly property color fill_: Qt.rgba(soft.r, soft.g, soft.b, 1)
    Component { id: dtall; Item { implicitWidth: w.two_.length * 84 - 14; implicitHeight: 250
        Row { spacing: 14; Repeater { model: w.two_.length; Item { id: q; required property int index; readonly property var d: w.two_[index] || { v: 0, s: "", k: 0 }; width: 70; height: 250
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 35; color: w.soft } Rectangle { anchors.bottom: parent.bottom; width: 70; height: Math.max(70, 250 * q.d.v); radius: Look.sq ? 0 : Look.rk * 35; color: q.index ? w.acc2 : w.acc } MIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 204; size: 28; name: q.d.s; glyph: ""; color: q.index ? w.ink2 : w.ink }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true; onPressed: function(m) { w.turn(q.d.k, 1 - m.y / height) } onPositionChanged: function(m) { if (pressed) w.turn(q.d.k, 1 - m.y / height) } onWheel: function(e) { w.turn(q.d.k, q.d.v + (e.angleDelta.y > 0 ? 0.04 : -0.04)) } } } } } } }

    // ================= switches =================
    property var sv: ({})
    Process { id: svP; command: [Quickshell.env("HOME") + "/.local/bin/rice-services", "state"]; stdout: StdioCollector { onStreamFinished: { try { w.sv = JSON.parse(text); w.hop = ({}) } catch (e) { } } } }
    Timer { interval: 20000; repeat: true; triggeredOnStart: true; running: w.wid === "switches" && w.running && !Look.covered; onTriggered: if (!svP.running && !hopT.running) svP.running = true }
    property var hop: ({})                     // just switched: shown right away
    readonly property var sw: [["wifi", "wifi", "Wi-Fi"], ["bluetooth", "bluetooth", "Bluetooth"], ["dnd", "do_not_disturb_on", "Do Not Disturb"], ["nightlight", "nightlight", "Night light"], ["awake", "coffee", "Keep awake"]]
    function lit(k) { return hop[k] !== undefined ? hop[k] : sv[k] === true }
    function flip(k) { if (Look.locked) return; const v = !lit(k), h = Object.assign({}, hop); h[k] = v; hop = h; Sfx.play(v ? "switch-on" : "switch-off"); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-services", "set", k, v ? "on" : "off"]); hopT.restart() }
    Timer { id: hopT; interval: 1500; onTriggered: if (!svP.running) svP.running = true }
    component Sw: Rectangle { id: s; property var d: ["", "", ""]; readonly property bool on: w.lit(d[0]); property bool named: false; width: 62; height: 62; radius: Look.sq ? 0 : Look.rk * (on ? 20 : 31); color: on ? w.acc : w.track
        Behavior on radius { NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } Behavior on color { ColorAnimation { duration: Look.ms(200) } } scale: sm.pressed ? 0.93 : 1; Behavior on scale { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } }
        MIcon { x: s.named ? 17 : (s.width - width) / 2; anchors.verticalCenter: parent.verticalCenter; size: 26; name: s.d[1]; glyph: ""; color: s.on ? w.ink : w.fg } T { visible: s.named; x: 52; width: s.width - 62; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: Tr.t(s.d[2]); font.pixelSize: 14; font.weight: Font.DemiBold; color: s.on ? w.ink : w.fg }
        MouseArea { id: sm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: w.flip(s.d[0]) } }
    Component { id: stiles; Item { implicitWidth: 350; implicitHeight: 238
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Repeater { model: w.sw; Sw { required property var modelData; required property int index; d: modelData; named: true; x: index < 4 ? 16 + (index % 2) * 163 : 16; y: 16 + Math.floor(index / 2) * 70; width: index < 4 ? 155 : 318; height: 62 } } } }
    Component { id: sround; Item { implicitWidth: 382; implicitHeight: 86
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 43; color: w.soft } Row { x: 14; y: 12; spacing: 11; Repeater { model: w.sw; Sw { required property var modelData; d: modelData } } } } }
    Component { id: scol; Item { implicitWidth: 86; implicitHeight: 382
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 43; color: w.soft } Column { x: 12; y: 14; spacing: 11; Repeater { model: w.sw; Sw { required property var modelData; d: modelData } } } } }

    // ================= your apps (the ones pinned to the dock) =================
    readonly property var pins: wid !== "apps" ? [] : (Look.pins || []).slice(0, look === "shape" ? 4 : look === "row" ? 8 : 12)
    component App: Item { id: ap; property string aid: ""; property real s: 54; readonly property var e: { DesktopEntries.applications.values.length; return DesktopEntries.heuristicLookup(aid) } width: s + 10; height: s + 10
        AppIcon { anchors.centerIn: parent; size: ap.s; name: ap.e ? ap.e.icon : ap.aid; keys: [ap.aid, ap.e ? ap.e.name : ""]; look: Look.iconLook; shape: Look.iconShape; colors: w.npal; hover: am.containsMouse; pressed: am.pressed }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); if (ap.e && !Look.locked) ap.e.execute() } } }
    NPal { id: np; theme: "shell" }
    readonly property var npal: np
    component None: T { visible: w.pins.length === 0; anchors.centerIn: parent; width: parent.width - 40; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: Tr.t("Pin apps to the dock: they stand here"); font.pixelSize: 13; color: w.fg2 }
    Component { id: agrid; Item { implicitWidth: 312; implicitHeight: 32 + Math.max(1, Math.ceil(w.pins.length / 4)) * 70
        Card { anchors.fill: parent; k: w.bg; pal: w.pal } None { } Grid { x: 16; y: 17; columns: 4; spacing: 6; Repeater { model: w.pins; App { required property string modelData; aid: modelData } } } } }
    Component { id: arow; Item { implicitWidth: Math.max(240, 28 + w.pins.length * 70); implicitHeight: 88
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 44; color: w.soft } None { } Row { x: 17; y: 12; spacing: 6; Repeater { model: w.pins; App { required property string modelData; aid: modelData } } } } }
    Component { id: ashape; Item { implicitWidth: 236; implicitHeight: 236
        Blob { anchors.fill: parent; kind: Look.shape; color: w.soft } None { } Grid { anchors.centerIn: parent; columns: 2; spacing: 4; Repeater { model: w.pins; App { required property string modelData; aid: modelData; s: 58 } } } } }
}
