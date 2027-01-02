import Quickshell
import QtQuick

// V10: more looks for the clock, the date, the week, the month, the countdown, the world clock and Focus; and the widgets Greeting,
// Day, Year and Timer (Looks.js has their names).
LookBase {
    id: w
    parts: ({ "clock-card": ccard, "clock-flip": flip, "clock-pair": pair, "clock-rings": rings, "clock-orbit": orbit, "clock-ruler": ruler, "clock-matrix": matrix, "clock-binary": binary,
        "date-leaf": leaf, "date-line": dline, "date-arc": darc, "week-dots": wdots, "week-bars": wbars, "week-wide": wwide, "month-plain": mplain, "month-dots": mdots, "month-ring": mring,
        "count-number": cnum, "count-bar": cbar, "world-list": wlist, "world-lines": wlines, "focus-ring": fring, "focus-bar": fbar,
        "hello-big": hbig, "hello-middle": hbig, "hello-pill": hpill, "day-glass": dglass, "day-line": dayline, "day-ring": dayring,
        "year-dots": ydots, "year-months": ymonths, "year-ring": yring, "year-bar": ybar, "timer-ring": tring, "timer-pill": tpill, "timer-big": tbig })
    readonly property string hh: two(now.getHours())
    readonly property string mm: two(now.getMinutes())
    readonly property int dim_: new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()          // days in this month
    readonly property int wd: (now.getDay() + 6) % 7
    readonly property int yearDays: Math.round((Date.UTC(now.getFullYear() + 1, 0, 1) - Date.UTC(now.getFullYear(), 0, 1)) / 86400000)
    readonly property int yearDay: Math.round((Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()) - Date.UTC(now.getFullYear(), 0, 1)) / 86400000)      // 0: the first
    readonly property real yearPart: (yearDay + nowM / 1440) / yearDays
    readonly property string dateSay: now.toLocaleDateString(Tr.loc, "ddd d MMM")

    component Btn: LookBtn { of: w }
    component Num: T { kind: "number"; color: w.fg; font.weight: Font.Bold }

    // ================= the clock =================
    // the hours lie over the minutes on a card in the color of your theme; what changes slides up into its place
    component Slip: Item {
        id: sl
        property string t: ""
        property string old: t
        property string cur: t
        property real k: 1
        property color color: "white"
        property real px: 150
        width: 236; height: px * 0.98; clip: true
        onTChanged: { old = cur; cur = t; k = 0; sa.restart() }
        NumberAnimation { id: sa; target: sl; property: "k"; from: 0; to: 1; duration: Look.ms(620); easing.type: Easing.OutCubic }
        Num { visible: sl.k < 1; opacity: 1 - sl.k; anchors.horizontalCenter: parent.horizontalCenter; y: (sl.height - implicitHeight) / 2 - sl.k * sl.height * 0.7; text: sl.old; font.pixelSize: sl.px; font.weight: Font.Black; color: sl.color }
        Num { opacity: sl.k; anchors.horizontalCenter: parent.horizontalCenter; y: (sl.height - implicitHeight) / 2 + (1 - sl.k) * sl.height * 0.7; text: sl.cur; font.pixelSize: sl.px; font.weight: Font.Black; color: sl.color }
    }
    Component { id: ccard; Item { id: cc; implicitWidth: 268; implicitHeight: 292
        readonly property var sk: Look.sk
        readonly property color fill: sk && sk.tile ? sk.tile : w.acc
        readonly property color on: sk && sk.inkTile ? sk.inkTile : w.ink
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (w.pal ? w.pal.radius : 26); opacity: w.bg
            gradient: Gradient { GradientStop { position: 0; color: w.a(cc.fill, cc.sk && cc.sk.glass ? 0.74 : 1) } GradientStop { position: 1; color: w.a(Qt.darker(cc.fill, 1.1), cc.sk && cc.sk.glass ? 0.82 : 1) } }
            border.width: cc.sk && cc.sk.glass ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.16) }
        Slip { anchors.horizontalCenter: parent.horizontalCenter; y: 106; t: w.mm; color: w.a(cc.on, 0.34) }
        Slip { anchors.horizontalCenter: parent.horizontalCenter; y: 6; t: w.hh; color: cc.on }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 250; text: w.dateSay; font.pixelSize: 18; font.weight: Font.DemiBold; color: w.a(cc.on, 0.92) } } }
    // two cards that fold over, like the boards of a railway station
    component Half: Item {
        property var fo: null
        property string s: ""
        property bool upper: true
        width: fo.width; height: fo.height / 2 - 1.5; y: upper ? 0 : fo.height / 2 + 1.5; clip: true
        Rectangle { y: parent.upper ? 0 : -fo.height / 2 - 1.5; width: fo.width; height: fo.height; radius: Look.sq ? 0 : Look.rk * 34; color: Qt.rgba(w.soft.r, w.soft.g, w.soft.b, Math.max(0.9, w.soft.a)) }
        Num { x: (fo.width - implicitWidth) / 2; y: (parent.upper ? 0 : -fo.height / 2 - 1.5) + (fo.height - implicitHeight) / 2; text: parent.s; font.pixelSize: 158; font.weight: Font.Black; color: w.fg }
    }
    component Fold: Item {
        id: fo
        readonly property var me: fo
        property string t: ""
        property string old: t
        property string cur: t
        property real k: 1                                      // 0 the old one .. 1 the new one
        width: 196; height: 216
        onTChanged: { old = cur; cur = t; k = 0; ka.restart() }
        NumberAnimation { id: ka; target: fo; property: "k"; from: 0; to: 1; duration: Look.ms(720); easing.type: Easing.InOutCubic }
        Half { fo: fo.me; s: fo.cur }
        Half { fo: fo.me; s: fo.k >= 1 ? fo.cur : fo.old; upper: false }
        Half { fo: fo.me; visible: fo.k < 0.5; s: fo.old; transform: Rotation { origin.x: fo.width / 2; origin.y: fo.height / 2; axis { x: 1; y: 0; z: 0 } angle: -180 * Math.min(0.5, fo.k) } }
        Half { fo: fo.me; visible: fo.k >= 0.5 && fo.k < 1; s: fo.cur; upper: false; transform: Rotation { origin.x: fo.width / 2; origin.y: 0; axis { x: 1; y: 0; z: 0 } angle: 180 * (1 - fo.k) } }
    }
    Component { id: flip; Item { implicitWidth: 408; implicitHeight: 262
        Row { spacing: 16; Fold { t: w.hh } Fold { t: w.mm } }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 230; text: w.dateSay; font.pixelSize: 19; font.weight: Font.DemiBold; color: w.fg } } }
    // hours and minutes, each in a shape of its own, one over the other
    Component { id: pair; Item { implicitWidth: 366; implicitHeight: 262
        Item { width: 208; height: 208; Blob { anchors.fill: parent; kind: "cookie"; color: w.acc; SlowSpin { turn: 360; period: 90000; running: w.live } }
            Num { anchors.centerIn: parent; text: w.hh; font.pixelSize: 104; font.weight: Font.Black; color: w.ink } }
        Item { x: 164; y: 30; width: 202; height: 202; Blob { anchors.fill: parent; kind: "clover"; color: w.acc2; SlowSpin { turn: -360; period: 120000; running: w.live } }
            Num { anchors.centerIn: parent; text: w.mm; font.pixelSize: 96; font.weight: Font.Black; color: w.ink2 } }
        T { x: 14; y: 222; text: w.dateSay; font.pixelSize: 19; font.weight: Font.DemiBold; color: w.fg } } }
    Component { id: rings; Item { implicitWidth: 300; implicitHeight: 300
        WavyArc { anchors.fill: parent; thick: 13; waves: 26; moving: false; value: Math.max(0.01, w.now.getMinutes() / 60); color: w.acc; track: w.track }
        WavyArc { anchors.fill: parent; anchors.margins: 31; thick: 13; waves: 18; moving: false; value: Math.max(0.01, (w.nowM % 720) / 720); color: w.acc2; track: w.track }
        Column { anchors.centerIn: parent; spacing: -4
            Num { anchors.horizontalCenter: parent.horizontalCenter; text: w.hh + ":" + w.mm; font.pixelSize: 58 }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: w.dateSay; font.pixelSize: 15; font.weight: Font.Medium; color: w.fg2 } } } }
    // the hour goes round like a planet, the minutes like its moon
    Component { id: orbit; Item { id: ob; implicitWidth: 310; implicitHeight: 310
        readonly property real ah: (w.nowM % 720) / 720 * 2 * Math.PI - Math.PI / 2
        readonly property real am: w.now.getMinutes() / 60 * 2 * Math.PI - Math.PI / 2
        Rectangle { anchors.centerIn: parent; width: 196; height: 196; radius: 98; color: "transparent"; border.width: 2; border.color: w.track }
        Rectangle { anchors.centerIn: parent; width: 270; height: 270; radius: 135; color: "transparent"; border.width: 2; border.color: w.track }
        Repeater { model: 12; Rectangle { required property int index; width: index % 3 ? 4 : 8; height: width; radius: width / 2; color: w.dim; x: 155 + 135 * Math.sin(index * Math.PI / 6) - width / 2; y: 155 - 135 * Math.cos(index * Math.PI / 6) - width / 2 } }
        Item { x: 155 + 98 * Math.cos(ob.ah) - 37; y: 155 + 98 * Math.sin(ob.ah) - 37; width: 74; height: 74
            Blob { anchors.fill: parent; kind: Look.shape; color: w.acc; SlowSpin { turn: 360; period: 60000; running: w.live } } Num { anchors.centerIn: parent; text: w.hh; font.pixelSize: 34; color: w.ink } }
        Item { x: 155 + 135 * Math.cos(ob.am) - 20; y: 155 + 135 * Math.sin(ob.am) - 20; width: 40; height: 40
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 20; color: w.acc2 } Num { anchors.centerIn: parent; text: w.mm; font.pixelSize: 19; color: w.ink2 } }
        Column { anchors.centerIn: parent; spacing: -3; Num { anchors.horizontalCenter: parent.horizontalCenter; text: w.now.getDate(); font.pixelSize: 44 } T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.month(w.now.getMonth()); font.pixelSize: 14; color: w.fg2 } } } }
    // a tape of time that runs by under a needle
    Component { id: ruler; Item { implicitWidth: 520; implicitHeight: 172
        Canvas { id: rc; width: 520; height: 88; property int m: w.nowM; property color c1: w.fg; property color c2: w.dim; onMChanged: requestPaint(); onC1Changed: requestPaint(); onC2Changed: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); c.textAlign = "center"; c.lineCap = "round"
                for (let i = -70; i <= 70; i++) { const t = m + i; if (((t % 5) + 5) % 5) continue; const x = 260 + i * 4, big = ((t % 60) + 60) % 60 === 0, mid = ((t % 15) + 15) % 15 === 0
                    c.globalAlpha = Math.max(0, 1 - Math.pow(Math.abs(i) / 66, 3)); c.strokeStyle = w.rgb(big ? c1 : c2); c.lineWidth = big ? 5 : 3; c.beginPath(); c.moveTo(x, big ? 38 : mid ? 48 : 60); c.lineTo(x, 82); c.stroke()
 } } }
        Repeater { model: 3; Num { required property int index; readonly property int t: (Math.floor(w.nowM / 60) + index + (index === 2 ? -3 : 0)) * 60; readonly property int d: t - w.nowM; x: 260 + d * 4 - width / 2; y: 0; opacity: Math.max(0, 1 - Math.pow(Math.abs(d) / 66, 3)); text: (t / 60 + 24) % 24; font.pixelSize: 23 } }
        Rectangle { x: 257; y: 32; width: 6; height: 56; radius: Look.sq ? 0 : Look.rk * 3; color: w.acc }
        Row { anchors.horizontalCenter: parent.horizontalCenter; y: 92; spacing: 14
            Num { id: rt; text: w.hh + ":" + w.mm; font.pixelSize: 62; font.weight: Font.Black } T { anchors.baseline: rt.baseline; text: w.dateSay; font.pixelSize: 18; font.weight: Font.Medium; color: w.fg2 } } } }
    // small lamps
    readonly property var glyphs: ["01110100011000110001100011000101110", "00100011000010000100001000010001110", "01110100010000100010001000100011111", "11111000100010000010000011000101110", "00010001100101010010111110001000010",
        "11111100001111000001000011000101110", "00110010001000011110100011000101110", "11111000010001000100010000100001000", "01110100011000101110100011000101110", "01110100011000101111000010001001100"]
    Component { id: matrix; Item { implicitWidth: 443; implicitHeight: 160
        Canvas { width: 443; height: 122; readonly property string s: w.hh + w.mm; property color c0: w.track; property color c1: w.acc; property color c2: w.fg; onSChanged: requestPaint(); onC0Changed: requestPaint(); onC1Changed: requestPaint(); onC2Changed: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); const q = 17
                for (let d = 0; d < 4; d++) { const g = w.glyphs[Number(s[d])], x0 = (d * 6 + (d > 1 ? 2.2 : 0)) * q
                    for (let i = 0; i < 35; i++) { const on = g[i] === "1"; c.fillStyle = w.rgb(on ? (d < 2 ? c1 : c2) : c0); c.beginPath(); const r = on ? 7 : 3.2; if (Look.sq) c.rect(x0 + (i % 5) * q + 8 - r, Math.floor(i / 5) * q + 8 - r, 2 * r, 2 * r); else c.arc(x0 + (i % 5) * q + 8, Math.floor(i / 5) * q + 8, r, 0, 7); c.fill() } }
                c.fillStyle = w.rgb(c2); for (const y of [2, 4]) { c.beginPath(); c.arc(12.1 * q, y * q + 8, 6, 0, 7); c.fill() } } }
        T { y: 132; text: w.dateSay; font.pixelSize: 18; font.weight: Font.Medium; color: w.fg2 } } }
    Component { id: binary; Item { implicitWidth: 284; implicitHeight: 312
        Row { x: 4; spacing: 12
            Repeater { model: 4
                Column { id: bc; required property int index; readonly property int v: Number((w.hh + w.mm)[index]); spacing: 10
                    Repeater { model: 4; Item { id: bd; required property int index; readonly property int bit: 8 >> index; readonly property bool on: (bc.v & bit) > 0; width: 60; height: 56
                        Blob { anchors.centerIn: parent; width: bd.on ? 56 : 18; height: width; kind: bd.on ? (bc.index < 2 ? Look.shape : "circle") : "circle"; color: bd.on ? (bc.index < 2 ? w.acc : w.acc2) : w.track
                            Behavior on width { NumberAnimation { duration: Look.ms(450); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
                        Num { anchors.centerIn: parent; visible: bd.on; text: bd.bit; font.pixelSize: 20; color: bc.index < 2 ? w.ink : w.ink2 } } }
                    Num { width: 60; horizontalAlignment: Text.AlignHCenter; text: bc.v; font.pixelSize: 27; color: w.fg2 } } } } } }

    // ================= the date =================
    Component { id: leaf; Item { implicitWidth: 196; implicitHeight: 222
        Rectangle { y: 12; width: 196; height: 210; radius: Look.sq ? 0 : Look.rk * 32; color: w.light ? "#ffffff" : "#f3f0ea" }
        Rectangle { y: 12; width: 196; height: 62; topLeftRadius: Look.sq ? 0 : Look.rk * 32; topRightRadius: topLeftRadius; color: w.acc; T { anchors.centerIn: parent; text: Tr.month(w.now.getMonth()).toUpperCase(); font.pixelSize: 18; font.weight: Font.Black; font.letterSpacing: 2; color: w.ink } }
        Repeater { model: 2; Rectangle { required property int index; x: index ? 138 : 46; y: 0; width: 12; height: 34; radius: Look.sq ? 0 : Look.rk * 6; color: w.fg; border.width: 2; border.color: w.acc } }
        Num { anchors.horizontalCenter: parent.horizontalCenter; y: 66; text: w.now.getDate(); font.pixelSize: 108; font.weight: Font.Black; color: "#1c1b1a" }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 184; text: Tr.day(w.now.getDay()); font.pixelSize: 17; font.weight: Font.DemiBold; color: "#5b5852" } } }
    Component { id: dline; Item { implicitWidth: dl.implicitWidth + 8; implicitHeight: 112
        Row { id: dl; spacing: 16
            Num { id: dn; text: w.now.getDate(); font.pixelSize: 104; font.weight: Font.Black; color: w.acc; height: 112; verticalAlignment: Text.AlignVCenter }
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: -3; T { text: Tr.day(w.now.getDay()); font.pixelSize: 32; font.weight: Font.Bold; color: w.fg } T { text: Tr.month(w.now.getMonth()) + " " + w.now.getFullYear(); font.pixelSize: 19; color: w.fg2 } } } } }
    Component { id: darc; Item { implicitWidth: 196; implicitHeight: 196
        WavyArc { anchors.fill: parent; thick: 9; waves: 20; moving: false; value: w.now.getDate() / w.dim_; color: w.acc; track: w.track }
        Column { anchors.centerIn: parent; spacing: -8; T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.day(w.now.getDay()); font.pixelSize: 14; font.weight: Font.Medium; color: w.fg2 }
            Num { anchors.horizontalCenter: parent.horizontalCenter; text: w.now.getDate(); font.pixelSize: 66 } T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.month(w.now.getMonth()); font.pixelSize: 14; font.weight: Font.Medium; color: w.fg2 } } } }

    // ================= the week =================
    Component { id: wdots; Item { implicitWidth: 372; implicitHeight: 78
        Row { anchors.centerIn: parent; spacing: 8
            Repeater { model: 7; Item { id: q; required property int index; readonly property bool cur: index === w.wd; width: cur ? 68 : 42; height: 74
                Blob { anchors.horizontalCenter: parent.horizontalCenter; y: q.cur ? 0 : 12; width: q.cur ? 68 : 38; height: width; kind: q.cur ? Look.shape : "circle"; color: q.cur ? w.acc : q.index < w.wd ? w.a(w.acc, 0.45) : w.track; SlowSpin { turn: 360; period: 60000; running: w.live && q.cur } }
                T { visible: !q.cur; anchors.horizontalCenter: parent.horizontalCenter; y: 21; text: Tr.week(false)[q.index]; font.pixelSize: 13; font.weight: Font.DemiBold; color: w.fg }
                Column { visible: q.cur; anchors.horizontalCenter: parent.horizontalCenter; y: 8; spacing: -5; T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.week(false)[q.index]; font.pixelSize: 11; font.weight: Font.Bold; color: w.ink } Num { anchors.horizontalCenter: parent.horizontalCenter; text: w.now.getDate(); font.pixelSize: 29; color: w.ink } } } } } } }
    Component { id: wbars; Item { implicitWidth: 336; implicitHeight: 176
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Row { x: 20; y: 18; spacing: 14
            Repeater { model: 7; Column { id: q; required property int index; readonly property real part: index < w.wd ? 1 : index > w.wd ? 0 : Math.max(0.06, w.nowM / 1440); spacing: 6
                Rectangle { width: 30; height: 112; radius: Look.sq ? 0 : Look.rk * 15; color: w.track; clip: true
                    Rectangle { anchors.bottom: parent.bottom; width: 30; height: Math.max(q.part > 0 ? 30 : 0, 112 * q.part); radius: Look.sq ? 0 : Look.rk * 15; color: q.index === w.wd ? w.acc : w.a(w.acc, 0.5) } }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.week(false)[q.index]; font.pixelSize: 12; font.weight: q.index === w.wd ? Font.Bold : Font.Medium; color: q.index === w.wd ? w.acc : w.dim } } } } } }
    Component { id: wwide; Item { implicitWidth: 460; implicitHeight: 62; readonly property real part: (w.wd + w.nowM / 1440) / 7
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 31; color: w.soft }
        Rectangle { x: 6; y: 6; height: 50; width: 50 + (448 - 50) * parent.part; radius: Look.sq ? 0 : Look.rk * 25; color: w.acc
            Num { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: Math.round(parent.parent.part * 100) + "%"; visible: parent.width > 90; font.pixelSize: 18; color: w.ink } }
        Row { x: 6; Repeater { model: 7; T { required property int index; visible: index > w.wd + 0; x: 0; width: 64; height: 62; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter; text: Tr.week(false)[index]; font.pixelSize: 13; font.weight: Font.DemiBold; color: w.fg2 } } layoutDirection: Qt.LeftToRight; anchors.right: parent.right; anchors.rightMargin: 6 } } }

    // ================= the month =================
    Component { id: mplain; MonthWidget { implicitWidth: 330; implicitHeight: wantH; pal: w.pal; bg: 0; running: w.running } }
    Component { id: mdots; Item { implicitWidth: 292; implicitHeight: 74 + 38 * rows; readonly property int lead: (new Date(w.now.getFullYear(), w.now.getMonth(), 1).getDay() + 6) % 7; readonly property int rows: Math.ceil((lead + w.dim_) / 7)
        Row { x: 6; spacing: 10; T { text: Tr.month(w.now.getMonth()); font.pixelSize: 26; font.weight: Font.Bold; color: w.fg } Num { anchors.bottom: parent.bottom; anchors.bottomMargin: 3; text: w.now.getDate() + "/" + w.dim_; font.pixelSize: 15; color: w.dim } }
        Repeater { model: w.dim_; Blob { required property int index; readonly property int at: parent.lead + index; readonly property bool cur: index + 1 === w.now.getDate(); readonly property real s: cur ? 34 : index + 1 < w.now.getDate() ? 22 : 12
            x: 4 + (at % 7) * 41 + 19 - s / 2; y: 50 + Math.floor(at / 7) * 38 + 19 - s / 2; width: s; height: s; kind: cur ? Look.shape : "circle"; color: cur ? w.acc2 : index + 1 < w.now.getDate() ? w.acc : w.track } } } }
    Component { id: mring; Item { implicitWidth: 300; implicitHeight: 300
        Repeater { model: w.dim_; Item { id: q; required property int index; readonly property real an: index / w.dim_ * 2 * Math.PI; readonly property bool cur: index + 1 === w.now.getDate(); readonly property bool past: index + 1 < w.now.getDate()
            x: 150 + 130 * Math.sin(an); y: 150 - 130 * Math.cos(an)
            Rectangle { anchors.centerIn: parent; width: q.cur ? 38 : 9; height: q.cur ? 38 : 22; radius: Look.sq ? 0 : Look.rk * width / 2; rotation: q.an * 180 / Math.PI; color: q.cur ? w.acc2 : q.past ? w.acc : w.track }
            Num { visible: q.cur; anchors.centerIn: parent; text: q.index + 1; font.pixelSize: 17; color: w.ink2 } } }
        Column { anchors.centerIn: parent; spacing: -6; T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.day(w.now.getDay()); font.pixelSize: 16; color: w.fg2 } T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.month(w.now.getMonth()); font.pixelSize: 32; font.weight: Font.Bold; color: w.fg } Num { anchors.horizontalCenter: parent.horizontalCenter; text: w.now.getFullYear(); font.pixelSize: 18; color: w.dim } } } }

    // ================= the countdown =================
    readonly property var goal: { const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(conf.day || ""); if (m) return [new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])), conf.title || Tr.t("Your day")]; const h = Holi.next(now, false); return h ? [h[0], h[1]] : [now, ""] }
    readonly property int togo: Holi.days(now, goal[0])
    Component { id: cnum; Item { implicitWidth: Math.max(240, cr.implicitWidth); implicitHeight: 128
        Row { id: cr; spacing: 16; Num { text: Math.abs(w.togo); font.pixelSize: 112; font.weight: Font.Black; color: w.acc; height: 128; verticalAlignment: Text.AlignVCenter }
            Column { anchors.verticalCenter: parent.verticalCenter; T { text: w.togo === 1 ? Tr.t("day") : Tr.t("days"); font.pixelSize: 19; color: w.fg2 } T { width: Math.min(260, implicitWidth); elide: Text.ElideRight; text: w.goal[1]; font.pixelSize: 24; font.weight: Font.Bold; color: w.fg } } } } }
    Component { id: cbar; Item { implicitWidth: 360; implicitHeight: 104
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        T { x: 22; y: 18; width: 220; elide: Text.ElideRight; text: w.goal[1]; font.pixelSize: 18; font.weight: Font.Bold; color: w.fg } T { anchors.right: parent.right; anchors.rightMargin: 22; y: 21; text: Holi.inDays(w.togo); font.pixelSize: 14; color: w.fg2 }
        WavyLine { x: 20; y: 58; width: 320; height: 26; thick: 9; moving: false; handle: false; value: Math.max(0.03, Math.min(1, 1 - w.togo / (w.togo > 100 ? 365 : 60))); color: w.acc; track: w.track } } }

    // ================= the world clock =================
    component Zones: WorldWidget { visible: false; width: 1; height: 1; pal: w.pal; running: w.running; cities: w.conf.cities || "london,newyork,tokyo"
        function away(c) { return off[c] !== undefined ? off[c] + now.getTimezoneOffset() : 0 }
        function at(c) { const t = new Date(now.getTime() + away(c) * 60000); return t.getHours() * 60 + t.getMinutes() } }
    Component { id: wlist; Item { implicitWidth: 290; implicitHeight: 24 + 54 * Math.max(1, zn.list.length); Zones { id: zn }
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Column { x: 12; y: 12; Repeater { model: zn.list; Item { id: q; required property string modelData; readonly property int m: zn.at(modelData); readonly property bool day: m >= 420 && m < 1200; width: 266; height: 54
            Blob { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; kind: Look.shape; color: q.day ? w.acc : w.chip } MIcon { x: 15; anchors.verticalCenter: parent.verticalCenter; size: 21; width: 22; name: q.day ? "light_mode" : "bedtime"; glyph: ""; color: q.day ? w.ink : w.fg }
            Column { x: 58; anchors.verticalCenter: parent.verticalCenter; spacing: -2; T { text: zn.all[q.modelData][1]; font.pixelSize: 16; font.weight: Font.DemiBold; color: w.fg } T { readonly property real h: zn.away(q.modelData) / 60; text: h === 0 ? Tr.t("as here") : (h > 0 ? "+" : "−") + Math.abs(h) + " " + Tr.t("h"); font.pixelSize: 11; color: w.dim } }
            Num { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: w.hm(q.m); font.pixelSize: 25 } } } } } }
    Component { id: wlines; Item { implicitWidth: 400; implicitHeight: 22 + 62 * Math.max(1, zn.list.length); Zones { id: zn }
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Column { x: 20; y: 14; Repeater { model: zn.list; Item { id: q; required property string modelData; readonly property int m: zn.at(modelData); width: 360; height: 62
            T { text: zn.all[q.modelData][1]; font.pixelSize: 14; font.weight: Font.DemiBold; color: w.fg } Num { anchors.right: parent.right; text: w.hm(q.m); font.pixelSize: 16 }
            Rectangle { y: 26; width: 360; height: 18; radius: Look.sq ? 0 : Look.rk * 9; color: w.track; clip: true; Rectangle { x: 360 * 6.5 / 24; width: 360 * 13 / 24; height: 18; radius: Look.sq ? 0 : Look.rk * 9; color: w.a(w.acc, 0.55) } }
            Rectangle { x: 360 * q.m / 1440 - 4; y: 21; width: 8; height: 28; radius: Look.sq ? 0 : Look.rk * 4; color: w.acc2 } } } } } }

    // ================= Focus =================
    component Engine: FocusWidget { visible: false; width: 1; height: 1; pal: w.pal; guest: Look.editHost !== null; focusMin: w.conf.focus !== undefined ? w.conf.focus : 25 }
    Component { id: fring; Item { implicitWidth: 240; implicitHeight: 240; Engine { id: eng }
        WavyArc { anchors.fill: parent; thick: 13; waves: 20; moving: eng.going && w.live; value: Math.max(0.01, eng.frac); color: eng.mode === "focus" ? w.acc : w.acc2; track: w.track }
        Column { anchors.centerIn: parent; spacing: 4; T { anchors.horizontalCenter: parent.horizontalCenter; text: eng.mode === "focus" ? Tr.t("Focus") : Tr.t("Break"); font.pixelSize: 14; font.weight: Font.Medium; color: w.fg2 }
            Num { anchors.horizontalCenter: parent.horizontalCenter; text: eng.clock(eng.secs); font.pixelSize: 48 }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8; Btn { main: true; sign: eng.going ? "pause" : "play_arrow"; onHit: eng.going ? eng.pause() : eng.start() } Btn { sign: "restart_alt"; onHit: eng.reset() } } } } }
    Component { id: fbar; Item { implicitWidth: 390; implicitHeight: 92; Engine { id: eng }
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Btn { x: 18; y: 21; width: 50; height: 50; main: true; sign: eng.going ? "pause" : "play_arrow"; onHit: eng.going ? eng.pause() : eng.start() }
        Num { x: 84; y: 14; text: eng.clock(eng.secs); font.pixelSize: 31 } T { anchors.right: parent.right; anchors.rightMargin: 22; y: 24; text: eng.mode === "focus" ? Tr.t("Focus") : Tr.t("Break"); font.pixelSize: 14; color: w.fg2 }
        WavyLine { x: 82; y: 56; width: 288; height: 22; thick: 7; handle: false; moving: eng.going && w.live; value: 1 - eng.frac; color: eng.mode === "focus" ? w.acc : w.acc2; track: w.track } } }

    // ================= the greeting =================
    readonly property string hello: { const h = now.getHours(); return h < 5 ? Tr.t("Good night") : h < 12 ? Tr.t("Good morning") : h < 18 ? Tr.t("Good afternoon") : h < 23 ? Tr.t("Good evening") : Tr.t("Good night") }
    readonly property string who: { const n = Quickshell.env("USER") || String(Quickshell.env("HOME") || "").split("/").pop(); return n.charAt(0).toUpperCase() + n.slice(1) }
    Component { id: hbig; Item { implicitWidth: 640; implicitHeight: 138; readonly property bool middle: w.look === "middle"
        T { width: 640; horizontalAlignment: parent.middle ? Text.AlignHCenter : Text.AlignLeft; text: w.hello + ","; font.pixelSize: 40; font.weight: Font.Medium; color: w.fg2; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20 }
        T { y: 42; width: 640; horizontalAlignment: parent.middle ? Text.AlignHCenter : Text.AlignLeft; elide: Text.ElideRight; text: w.who; font.family: Fonts.title; font.pixelSize: 76; font.weight: Font.Black; color: w.fg } } }
    Component { id: hpill; Item { implicitWidth: hr.implicitWidth + 40; implicitHeight: 62
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 31; color: w.soft }
        Row { id: hr; x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 13; Rectangle { width: 42; height: 42; radius: Look.sq ? 0 : Look.rk * 21; color: w.acc; MIcon { anchors.centerIn: parent; size: 23; name: w.night ? "bedtime" : "light_mode"; glyph: ""; color: w.ink } }
            T { anchors.verticalCenter: parent.verticalCenter; text: w.hello + ", " + w.who; font.pixelSize: 19; font.weight: Font.DemiBold; color: w.fg } } } }

    // ================= the day =================
    readonly property real dayPart: nowM / 1440
    Component { id: dglass; Item { implicitWidth: 176; implicitHeight: 262
        Rectangle { id: gl; width: 176; height: 262; radius: Look.sq ? 0 : Look.rk * 54; color: w.soft }
        Canvas { id: glassC; anchors.fill: parent; property real ph: 0; property real p: 1 - w.dayPart; property color c1: w.acc; onPhChanged: requestPaint(); onPChanged: requestPaint(); onC1Changed: requestPaint()
            Timer { interval: 60; repeat: true; running: w.live; onTriggered: glassC.ph = (glassC.ph + 0.09) % (2 * Math.PI) }
            onPaint: { const c = getContext("2d"); c.reset(); const r = Look.sq ? 0 : Look.rk * 46; c.beginPath(); c.roundedRect(8, 8, width - 16, height - 16, r, r); c.clip()
                const y0 = 8 + (height - 16) * (1 - p); for (const l of [[0.4, 1.6, 7], [1, 0, 5]]) { c.globalAlpha = l[0]; c.fillStyle = w.rgb(c1); c.beginPath(); c.moveTo(0, height); for (let x = 0; x <= width; x += 6) c.lineTo(x, y0 + Math.sin(x / 26 + ph + l[1]) * l[2]); c.lineTo(width, height); c.closePath(); c.fill() } } }
        Column { anchors.centerIn: parent; spacing: -4; Num { id: dp; anchors.horizontalCenter: parent.horizontalCenter; text: Math.round((1 - w.dayPart) * 100) + "%"; font.pixelSize: 42; style: Text.Outline; styleColor: w.a(w.soft, 0.55) } T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("of today left"); font.pixelSize: 13; font.weight: Font.DemiBold; color: w.fg; style: Text.Outline; styleColor: w.a(w.soft, 0.55) } } } }
    Component { id: dayline; Item { implicitWidth: 446; implicitHeight: 104
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Row { x: 19; y: 20; spacing: 5; Repeater { model: 24; Rectangle { id: q; required property int index; readonly property int h: w.now.getHours(); width: 12; height: index === h ? 44 : 36; y: index === h ? 0 : 4; radius: Look.sq ? 0 : Look.rk * 6; color: index < h ? w.acc : index === h ? w.acc2 : w.track } } }
        Row { x: 19; y: 74; width: 408; Repeater { model: [0, 6, 12, 18]; Num { required property int modelData; width: 102; text: w.two(modelData); font.pixelSize: 13; font.weight: Font.Medium; color: w.dim } } } Num { anchors.right: parent.right; anchors.rightMargin: 20; y: 72; text: w.hh + ":" + w.mm; font.pixelSize: 15 } } }
    Component { id: dayring; Item { implicitWidth: 240; implicitHeight: 240
        Repeater { model: 48; Item { required property int index; readonly property real an: index / 48 * 2 * Math.PI; x: 120 + 104 * Math.sin(an + Math.PI); y: 120 - 104 * Math.cos(an + Math.PI); Rectangle { anchors.centerIn: parent; width: 7; height: index % 12 ? 18 : 26; radius: Look.sq ? 0 : Look.rk * 3.5; rotation: parent.an * 180 / Math.PI; color: index / 48 <= w.dayPart ? (index >= 12 && index < 40 ? w.acc : w.a(w.acc, 0.5)) : w.track } } }
        Column { anchors.centerIn: parent; spacing: 0; MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 34; name: w.night ? "bedtime" : "light_mode"; glyph: ""; color: w.acc2 } Num { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(w.dayPart * 100) + "%"; font.pixelSize: 36 } T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("of today"); font.pixelSize: 13; color: w.fg2 } } } }

    // ================= the year =================
    Component { id: ydots; Item { implicitWidth: 560; implicitHeight: 142
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Num { x: 20; y: 12; text: w.now.getFullYear(); font.pixelSize: 19 } T { anchors.right: parent.right; anchors.rightMargin: 20; y: 15; text: (w.yearDays - w.yearDay - 1) + " " + Tr.t("days left"); font.pixelSize: 13; color: w.fg2 }
        Canvas { x: 17; y: 46; width: 530; height: 82; property int d: w.yearDay; property color c0: w.track; property color c1: w.acc; property color c2: w.acc2; onDChanged: requestPaint(); onC0Changed: requestPaint(); onC1Changed: requestPaint(); onC2Changed: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); for (let i = 0; i < w.yearDays; i++) { const x = Math.floor(i / 7) * 9.95 + 5, y = (i % 7) * 11.4 + 5.7, r = i === d ? 5 : 3.4; c.fillStyle = w.rgb(i === d ? c2 : i < d ? c1 : c0); c.beginPath(); if (Look.sq) c.rect(x - r, y - r, 2 * r, 2 * r); else c.arc(x, y, r, 0, 7); c.fill() } } } } }
    Component { id: ymonths; Item { implicitWidth: 400; implicitHeight: 178
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Row { x: 20; y: 18; spacing: 8; Repeater { model: 12; Column { id: q; required property int index; readonly property int m: w.now.getMonth(); readonly property real part: index < m ? 1 : index > m ? 0 : w.now.getDate() / w.dim_; spacing: 6
            Rectangle { width: 22; height: 118; radius: Look.sq ? 0 : Look.rk * 11; color: w.track; Rectangle { anchors.bottom: parent.bottom; width: 22; height: q.part > 0 ? Math.max(22, 118 * q.part) : 0; radius: Look.sq ? 0 : Look.rk * 11; color: q.index === q.m ? w.acc2 : w.acc } }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.month(q.index).charAt(0).toUpperCase(); font.pixelSize: 11; font.weight: q.index === q.m ? Font.Bold : Font.Medium; color: q.index === q.m ? w.fg : w.dim } } } } } }
    Component { id: yring; Item { implicitWidth: 226; implicitHeight: 226
        WavyArc { anchors.fill: parent; thick: 13; waves: 20; moving: false; value: Math.max(0.01, w.yearPart); color: w.acc; track: w.track }
        Column { anchors.centerIn: parent; spacing: -4; Num { anchors.horizontalCenter: parent.horizontalCenter; text: Math.floor(w.yearPart * 100) + "%"; font.pixelSize: 52 } T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("of %1").replace("%1", w.now.getFullYear()); font.pixelSize: 16; color: w.fg2 } } } }
    Component { id: ybar; Item { implicitWidth: 420; implicitHeight: 100
        Num { text: w.now.getFullYear(); font.pixelSize: 44; font.weight: Font.Black } Num { anchors.right: parent.right; y: 14; text: (w.yearPart * 100).toFixed(1) + "%"; font.pixelSize: 26; color: w.acc }
        WavyLine { y: 64; width: 420; height: 30; thick: 11; moving: false; handle: false; value: w.yearPart; color: w.acc; track: w.track } } }

    // ================= the timer (the tools at the edge have the same one) =================
    readonly property bool tIdle: TimerSvc.rest <= 0
    readonly property string tSay: tIdle ? TimerSvc.clock(TimerSvc.total * 1000, true) : TimerSvc.clock(TimerSvc.rest, true)
    function tGo() { if (TimerSvc.runs) TimerSvc.pause(); else if (TimerSvc.paused) TimerSvc.go(); else TimerSvc.start(TimerSvc.total) }
    function tMore(d) { if (tIdle) TimerSvc.total = Math.max(60, Math.min(86400, TimerSvc.total + d)) }
    Component { id: tring; Item { implicitWidth: 240; implicitHeight: 240
        WavyArc { anchors.fill: parent; thick: 13; waves: 20; moving: TimerSvc.runs && w.live; value: w.tIdle ? 1 : Math.max(0.01, TimerSvc.rest / (TimerSvc.total * 1000)); color: w.acc; track: w.track }
        WheelHandler { onWheel: function(e) { w.tMore(e.angleDelta.y > 0 ? 60 : -60) } }
        Column { anchors.centerIn: parent; spacing: 8; Num { anchors.horizontalCenter: parent.horizontalCenter; text: w.tSay; font.pixelSize: w.tSay.length > 5 ? 38 : 50 }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 6; Btn { visible: w.tIdle; width: 34; height: 34; sign: "remove"; onHit: w.tMore(-60) } Btn { main: true; width: 46; height: 46; anchors.verticalCenter: parent.verticalCenter; sign: TimerSvc.runs ? "pause" : "play_arrow"; onHit: w.tGo() } Btn { visible: w.tIdle; width: 34; height: 34; anchors.verticalCenter: parent.verticalCenter; sign: "add"; onHit: w.tMore(60) } Btn { visible: !w.tIdle; width: 34; height: 34; anchors.verticalCenter: parent.verticalCenter; sign: "stop"; onHit: TimerSvc.stop() } } } } }
    Component { id: tpill; Item { implicitWidth: 300; implicitHeight: 72
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 36; color: w.soft }
        Btn { x: 10; y: 10; width: 52; height: 52; main: true; sign: TimerSvc.runs ? "pause" : "play_arrow"; onHit: w.tGo() }
        Num { x: 78; anchors.verticalCenter: parent.verticalCenter; text: w.tSay; font.pixelSize: 34 }
        Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 4; Btn { visible: w.tIdle; width: 34; height: 34; sign: "remove"; onHit: w.tMore(-60) } Btn { visible: w.tIdle; width: 34; height: 34; sign: "add"; onHit: w.tMore(60) } Btn { visible: !w.tIdle; width: 38; height: 38; sign: "stop"; onHit: TimerSvc.stop() } } } }
    Component { id: tbig; Item { implicitWidth: 420; implicitHeight: 150
        Num { width: 420; horizontalAlignment: Text.AlignHCenter; text: w.tSay; font.pixelSize: 128; font.weight: Font.Black; color: TimerSvc.runs ? w.acc : w.fg; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 40; height: 150; verticalAlignment: Text.AlignVCenter }
        WheelHandler { onWheel: function(e) { w.tMore(e.angleDelta.y > 0 ? 60 : -60) } } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); w.tGo() } } } }
}
