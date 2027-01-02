import Quickshell
import Quickshell.Io
import QtQuick

// Desktop widget "World clock" (V8.20): the time in up to four cities, each a small clock: light where it is day, dark where it
// is night (which cities: Settings > Desktop > Widgets)
Item {
    id: ww
    property var pal: null
    property real bg: 1
    property bool running: true
    property string cities: "london,newyork,tokyo"
    readonly property var all: ({ warsaw: ["Europe/Warsaw", Tr.t("Warsaw")], london: ["Europe/London", Tr.t("London")], berlin: ["Europe/Berlin", Tr.t("Berlin")], paris: ["Europe/Paris", Tr.t("Paris")],
        kyiv: ["Europe/Kyiv", Tr.t("Kyiv")], istanbul: ["Europe/Istanbul", Tr.t("Istanbul")], dubai: ["Asia/Dubai", Tr.t("Dubai")], delhi: ["Asia/Kolkata", Tr.t("Delhi")], singapore: ["Asia/Singapore", Tr.t("Singapore")],
        beijing: ["Asia/Shanghai", Tr.t("Beijing")], seoul: ["Asia/Seoul", Tr.t("Seoul")], tokyo: ["Asia/Tokyo", Tr.t("Tokyo")], sydney: ["Australia/Sydney", Tr.t("Sydney")],
        newyork: ["America/New_York", Tr.t("New York")], chicago: ["America/Chicago", Tr.t("Chicago")], losangeles: ["America/Los_Angeles", Tr.t("Los Angeles")], saopaulo: ["America/Sao_Paulo", Tr.t("Sao Paulo")] })
    readonly property var list: cities.split(",").filter(function(c) { return !!ww.all[c] }).slice(0, 4)
    readonly property real wantW: Math.max(1, list.length) * 112 + 24
    property var now: new Date()
    Timer { interval: 1000 * (60 - ww.now.getSeconds()) + 50; running: ww.running; repeat: true; onTriggered: ww.now = new Date() }
    onRunningChanged: if (running) now = new Date()
    // minutes from UTC in every city; read again every hour (summer time)
    property var off: ({})
    onListChanged: zones.restart()
    Timer { id: zones; interval: 60; running: true; onTriggered: if (!zP.running) zP.running = true; else restart() }
    Timer { interval: 3600000; running: ww.running; repeat: true; onTriggered: zones.restart() }
    Process { id: zP; command: ["bash", "-c", "for z in \"$@\"; do echo \"${z%%=*} $(TZ=${z#*=} date +%z)\"; done", "_"].concat(ww.list.map(function(c) { return c + "=" + ww.all[c][0] }))
        stdout: StdioCollector { onStreamFinished: { const o = {}; text.trim().split("\n").forEach(function(l) { const m = /^(\w+) ([+-])(\d\d)(\d\d)$/.exec(l); if (m) o[m[1]] = (m[2] === "-" ? -1 : 1) * (Number(m[3]) * 60 + Number(m[4])) }); ww.off = o } } }
    Card { anchors.fill: parent; k: ww.bg; pal: ww.pal }
    Row {
        x: 12; anchors.verticalCenter: parent.verticalCenter
        Repeater { model: ww.list
            delegate: Item {
                id: ct
                required property string modelData
                readonly property bool known: ww.off[modelData] !== undefined
                readonly property int away: known ? ww.off[modelData] + ww.now.getTimezoneOffset() : 0          // minutes from here
                readonly property var t: new Date(ww.now.getTime() + away * 60000)
                readonly property int h: t.getHours()
                readonly property int m: t.getMinutes()
                readonly property bool day: h >= 7 && h < 20
                width: 112; height: 158
                Item { id: face; anchors.horizontalCenter: parent.horizontalCenter; width: 84; height: 84
                    Blob { anchors.fill: parent; kind: Look.shape; color: ct.day ? (ww.pal ? ww.pal.primary : "white") : (ww.pal ? ww.pal.chip : "#333"); Behavior on color { ColorAnimation { duration: 900 } }
                        SlowSpin { turn: 360; period: 90000; running: ww.running && !Look.covered } }
                    readonly property color ink: ct.day ? (ww.pal ? ww.pal.inkOn : "black") : (ww.pal ? ww.pal.fg : "white")
                    Repeater { model: 2
                        delegate: Rectangle { required property int index; readonly property bool hr: index === 0
                            width: hr ? 6 : 4; height: hr ? 20 : 29; radius: Look.sq ? 0 : Look.rk * width / 2; color: face.ink; opacity: hr ? 1 : 0.7
                            x: face.width / 2 - width / 2; y: face.height / 2 - height + width / 2; transformOrigin: Item.Bottom
                            transform: Rotation { origin.x: width / 2; origin.y: height - width / 2; angle: hr ? (ct.h % 12) * 30 + ct.m / 2 : ct.m * 6; Behavior on angle { RotationAnimation { duration: 700; direction: RotationAnimation.Shortest; easing.type: Easing.OutBack } } } } }
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: Look.sq ? 0 : Look.rk * 4; color: face.ink }
                    MIcon { visible: !ct.day; anchors.horizontalCenter: parent.horizontalCenter; y: 11; size: 11; name: "bedtime"; glyph: String.fromCodePoint(0xF0594); color: face.ink; opacity: 0.55 } }
                Column { y: 92; width: parent.width; spacing: -1
                    T { anchors.horizontalCenter: parent.horizontalCenter; kind: "number"; text: ct.known ? (ct.h < 10 ? "0" : "") + ct.h + ":" + (ct.m < 10 ? "0" : "") + ct.m : "--:--"; font.pixelSize: 21; font.weight: Font.Bold; color: ww.pal ? ww.pal.fg : "white" }
                    T { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: ww.all[ct.modelData][1]; font.pixelSize: 12; font.weight: Font.DemiBold; color: ww.pal ? ww.pal.fg2 : "white" }
                    T { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 11; color: ww.pal ? ww.pal.fg3 : "gray"
                        text: !ct.known ? "" : (ct.away === 0 ? Tr.t("as here") : (ct.away > 0 ? "+" : "−") + (Math.abs(ct.away) % 60 ? (Math.abs(ct.away) / 60).toFixed(1) : Math.abs(ct.away) / 60) + " " + Tr.t("h")) } }
            } }
    }
}
