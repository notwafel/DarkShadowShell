import Quickshell
import QtQuick

// V10: the first page of the clock's card: the time on a tile in your color, the weather of today and of the next days beside it, and
// under them the next holiday. Everything in it opens the card that knows more.
CardPage {
    id: td
    property var ca: null                      // CardCalendar.qml
    readonly property var wx: BarSvc.wx
    readonly property var now: clock.now
    property bool h12: false
    Trigger { path: Quickshell.env("HOME") + "/.config/rice/region.json"; every: 10000; onContent: function(t) { td.h12 = /"clock": *"12"/.test(t) } }
    QtObject { id: clock; property var now: new Date() }
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: td.on && !!td.bp && td.bp.open; onTriggered: clock.now = new Date() }
    readonly property bool night: now.getHours() < 6 || now.getHours() >= 19
    readonly property string hello: { const h = now.getHours(); return h < 5 ? Tr.t("Good night") : h < 12 ? Tr.t("Good morning") : h < 18 ? Tr.t("Good afternoon") : h < 23 ? Tr.t("Good evening") : Tr.t("Good night") }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    readonly property var sk: Look.sk && Look.sk.glass ? Look.sk : null
    readonly property color tile: sk ? sk.tile : bp ? bp.cont : "#333"
    readonly property color inkTile: sk ? sk.inkTile : bp ? bp.inkCont : "#fff"
    implicitHeight: 262 + 10 + 54; height: implicitHeight

    Rectangle {
        id: hero
        width: Math.round(parent.width * 0.36); height: 262; radius: Look.sq ? 0 : Look.rk * 24
        color: Qt.alpha(td.tile, td.sk ? 0.88 : 1)
        Blob { anchors.centerIn: parent; anchors.verticalCenterOffset: 4; width: 156; height: 156; kind: "verysunny"; color: Qt.alpha(td.inkTile, 0.08)
            SlowSpin { turn: 360; period: 60000; running: td.on && td.bp.open } }
        Column { x: 18; y: 14; spacing: 0
            Text { text: Tr.day(td.now.getDay()); color: td.inkTile; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.Bold }
            Text { text: td.now.getDate() + " " + Tr.month(td.now.getMonth(), true); color: td.inkTile; opacity: 0.72; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium } }
        Column { anchors.centerIn: parent; anchors.verticalCenterOffset: 6; spacing: -12
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: td.h12 ? String((td.now.getHours() + 11) % 12 + 1) : td.two(td.now.getHours()); color: td.inkTile; font.family: Fonts.numbers; font.pixelSize: 54; font.weight: Font.Bold }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: td.two(td.now.getMinutes()); color: td.inkTile; opacity: 0.5; font.family: Fonts.numbers; font.pixelSize: 54; font.weight: Font.Bold }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 194; text: td.two(td.now.getSeconds()); color: td.inkTile; opacity: 0.7; font.family: Fonts.numbers; font.pixelSize: 16; font.weight: Font.DemiBold }
        Text { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 15; width: Math.min(implicitWidth, parent.width - 20); elide: Text.ElideRight; text: td.hello; color: td.inkTile; opacity: 0.85; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
    }
    Rectangle {
        id: wea
        x: hero.width + 10; width: parent.width - x; height: 262; radius: Look.sq ? 0 : Look.rk * 24; color: wm.containsMouse ? td.bp.cont : td.bp.chip
        Behavior on color { ColorAnimation { duration: 160 } }
        MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); const p = td.bp.pop; p.toggle("weather", p.ax) } }
        Item { x: 14; y: 12; width: parent.width - 28; height: 52
            Blob { width: 50; height: 50; kind: Look.shape; color: td.bp.acc }
            WxIcon { x: 12; y: 12; size: 26; cond: td.wx ? td.wx.cond : ""; night: td.night; color: td.bp.ink }
            Column { x: 62; anchors.verticalCenter: parent.verticalCenter; spacing: -1; width: parent.width - 62
                Text { text: td.wx ? td.wx.temp + "°" : "--"; color: td.bp.fg; font.family: Fonts.numbers; font.pixelSize: 23; font.weight: Font.Bold }
                Text { width: parent.width; elide: Text.ElideRight; text: td.wx ? Tr.wx(td.wx.cond) + "  ·  " + td.wx.hi + "° / " + td.wx.lo + "°" : Tr.t("Looking outside..."); color: td.bp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium } }
            Text { anchors.right: parent.right; y: 4; width: 130; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: td.wx ? td.wx.place : ""; color: td.bp.fg; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.DemiBold } }
        Row { x: 16; y: 74; spacing: 15
            Repeater {
                model: td.wx ? [["thermostat", Tr.t("Feels") + " " + td.wx.feels + "°"], ["humidity_percentage", td.wx.hum + "%"], ["air", td.wx.wind + (td.wx.unit === "F" ? " mph" : " km/h")], ["light_mode", "UV " + (td.wx.uv || 0)]] : []
                delegate: Row { required property var modelData; spacing: 4
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 14; name: modelData[0]; glyph: ""; color: td.bp.acc }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: td.bp.fg; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.DemiBold } }
            }
        }
        Row {
            id: hrs
            x: 10; y: 104; width: parent.width - 20
            readonly property var list: td.wx && td.wx.hours ? td.wx.hours.slice(0, 8) : []
            Repeater { model: hrs.list
                delegate: Column { required property var modelData; required property int index; width: hrs.width / Math.max(1, hrs.list.length); spacing: 3
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: index === 0 ? Tr.t("Now") : td.two(modelData.h); color: td.bp.dim; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.Medium }
                    WxIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 21; cond: modelData.c; night: modelData.h < 6 || modelData.h >= 19; color: td.bp.fg }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t + "°"; color: td.bp.fg; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Bold } } }
        }
        Rectangle { x: 16; y: 178; width: parent.width - 32; height: 1; color: td.bp.fg; opacity: 0.1; visible: dys.list.length > 0 }
        Row {
            id: dys
            x: 10; y: 190; width: parent.width - 20
            readonly property var list: td.wx && td.wx.days ? td.wx.days.slice(0, 5) : []
            Repeater { model: dys.list
                delegate: Row { required property var modelData; required property int index; width: dys.width / Math.max(1, dys.list.length); spacing: 6; leftPadding: 6
                    readonly property date d: { const p = String(modelData.d).split("-"); return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])) }
                    WxIcon { anchors.verticalCenter: parent.verticalCenter; size: 24; cond: modelData.c; color: td.bp.acc }
                    Column { anchors.verticalCenter: parent.verticalCenter
                        Text { text: index === 0 ? Tr.t("Today") : Tr.day(d.getDay()).slice(0, 3); color: td.bp.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Bold }
                        Text { text: modelData.hi + "° " + modelData.lo + "°"; color: td.bp.dim; font.family: Fonts.numbers; font.pixelSize: 12; font.weight: Font.Medium } } } }
        }
    }
    // what comes next
    Rectangle {
        id: nx
        readonly property var h: { if (!td.ca) return null; const t = new Date(td.ca.now.getFullYear(), td.ca.now.getMonth(), td.ca.now.getDate()); return td.ca.holidays(t.getFullYear()).concat(td.ca.holidays(t.getFullYear() + 1)).filter(function(x) { return x[0] >= t }).sort(function(a, b) { return a[0] - b[0] })[0] || null }
        readonly property int away: h ? Math.round((h[0] - new Date(td.ca.now.getFullYear(), td.ca.now.getMonth(), td.ca.now.getDate())) / 86400000) : 0
        y: 272; width: parent.width; height: 54; radius: Look.sq ? 0 : Look.rk * 20; color: td.bp.chip
        MIcon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 20; name: "event_upcoming"; glyph: ""; color: td.bp.fg }
        Column { x: 52; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 250
            Text { width: parent.width; elide: Text.ElideRight; text: nx.h ? nx.h[1] : ""; color: td.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Bold }
            Text { width: parent.width; elide: Text.ElideRight; text: nx.h ? (nx.away === 0 ? Tr.t("Today") : nx.away === 1 ? Tr.t("Tomorrow") : Tr.day(nx.h[0].getDay()) + ", " + nx.h[0].getDate() + " " + Tr.month(nx.h[0].getMonth(), true)) : ""; color: td.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
        Row { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            Repeater { model: [["timer", Tr.t("Timer"), true], ["calendar_month", "", false]]
                delegate: Rectangle { id: nb; required property var modelData; width: nr.implicitWidth + 28; height: 36; radius: Look.sq ? 0 : Look.rk * (nbm.pressed ? 11 : 18); color: modelData[2] ? td.bp.acc : nbm.containsMouse ? td.bp.cont : Qt.alpha(td.bp.fg, 0.08)
                    Behavior on radius { NumberAnimation { duration: 180 } } Behavior on color { ColorAnimation { duration: 140 } }
                    Row { id: nr; anchors.centerIn: parent; spacing: 7
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: nb.modelData[0]; glyph: ""; color: nb.modelData[2] ? td.bp.ink : td.bp.fg }
                        Text { visible: text !== ""; anchors.verticalCenter: parent.verticalCenter; text: nb.modelData[1]; color: td.bp.ink; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
                    MouseArea { id: nbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { Sfx.play("click"); if (nb.modelData[2]) { td.bp.pop.close(); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-tools", "open", "timer"]) } else td.bp.setTab(1) } } } } }
    }
}
