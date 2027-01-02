import QtQuick
import QtQuick.Shapes

// V8.10: the Weather card of the bar: now and the next hours, the next days on one scale of temperatures, and the way of the
// sun over the day with the moon beside it (rice-weather json; the moon is worked out here).
Item {
    id: we
    property var bp: null
    readonly property var wx: bp ? bp.wx : null
    property var now: new Date()
    Timer { interval: 60000; running: true; repeat: true; onTriggered: we.now = new Date() }
    readonly property var ph: [today.implicitHeight, days.implicitHeight, sky.implicitHeight]
    implicitHeight: ph[bp ? bp.tab : 0] || 240
    // "07:52 AM" -> minutes since midnight
    function mins(s) { const m = /^(\d+):(\d+)\s*(AM|PM)?/i.exec(s || ""); if (!m) return -1; let h = Number(m[1]); if (m[3]) { h = h % 12; if (m[3].toUpperCase() === "PM") h += 12 } return h * 60 + Number(m[2]) }
    function hm(v) { return v < 0 ? "--" : (v < 600 ? "0" : "") + Math.floor(v / 60) + ":" + (v % 60 < 10 ? "0" : "") + v % 60 }
    readonly property int rise: wx ? mins(wx.sunrise) : -1
    readonly property int down: wx ? mins(wx.sunset) : -1
    readonly property int nowM: now.getHours() * 60 + now.getMinutes()
    readonly property bool night: rise >= 0 && down >= 0 ? nowM < rise || nowM > down : now.getHours() < 6 || now.getHours() >= 19

    CardPage {
        id: today
        bp: we.bp; nth: 0
        implicitHeight: 126 + 50 + (hrs.list.length > 0 ? 98 : 0); height: implicitHeight
        Item {
            width: parent.width; height: 118
            Blob { id: wb; width: 112; height: 112; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; kind: Look.shape; color: we.bp.cont
                SlowSpin { turn: 360; period: 46000; running: we.bp.open } }
            WxIcon { id: wi; anchors.centerIn: wb; size: 54; cond: we.wx ? we.wx.cond : ""; night: we.night; color: we.bp.inkCont
                // it breathes a little
                SequentialAnimation on scale { running: we.bp.open && today.on; loops: Animation.Infinite
                    NumberAnimation { to: 1.08; duration: 2200; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 2200; easing.type: Easing.InOutSine } } }
            Column {
                x: 4; anchors.verticalCenter: parent.verticalCenter; spacing: -2
                Row { spacing: 4
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 14; name: "location_on"; glyph: ""; color: we.bp.acc }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: we.wx ? we.wx.place : Tr.t("Looking outside..."); color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium } }
                Row { spacing: 2
                    Text { text: we.wx ? String(we.wx.temp) : "--"; color: we.bp.fg; font.family: Fonts.numbers; font.pixelSize: 58; font.weight: Font.Bold }
                    Text { y: 11; text: "°" + (we.wx ? we.wx.unit : ""); color: we.bp.acc; font.family: Fonts.numbers; font.pixelSize: 21; font.weight: Font.DemiBold } }
                Text { width: 210; elide: Text.ElideRight; text: we.wx ? Tr.wx(we.wx.cond) + "  ·  " + Tr.t("Feels") + " " + we.wx.feels + "°" : ""; color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 12 }
            }
        }
        Row {
            y: 126; spacing: 8
            Repeater {
                model: 4
                delegate: Rectangle {
                    required property int index
                    readonly property var md: we.wx ? [["arrow_upward", we.wx.hi + "°"], ["arrow_downward", we.wx.lo + "°"], ["humidity_percentage", we.wx.hum + "%"], ["air", we.wx.wind + (we.wx.unit === "F" ? " mph" : " km/h")]][index]
                                                    : [["arrow_upward", "--"], ["arrow_downward", "--"], ["humidity_percentage", "--"], ["air", "--"]][index]
                    width: (today.width - 24) / 4; height: 36; radius: Look.sq ? 0 : Look.rk * 18; color: we.bp.chip
                    Row { anchors.centerIn: parent; spacing: 3
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 14; name: md[0]; glyph: ""; color: we.bp.acc }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: md[1]; color: we.bp.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium } }
                }
            }
        }
        Row {
            id: hrs
            y: 172; spacing: 8
            readonly property var list: we.wx && we.wx.hours ? we.wx.hours.slice(0, 5) : []
            Repeater {
                model: hrs.list
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: (today.width - 8 * Math.max(0, hrs.list.length - 1)) / Math.max(1, hrs.list.length); height: 98; radius: Look.sq ? 0 : Look.rk * Math.min(width / 2, 28)
                    color: index === 0 ? we.bp.cont : we.bp.chip
                    Column { anchors.centerIn: parent; spacing: 2
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: (modelData.h < 10 ? "0" : "") + modelData.h; color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.Medium }
                        WxIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 22; cond: modelData.c; night: modelData.h < 6 || modelData.h >= 19; color: we.bp.acc }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t + "°"; color: we.bp.fg; font.family: Fonts.numbers; font.pixelSize: 15; font.weight: Font.Bold }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: (modelData.rain || 0) >= 20; text: modelData.rain + "%"; color: we.bp.acc; font.family: Fonts.main; font.pixelSize: 10 } }
                }
            }
        }
    }
    CardPage {
        id: days
        bp: we.bp; nth: 1
        readonly property var list: we.wx && we.wx.days ? we.wx.days : []
        readonly property real lo: { let v = 99; for (const d of list) v = Math.min(v, d.lo); return v }
        readonly property real hi: { let v = -99; for (const d of list) v = Math.max(v, d.hi); return v }
        implicitHeight: Math.max(1, list.length) * 74 - 8; height: implicitHeight
        Text { visible: days.list.length === 0; anchors.centerIn: parent; text: Tr.t("No forecast yet"); color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 13 }
        Repeater {
            model: days.list
            delegate: Rectangle {
                id: dr
                required property var modelData
                required property int index
                readonly property date d: { const p = String(modelData.d).split("-"); return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])) }
                y: index * 74; width: days.width; height: 66; radius: Look.sq ? 0 : Look.rk * 24; color: index === 0 ? we.bp.cont : we.bp.chip
                WxIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 28; cond: modelData.c; color: we.bp.acc }
                Column { x: 58; anchors.verticalCenter: parent.verticalCenter; width: 104
                    Text { width: parent.width; elide: Text.ElideRight; text: dr.index === 0 ? Tr.t("Today") : (dr.index === 1 ? Tr.t("Tomorrow") : Tr.day(dr.d.getDay())); color: we.bp.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { width: parent.width; elide: Text.ElideRight; text: Tr.wx(modelData.c); color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
                // from the coldest to the warmest of all the days
                Text { id: lo; x: 166; width: 30; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: modelData.lo + "°"; color: we.bp.dim; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold }
                Text { id: hi; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; width: 28; text: modelData.hi + "°"; color: we.bp.fg; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Bold }
                Rectangle { id: tr; anchors.left: lo.right; anchors.leftMargin: 9; anchors.right: hi.left; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; height: 8; radius: Look.sq ? 0 : Look.rk * 4; color: Look.veil(0.09)
                    readonly property real sp: Math.max(1, days.hi - days.lo)
                    Rectangle { height: parent.height; radius: parent.radius; color: we.bp.acc; x: parent.width * (modelData.lo - days.lo) / tr.sp * grow
                        property real grow: days.on ? 1 : 0
                        Behavior on grow { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                        width: Math.max(8, parent.width * (modelData.hi - modelData.lo) / tr.sp * grow) } }
            }
        }
    }
    CardPage {
        id: sky
        bp: we.bp; nth: 2
        implicitHeight: 148 + 8 + 84; height: implicitHeight
        Rectangle {
            width: parent.width; height: 148; radius: Look.sq ? 0 : Look.rk * 28; color: we.bp.chip; clip: true
            readonly property real p: we.rise >= 0 && we.down > we.rise ? (we.nowM - we.rise) / (we.down - we.rise) : -1
            property real run: sky.on ? 1 : 0
            Behavior on run { NumberAnimation { duration: 1100; easing.type: Easing.OutCubic } }
            id: arc
            readonly property real bx: 40
            readonly property real bw: width - 80
            readonly property real base: 106
            readonly property real peak: 80
            function py(u) { return base - peak * Math.sin(Math.PI * Math.max(0, Math.min(1, u))) }
            function line(a, b) { const o = []; for (let i = 0; i <= 40; i++) { const u = a + (b - a) * i / 40; o.push(Qt.point(bx + bw * u, py(u))) } return o }
            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: Look.veil(0.13); strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathPolyline { path: arc.line(0, 1) } }
                ShapePath { strokeColor: arc.p > 0 ? we.bp.acc : "transparent"; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathPolyline { path: arc.line(0, Math.max(0.001, Math.min(1, arc.p) * arc.run)) } }
            }
            Rectangle { x: 20; width: parent.width - 40; y: arc.base; height: 1; color: Look.veil(0.12) }
            Blob { visible: arc.p >= 0 && arc.p <= 1; width: 28; height: 28; kind: "verysunny"; color: "#ffd27a"
                readonly property real u: Math.max(0, Math.min(1, arc.p)) * arc.run
                x: arc.bx + arc.bw * u - 14; y: arc.py(u) - 14
                SlowSpin { turn: 360; period: 20000; running: sky.on && we.bp.open } }
            Column { anchors.horizontalCenter: parent.horizontalCenter; y: 62; visible: we.rise >= 0
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: { const v = Math.max(0, we.down - we.rise); return Math.floor(v / 60) + " h " + v % 60 + " min" } color: we.bp.fg; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.Bold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("of daylight"); color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
            Text { x: 20; y: 116; text: we.hm(we.rise); color: we.bp.fg; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold }
            Text { anchors.right: parent.right; anchors.rightMargin: 20; y: 116; text: we.hm(we.down); color: we.bp.fg; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold }
        }
        Row {
            y: 156; spacing: 8
            Rectangle {
                width: (sky.width - 16) * 0.44; height: 84; radius: Look.sq ? 0 : Look.rk * 26; color: we.bp.cont
                // days since a new moon (6 January 2000), in a month of 29.53 days
                id: mb
                readonly property real age: { const d = (we.now.getTime() - Date.UTC(2000, 0, 6, 18, 14)) / 86400000; return ((d % 29.530588) + 29.530588) % 29.530588 }
                readonly property real ph: age / 29.530588
                Canvas { id: mc; x: 14; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 46
                    readonly property real ph: mb.ph
                    onPhChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset(); const r = 22, x = 23, y = 23
                        c.fillStyle = Look.veil(0.12); c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill()
                        // the lit side: a half circle and the edge of the shadow, an ellipse
                        const wax = ph < 0.5, k = Math.cos(ph * 2 * Math.PI)
                        c.fillStyle = "#f1ead6"; c.beginPath()
                        for (let i = 0; i <= 40; i++) { const a = -Math.PI / 2 + Math.PI * i / 40; c.lineTo(x + (wax ? 1 : -1) * r * Math.cos(a), y + r * Math.sin(a)) }
                        for (let i = 40; i >= 0; i--) { const a = -Math.PI / 2 + Math.PI * i / 40; c.lineTo(x + (wax ? 1 : -1) * k * r * Math.cos(a), y + r * Math.sin(a)) }
                        c.closePath(); c.fill()
                    } }
                Column { x: 70; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 78
                    Text { text: Math.round((1 - Math.cos(mb.ph * 2 * Math.PI)) * 50) + "%"; color: we.bp.fg; font.family: Fonts.numbers; font.pixelSize: 17; font.weight: Font.Bold }
                    Text { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; lineHeight: 0.92
                        text: Tr.t(mb.ph < 0.03 || mb.ph > 0.97 ? "New moon" : mb.ph < 0.22 ? "Waxing crescent" : mb.ph < 0.28 ? "First quarter" : mb.ph < 0.47 ? "Waxing moon" : mb.ph < 0.53 ? "Full moon" : mb.ph < 0.72 ? "Waning moon" : mb.ph < 0.78 ? "Last quarter" : "Waning crescent")
                        color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
            }
            Repeater {
                model: 2
                delegate: Rectangle {
                    required property int index
                    readonly property var md: index === 0 ? ["compress", Tr.t("Pressure"), we.wx && we.wx.press ? String(we.wx.press) : "--", "hPa"] : ["light_mode", "UV", we.wx && we.wx.uv !== undefined ? String(we.wx.uv) : "--", ""]
                    width: (sky.width - 16) * 0.28; height: 84; radius: Look.sq ? 0 : Look.rk * 26; color: we.bp.chip
                    MIcon { x: 14; y: 13; size: 17; name: md[0]; glyph: ""; color: we.bp.acc }
                    Text { x: 36; y: 13; text: md[1]; color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                    Row { x: 14; y: 42; spacing: 3
                        Text { id: big; text: md[2]; color: we.bp.fg; font.family: Fonts.numbers; font.pixelSize: 20; font.weight: Font.Bold }
                        Text { anchors.baseline: big.baseline; text: md[3]; color: we.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
                }
            }
        }
    }
}
