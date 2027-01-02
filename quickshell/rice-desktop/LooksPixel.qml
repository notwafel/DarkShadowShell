import QtQuick

// V10: clocks in the spirit of Material 3 on a phone: big soft shapes, thick rounded hands, and discs of numbers that turn past a pill
// (Looks.js has their names). They are drawn anew once a minute; the hands glide there.
LookBase {
    id: w
    parts: ({ "clock-bloom": bloom, "clock-quad": quad, "clock-pills": pills, "clock-watch": watch, "clock-duo": duo, "clock-tide": tide, "clock-arch": arch, "clock-dial": dial })
    readonly property string hh: two(now.getHours())
    readonly property string mm: two(now.getMinutes())
    readonly property string dateSay: now.toLocaleDateString(Tr.loc, "ddd d MMM")
    readonly property string daySay: now.toLocaleDateString(Tr.loc, "ddd")
    readonly property color accSoft: mix(soft, acc, light ? 0.16 : 0.2)
    function mix(x, y, k) { return Qt.rgba(x.r + (y.r - x.r) * k, x.g + (y.g - x.g) * k, x.b + (y.b - x.b) * k, 1) }
    component Num: T { kind: "number"; color: w.fg; font.weight: Font.Black }
    // the hands never run back: 59 -> 0 goes on forward
    property real minA: now.getMinutes() * 6
    property real hourA: (nowM % 720) / 2
    onNowChanged: { let m = now.getMinutes() * 6, h = (nowM % 720) / 2; while (m < minA - 1) m += 360; while (h < hourA - 1) h += 360; minA = m; hourA = h }
    component Hand: Item { id: hd; property real a: 0; property real len: 90; property real thick: 24; property color c: w.acc; property real back: 0
        rotation: a; Behavior on a { enabled: w.live; NumberAnimation { duration: Look.ms(700); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
        Rectangle { x: -hd.thick / 2; y: -hd.len; width: hd.thick; height: hd.len + hd.back + hd.thick / 2; radius: Look.sq ? 0 : Look.rk * width / 2; color: hd.c } }

    // ---- a flower for a face, two thick hands, the date in a drop
    Component { id: bloom; Item { implicitWidth: 300; implicitHeight: 300
        Blob { anchors.fill: parent; kind: "cookie12"; color: w.accSoft; SlowSpin { turn: 360; period: 240000; running: w.live } }
        Repeater { model: 12; Rectangle { required property int index; readonly property real r: index % 3 ? 3.5 : 6; x: 150 + 113 * Math.sin(index * Math.PI / 6) - r; y: 150 - 113 * Math.cos(index * Math.PI / 6) - r; width: 2 * r; height: 2 * r; radius: Look.sq ? 0 : Look.rk * r; color: w.a(w.acc, index % 3 ? 0.4 : 0.8) } }
        Item { x: 187; y: 126; width: 56; height: 48; Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 24; color: w.acc2 } Num { anchors.centerIn: parent; text: w.now.getDate(); font.pixelSize: 25; color: w.ink2 } }
        Hand { x: 150; y: 150; a: w.hourA; len: 62; thick: 32; c: w.acc }
        Hand { x: 150; y: 150; a: w.minA; len: 98; thick: 15; c: w.fg }
        Rectangle { x: 143; y: 143; width: 14; height: 14; radius: Look.sq ? 0 : Look.rk * 7; color: w.accSoft } } }

    // ---- every digit in a shape of its own
    Component { id: quad; Item { implicitWidth: 300; implicitHeight: 300
        Repeater { model: [["cookie", 0, 0], ["pill", 1, 0], ["clover", 0, 1], ["cookie4", 1, 1]]
            Item { id: qd; required property var modelData; required property int index; x: modelData[1] * 152; y: modelData[2] * 152; width: 148; height: 148
                readonly property string t: (w.hh + w.mm)[index]; readonly property color bc: [w.acc, w.accSoft, w.accSoft, w.acc2][index]
                onTChanged: if (w.live) hop.restart()
                SequentialAnimation { id: hop; NumberAnimation { target: qb; property: "scale"; to: 0.82; duration: Look.ms(140); easing.type: Easing.OutCubic } NumberAnimation { target: qb; property: "scale"; to: 1; duration: Look.ms(620); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
                Blob { id: qb; anchors.fill: parent; kind: qd.modelData[0]; rotation: qd.index === 1 ? -14 : 0; color: qd.bc; SlowSpin { turn: qd.index ? -360 : 360; period: 180000; running: w.live && (qd.index === 0 || qd.index === 2) } }
                Num { anchors.centerIn: parent; text: qd.t; font.pixelSize: 92; color: [w.ink, w.fg, w.fg, w.ink2][qd.index] } } } } }

    // ---- two tall pills that fill up with the hour and the day
    Component { id: pills; Item { implicitWidth: 300; implicitHeight: 290
        component Tall: Item { id: tl; property string t: ""; property real v: 0; property color c: w.acc; property color on: w.ink; property string say: ""; width: 142; height: 290
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 71; color: w.accSoft }
            Item { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 142 + 148 * tl.v; Behavior on height { NumberAnimation { duration: Look.ms(900); easing.type: Easing.OutCubic } }
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 71; color: tl.c } }
            Num { anchors.horizontalCenter: parent.horizontalCenter; y: 290 - 71 - height / 2 - 2; text: tl.t; font.pixelSize: 82; color: tl.on }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 24; text: tl.say; font.pixelSize: 17; font.weight: Font.Bold; color: tl.v > 0.72 ? tl.on : w.fg } }
        Tall { t: w.hh; v: w.nowM / 1440; say: w.daySay }
        Tall { x: 158; t: w.mm; v: w.now.getMinutes() / 59; c: w.acc2; on: w.ink2; say: w.now.getDate() + "" } } }

    // ---- a watch: four big numbers and hands with a slit
    Component { id: watch; Item { implicitWidth: 300; implicitHeight: 300
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 96; color: w.accSoft }
        Repeater { model: [["12", 0], ["3", 1], ["6", 2], ["9", 3]]; Num { required property var modelData; readonly property real g: modelData[1] * Math.PI / 2; x: 150 + 104 * Math.sin(g) - width / 2; y: 150 - 102 * Math.cos(g) - height / 2; text: modelData[0]; font.pixelSize: 62; color: w.a(w.acc, 0.62) } }
        Hand { x: 150; y: 150; a: w.hourA; len: 66; thick: 26; c: w.fg; back: 2 } Hand { x: 150; y: 150; a: w.minA; len: 112; thick: 26; c: w.acc; back: 2
            Rectangle { x: -3; y: -106; width: 6; height: 64; radius: 3; color: w.a(w.ink, 0.45) } }
        Rectangle { x: 142; y: 142; width: 16; height: 16; radius: Look.sq ? 0 : Look.rk * 8; color: w.acc2 } } }

    // ---- two lines of enormous numbers, one laid over the other, with the day beside them
    Component { id: duo; Item { implicitWidth: 330; implicitHeight: 330
        Num { id: d1; x: 0; y: -34; text: w.hh; font.pixelSize: 226; font.letterSpacing: -10; color: w.acc }
        Num { x: 0; y: 110; text: w.mm; font.pixelSize: 226; font.letterSpacing: -10; color: w.acc2; opacity: 0.94 }
        Rectangle { anchors.right: parent.right; y: 10; width: 46; height: dv.implicitWidth + 34; radius: Look.sq ? 0 : Look.rk * 23; color: w.accSoft; T { id: dv; anchors.centerIn: parent; rotation: 90; text: w.dateSay; font.pixelSize: 18; font.weight: Font.Bold; color: w.fg } } } }

    // ---- the hour as a wave that runs along
    Component { id: tide; Item { implicitWidth: 430; implicitHeight: 176
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 56; color: w.accSoft }
        Num { id: t1; x: 32; y: 10; text: w.hh + ":" + w.mm; font.pixelSize: 86; font.letterSpacing: -2; color: w.fg }
        Column { anchors.right: parent.right; anchors.rightMargin: 30; y: 36; spacing: 2; T { anchors.right: parent.right; text: w.now.toLocaleDateString(Tr.loc, "dddd"); font.pixelSize: 17; font.weight: Font.Bold; color: w.acc } T { anchors.right: parent.right; text: w.now.toLocaleDateString(Tr.loc, "d MMMM"); font.pixelSize: 15; color: w.fg2 } }
        WavyLine { x: 32; y: 124; width: 366; height: 28; color: w.acc; track: w.track; value: Math.max(0.02, w.now.getMinutes() / 60); thick: 8; moving: false } } }

    // ---- an arch with the sky of this hour in it
    Component { id: arch; Item { id: ar; implicitWidth: 250; implicitHeight: 330
        readonly property real dayT: Math.max(0, Math.min(1, (w.night ? (w.nowM >= 1080 ? w.nowM - 1080 : w.nowM + 360) : w.nowM - 360) / 720))
        Blob { anchors.fill: parent; kind: "arch"; corner: 0.18; visible: false }
        Rectangle { anchors.fill: parent; topLeftRadius: Look.sq ? 0 : Look.rk * 125; topRightRadius: topLeftRadius; bottomLeftRadius: Look.sq ? 0 : Look.rk * 44; bottomRightRadius: bottomLeftRadius; gradient: Gradient { GradientStop { position: 0; color: w.mix(w.accSoft, w.acc, w.night ? 0.06 : 0.34) } GradientStop { position: 0.62; color: w.accSoft } GradientStop { position: 1; color: w.accSoft } } }
        // the way of the sun (or the moon), and where it is
        Repeater { model: 13; Rectangle { required property int index; readonly property real g: Math.PI * (index + 0.5) / 13; x: 125 - 84 * Math.cos(g) - 2; y: 138 - 88 * Math.sin(g) - 2; width: 4; height: 4; radius: 2; color: w.a(w.fg, 0.3) } }
        Blob { readonly property real g: Math.PI * ar.dayT; x: 125 - 84 * Math.cos(g) - width / 2; y: 138 - 88 * Math.sin(g) - height / 2; width: 50; height: 50; kind: w.night ? "circle" : "sun"; color: w.night ? w.fg : w.acc2; SlowSpin { turn: 360; period: 80000; running: w.live && !w.night }
            Rectangle { visible: w.night; x: 13; y: 15; width: 11; height: 11; radius: 6; color: w.a(w.accSoft, 0.35) } Rectangle { visible: w.night; x: 29; y: 27; width: 7; height: 7; radius: 4; color: w.a(w.accSoft, 0.35) } }
        Num { anchors.horizontalCenter: parent.horizontalCenter; y: 116; text: w.hh; font.pixelSize: 104; lineHeight: 0.8; color: w.fg }
        Num { anchors.horizontalCenter: parent.horizontalCenter; y: 200; text: w.mm; font.pixelSize: 104; lineHeight: 0.8; color: w.acc } } }

    // ---- two discs of numbers that turn past a pill (a watch of glass)
    Component { id: dial; Item { implicitWidth: 320; implicitHeight: 320
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 160; color: w.accSoft }
        Rectangle { x: 150; y: 126; width: 166; height: 68; radius: Look.sq ? 0 : Look.rk * 34; color: w.a(w.acc, 0.2); border.width: 3; border.color: w.acc }
        component Ring_: Item { id: rg; property real a: 0; property int step: 5; property real rad: 128; property real px: 21; property color on: w.fg; property real hide: 22; x: 160; y: 160; rotation: -a; Behavior on a { enabled: w.live; NumberAnimation { duration: Look.ms(900); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            property int count: 12; property var say: function(i) { return i }
            Repeater { model: rg.count; Item { id: nn; required property int index; rotation: index * 360 / rg.count; Num { readonly property real off: Math.abs((((nn.index * 360 / rg.count - rg.a) % 360) + 540) % 360 - 180); opacity: off < rg.hide ? 0 : 1; x: rg.rad - width / 2; y: -height / 2; rotation: rg.a - nn.index * 360 / rg.count; text: rg.say(nn.index); font.pixelSize: rg.px; color: w.a(rg.on, 0.5) } } } }
        Repeater { model: 60; Item { required property int index; x: 160; y: 160; rotation: index * 6 - w.minA; Rectangle { x: 148; y: -1.5; width: parent.index % 5 ? 5 : 8; height: 3; radius: 1.5; color: w.a(w.fg, parent.index % 5 ? 0.2 : 0.5) } } }
        Item { anchors.fill: parent
            Ring_ { a: w.minA; rad: 124; px: 20; say: function(i) { return w.two(i * 5) } }
            Ring_ { a: w.hourA; rad: 74; px: 23; hide: 33; on: w.acc; say: function(i) { return i === 0 ? 12 : i } } }
        Rectangle { x: 153; y: 129; width: 160; height: 62; radius: Look.sq ? 0 : Look.rk * 31; color: w.acc }
        Num { x: 166; y: 160 - height / 2; text: w.hh; font.pixelSize: 42; color: w.ink } Num { x: 242; y: 160 - height / 2; text: w.mm; font.pixelSize: 42; color: w.ink }
        Rectangle { x: 228; y: 150; width: 5; height: 5; radius: 2.5; color: w.ink } Rectangle { x: 228; y: 165; width: 5; height: 5; radius: 2.5; color: w.ink }
        } }
}
