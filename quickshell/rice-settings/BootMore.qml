import QtQuick
import QtQuick.Shapes

// The other boot animations in Settings: night, aurora, bloom, morph, galaxy and drops, drawn as bin/rice-boot draws them for Plymouth.
// They take their time, their colors and the letters of the password from BootMini.qml.
Item {
    id: s
    property var b: null
    readonly property string style: b.style
    readonly property real u: b.u
    readonly property real t: b.t
    readonly property real mx: width / 2
    readonly property real my: height / 2 - 60 * u
    readonly property color deep: Qt.hsla(M3.hue, M3.sat * 0.6, 0.3, 1)
    readonly property color dark: Qt.hsla(M3.hue, M3.sat * 0.35, 0.055, 1)
    readonly property bool sky: style === "night" || style === "aurora"
    // how far the start is: the same as the row of dots under it
    readonly property real far: Math.min(1, (t * 0.14) % 1.25)
    function mix(p, q, k) { return Qt.rgba(p.r + (q.r - p.r) * k, p.g + (q.g - p.g) * k, p.b + (q.b - p.b) * k, 1) }
    function part(v) { return v - Math.floor(v) }

    component Dot: Rectangle { property real cx: 0; property real cy: 0; property real d: 10; width: d * s.u; height: width; radius: width / 2; x: s.mx + cx * s.u - width / 2; y: s.my + cy * s.u - height / 2; color: s.b.main }
    component Pearl: Dot { gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(s.b.pale, 1.05) } GradientStop { position: 1; color: Qt.darker(s.b.pale, 1.7) } } }
    // soft light
    component Light: Shape { id: li; property real cx: 0; property real cy: 0; property real d: 500; property real k: 0.4; property color tone: s.b.main
        x: s.mx + cx * s.u; y: s.my + cy * s.u; opacity: k; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: -1
            fillGradient: RadialGradient { centerX: 0; centerY: 0; focalX: 0; focalY: 0; centerRadius: Math.max(1, li.d * s.u / 2)
                GradientStop { position: 0; color: li.tone } GradientStop { position: 0.25; color: Qt.alpha(li.tone, 0.53) } GradientStop { position: 0.5; color: Qt.alpha(li.tone, 0.22) } GradientStop { position: 0.75; color: Qt.alpha(li.tone, 0.05) } GradientStop { position: 1; color: Qt.alpha(li.tone, 0) } }
            PathAngleArc { centerX: 0; centerY: 0; radiusX: li.d * s.u / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 } } }

    Rectangle { anchors.fill: parent; visible: s.sky; gradient: Gradient { GradientStop { position: 0; color: s.dark } GradientStop { position: 1; color: s.mix(s.dark, s.deep, 0.26) } } }
    Loader { anchors.fill: parent; active: s.sky; sourceComponent: Component { Item {
        Repeater { model: 46; Rectangle { required property int index; width: Math.max(1, (index % 5 === 0 ? 8 : 5) * s.u); height: width; radius: width / 2; color: s.b.main
            x: s.width * s.part(0.13 + index * 0.618034); y: s.height * 0.7 * s.part(0.31 + index * 0.7548777); opacity: 0.34 + 0.3 * Math.sin(s.t * (0.7 + (index % 7) * 0.2) + index * 1.7) } }
    } } }

    // ---------- the moon behind the mountains ----------
    Loader { anchors.fill: parent; active: s.style === "night"; sourceComponent: Component { Item {
        readonly property real up: 0.3 + 0.7 * s.far
        Light { cx: 230; cy: 390 - 560 * parent.up; d: 620; k: 0.28 }
        Pearl { id: mo; cx: 230; cy: 390 - 560 * parent.up; d: 200
            Repeater { model: [[84, 88, 26], [150, 74, 14], [160, 142, 30], [98, 168, 16], [62, 134, 10], [126, 120, 9]]
                Rectangle { required property var modelData; readonly property real z0: mo.width / 240; width: modelData[2] * 2 * z0; height: width; radius: width / 2; x: modelData[0] * z0 - width / 2; y: modelData[1] * z0 - height / 2; color: s.dark; opacity: 0.13 } } }
        Rectangle { readonly property real p: s.part((s.t + 3) / 6.5) * 6.5; visible: p < 0.9; width: 170 * s.u; height: Math.max(1, 3 * s.u); radius: height / 2; rotation: 26.5; antialiasing: true
            x: s.mx + (-470 + p * 460) * s.u - width / 2; y: s.my + (-340 + p * 230) * s.u; opacity: Math.sin(p * 3.49)
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: s.b.pale } } }
        Hill { n: 0; high: 520; tone: 0.78 }
        Hill { n: 1; high: 400; tone: 0.46 }
        Hill { n: 2; high: 270; tone: 0.13 }
    } } }

    // ---------- northern lights ----------
    Loader { anchors.fill: parent; active: s.style === "aurora"; sourceComponent: Component { Item {
        Repeater { model: 6
            Item { id: cu; required property int index
                width: 640 * s.u; height: 507 * s.u; x: s.width * (0.5 + (index - 2.5) / 6.2) + 90 * s.u * Math.sin(s.t * 0.31 + index * 1.9) - width / 2
                y: s.height / 2 + (-110 + 46 * Math.sin(index * 2.3) + 26 * Math.sin(s.t * 0.43 + index)) * s.u - height / 2
                opacity: 0.68 + 0.32 * Math.sin(s.t * 0.55 + index * 2.2)
                readonly property color tone: Qt.hsla((M3.hue + [0, 0.12, 0.85][index % 3]) % 1, Math.max(0.62, M3.sat), 0.7, 1)
                Repeater { model: 40
                    Rectangle { required property int index
                        readonly property real v: (index + 0.5) / 40
                        readonly property real ray: 0.62 + 0.2 * Math.sin(v * 41 + cu.index * 2) + 0.12 * Math.sin(v * 97 + cu.index)
                        readonly property real low: 0.8 + 0.068 * Math.sin(v * 6.1 + cu.index * 1.9) + 0.024 * Math.sin(v * 14 + cu.index)
                        x: index * cu.width / 40; width: cu.width / 40 + 0.6; height: cu.height * (0.52 + 0.2 * Math.sin(v * 9 + cu.index * 3)); y: cu.height * (low + 0.04) - height
                        opacity: Math.pow(Math.sin(Math.PI * v), 1.4) * ray
                        gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(cu.tone, 0) } GradientStop { position: 0.5; color: Qt.alpha(cu.tone, 0.16) } GradientStop { position: 0.9; color: Qt.alpha(cu.tone, 0.9) } GradientStop { position: 1; color: Qt.alpha(cu.tone, 0) } } } } } }
        Hill { n: 1; high: 300; tone: 0.46 }
        Hill { n: 2; high: 210; tone: 0.13 }
    } } }
    component Hill: Shape { id: hi; property int n: 0; property real high: 300; property real tone: 0.4
        width: s.width; height: high * s.u; y: s.height - height; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: -1; fillColor: s.mix(s.dark, s.deep, hi.tone); PathPolyline { path: {
            const f = [1.15, 1.9, 2.7][hi.n], r = [0.36, 0.3, 0.22][hi.n], o = [Qt.point(0, hi.height)], m = 220
            for (let i = 0; i <= m; i++) {
                const v = i / m * Math.PI * 2 * f + hi.n * 2.1, a = Math.abs
                const pk = 0.5 * (1 - a(Math.sin(v * 0.5 + 0.6))) + 0.3 * (1 - a(Math.sin(v * 1.27 + 1.9))) + 0.2 * (0.5 + 0.5 * Math.sin(v * 0.61))
                const sm = 0.5 * a(Math.sin(v * 3.1 + 0.4)) + 0.3 * a(Math.sin(v * 7.3)) + 0.2 * a(Math.sin(v * 15.7 + 1))
                o.push(Qt.point(hi.width * i / m, hi.height * (0.96 - (1 - r * 0.4) * pk - r * 0.32 * sm)))
            }
            o.push(Qt.point(hi.width, hi.height)); o.push(Qt.point(0, hi.height)); return o } } } }
    // every letter of the password is a star
    Repeater { model: s.sky ? Math.min(12, s.b.typed) : 0
        Item { required property int index; x: s.mx + (-330 + index * 60) * s.u; y: s.my + (-190 - 90 * Math.sin(index * 0.571) + 34 * Math.sin(index * 2.4)) * s.u
            Rectangle { width: 46 * s.u; height: Math.max(1, 3 * s.u); radius: height / 2; x: -width / 2; y: -height / 2; color: s.b.pale } Rectangle { height: 46 * s.u; width: Math.max(1, 3 * s.u); radius: width / 2; x: -width / 2; y: -height / 2; color: s.b.pale }
            Rectangle { width: 10 * s.u; height: width; radius: width / 2; x: -width / 2; y: -height / 2; color: s.b.pale } } }

    // ---------- the flower ----------
    Loader { anchors.fill: parent; active: s.style === "bloom"; sourceComponent: Component { Item {
        readonly property real open: 0.45 + 0.55 * s.far
        Light { d: 600; k: 0.27 }
        Repeater { model: 14; Dot { required property int index; readonly property real q: s.part(s.t * (0.09 + (index % 5) * 0.012) + index * 0.2142); d: 13; cx: -430 + index * 66 + 34 * Math.sin(s.t * 0.8 + index); cy: 390 - 760 * q; opacity: 0.5 * Math.sin(q * Math.PI) } }
        Repeater { model: 16
            Shape { id: pe; required property int index
                readonly property bool outer: index < 8
                readonly property real a: (index % 8 + (outer ? 0 : 0.5)) * 45
                readonly property real lo: (outer ? 92 : 68) * 1.124 * s.u
                readonly property real wi: (outer ? 58 : 42) * 1.124 * s.u
                readonly property real d: (outer ? 146 : 84) * (0.92 + 0.08 * Math.sin(s.t * 1.5 - (index % 8) * 0.785)) * (0.55 + 0.45 * parent.open) * s.u
                x: s.mx + d * Math.cos(a * Math.PI / 180); y: s.my + d * Math.sin(a * Math.PI / 180); rotation: a; transformOrigin: Item.TopLeft; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeWidth: -1
                    fillGradient: LinearGradient { x1: -pe.lo; x2: pe.lo; y1: 0; y2: 0
                        GradientStop { position: 0; color: Qt.alpha(pe.outer ? s.mix(s.deep, s.b.main, 0.6) : s.b.main, pe.outer ? 0.27 : 0.43) } GradientStop { position: 1; color: Qt.alpha(pe.outer ? s.mix(s.deep, s.b.main, 0.6) : s.b.main, pe.outer ? 0.78 : 0.94) } }
                    PathPolyline { path: { const o = []; for (let i = 0; i <= 40; i++) { const h = i / 40 * Math.PI * 2, m = Math.cos(h); o.push(Qt.point(pe.lo * m, pe.wi * Math.sin(h) * (0.72 + 0.28 * m))) } return o } } } } }
        Blob { width: 102 * s.u; height: width; x: s.mx - width / 2; y: s.my - height / 2; kind: "cookie"; color: s.b.main }
        Repeater { model: Math.min(12, s.b.typed); Pearl { required property int index; d: 26; cx: 318 * Math.cos(s.t * 0.5 + index * 0.5236); cy: 318 * Math.sin(s.t * 0.5 + index * 0.5236) } }
    } } }

    // ---------- one shape after the other ----------
    Loader { anchors.fill: parent; active: s.style === "morph"; sourceComponent: Component { Item {
        Dot { d: 540; color: s.mix(s.dark, s.deep, 0.5); opacity: 0.28 + 0.22 * Math.sin(s.t * 1.9) }
        Dot { d: 400; color: s.mix(s.dark, s.deep, 0.62) }
        Shape { x: s.mx; y: s.my; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: -1; fillColor: s.b.main; PathPolyline { path: {
                const ks = [[9, 0.075], [4, 0.13], [6, 0.12], [2, 0.17], [5, 0.11]], w = s.part(s.t / 4), v = w * 5, n = Math.floor(v), p = ks[n % 5], q = ks[(n + 1) % 5]
                let k = Math.max(0, Math.min(1, (v - n - 0.42) / 0.58)); k = k > 0 ? 1 - Math.pow(1 - k, 3) * (1 + 3 * k) : 0
                const r = 2 * Math.PI * (n + k) / 5 + 0.25 * Math.sin(2 * Math.PI * w), o = []
                for (let i = 0; i <= 120; i++) { const a = i / 120 * Math.PI * 2, l = 100 * s.u * (1 + p[1] * (1 - k) * Math.cos(p[0] * (a - r)) + q[1] * k * Math.cos(q[0] * (a - r))); o.push(Qt.point(l * Math.cos(a), l * Math.sin(a))) }
                return o } } } }
        Repeater { model: Math.min(12, s.b.typed); Pearl { required property int index; readonly property real a: index * 0.5236 - 1.5708 + s.t * 0.3; d: 26; cx: 248 * Math.cos(a); cy: 248 * Math.sin(a) } }
    } } }

    // ---------- two arms of stars ----------
    Loader { anchors.fill: parent; active: s.style === "galaxy"; sourceComponent: Component { Item {
        readonly property real ct: Math.cos(-0.36)
        readonly property real st: Math.sin(-0.36)
        id: gx
        Light { d: 520; k: 0.3 }
        Light { d: 190; k: 0.92; tone: s.b.pale }
        Dot { d: 26; color: s.b.pale }
        Repeater { model: 150
            Dot { required property int index
                readonly property real k: Math.floor(index / 2) / 75
                readonly property real a: -k * 4.6 + (index % 2) * Math.PI + (0.1 + 0.16 * k) * Math.sin(index * 7.3) + s.t * 0.42
                readonly property real r: 60 + 370 * k + 16 * Math.sin(index * 12.9)
                d: Math.max(1 / s.u, index % 11 === 0 ? 15 : index % 3 === 0 ? 9 : 6); cx: r * (Math.cos(a) * gx.ct - Math.sin(a) * 0.5 * gx.st); cy: r * (Math.cos(a) * gx.st + Math.sin(a) * 0.5 * gx.ct)
                color: index % 11 === 0 ? s.b.pale : s.b.main; opacity: (0.95 - 0.55 * k) * (0.74 + 0.26 * Math.sin(s.t * 2 + index)) } }
        Repeater { model: Math.min(12, s.b.typed); Pearl { required property int index; readonly property real a: s.t * 0.6 + index * 0.5236; d: 28; cx: 470 * (Math.cos(a) * gx.ct - Math.sin(a) * 0.5 * gx.st); cy: 470 * (Math.cos(a) * gx.st + Math.sin(a) * 0.5 * gx.ct) } }
    } } }

    // ---------- drops on water ----------
    Loader { anchors.fill: parent; active: s.style === "drops"; sourceComponent: Component { Item {
        component Ring: Rectangle { property real cx: 0; property real cy: 0; property real v: 0                // 0-1: from the drop to gone
            readonly property real k: 1 - (1 - v) * (1 - v)
            visible: v > 0 && v < 1; width: (90 + 620 * k) * s.u; height: width; radius: width / 2; x: s.width / 2 + cx * s.u - width / 2; y: s.height / 2 + cy * s.u - height / 2
            color: "transparent"; border.color: s.b.main; border.width: Math.max(1, (8 - 4 * k) * s.u); antialiasing: true; opacity: 0.9 * (1 - v); transform: Scale { origin.x: width / 2; origin.y: height / 2; yScale: 0.32 } }
        Repeater { model: [[0, 60, 0.4], [-300, 150, 1.5], [290, -10, 2.35]]
            Item { id: dp; required property var modelData
                readonly property real p: s.t < modelData[2] ? -1 : s.part((s.t - modelData[2]) / 3.2) * 3.2
                Shape { visible: dp.p >= 0 && dp.p < 0.62; x: s.width / 2 + dp.modelData[0] * s.u; y: s.height / 2 + (dp.modelData[1] - 640 * (1 - Math.pow(dp.p / 0.62, 2))) * s.u; opacity: Math.min(1, dp.p * 5); preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeWidth: -1; fillColor: s.b.pale; startX: 0; startY: -26 * s.u; PathCubic { x: 0; y: 24 * s.u; control1X: 5 * s.u; control1Y: -8 * s.u; control2X: 30 * s.u; control2Y: 24 * s.u } PathCubic { x: 0; y: -26 * s.u; control1X: -30 * s.u; control1Y: 24 * s.u; control2X: -5 * s.u; control2Y: -8 * s.u } } }
                Ring { cx: dp.modelData[0]; cy: dp.modelData[1]; v: (dp.p - 0.62) / 2.3 }
                Ring { cx: dp.modelData[0]; cy: dp.modelData[1]; v: (dp.p - 0.98) / 2.3 } } }
        // a letter of the password: one more
        Repeater { model: Math.min(12, s.b.typed); Ring { id: lr; required property int index; property real born: 0; Component.onCompleted: born = s.t; cx: -300 + ((index + 1) * 137) % 600; cy: 120 - ((index + 1) * 61) % 190; v: (s.t - born) / 2.3 } }
    } } }
}
