import Quickshell
import Quickshell.Io
import QtQuick

// Desktop widget "Weather" (REIMAGINED: Sky and the Weather pills in one). On top the tilted pill with the sky and
// the temperature; under it pills with what it is like and where, the wind, the air, and the day (high, low, how it
// feels). °C or °F as in Settings > Language & region (rice-weather json, every half hour).
Item {
    id: sk
    property var pal: null
    property real bg: 1
    property bool running: true
    property var w: null
    property bool failed: false
    property var now: new Date()
    readonly property bool night: now.getHours() >= 19 || now.getHours() < 6
    readonly property color fg: pal ? pal.fg : "#F6F5F4"
    readonly property color fg2: pal ? pal.fg2 : "#c8c8cc"
    readonly property color acc: pal ? pal.primary : "#9ec9bd"
    readonly property color pill: pal ? (bg > 0.02 ? pal.shapeFill : pal.chip) : "#22262a"
    readonly property real u: width / 260

    Process {
        id: fetch
        command: [Quickshell.env("HOME") + "/.local/bin/rice-weather", "json"]
        stdout: StdioCollector { onStreamFinished: {
            let j = null
            try { j = JSON.parse(text.trim().split("\n").pop()) } catch (e) { }
            if (j && j.temp !== undefined) { sk.w = j; sk.failed = false } else sk.failed = true
        } }
    }
    Timer { interval: 1800000; running: sk.running; repeat: true; triggeredOnStart: true
        onTriggered: { sk.now = new Date(); if (!fetch.running) fetch.running = true } }

    // ---- now
    Item {
        id: hero
        width: parent.width; height: 188 * sk.u
        Rectangle {
            anchors.centerIn: parent
            width: 212 * sk.u; height: 124 * sk.u
            radius: Look.sq ? 0 : Look.rk * height / 2
            rotation: -30
            color: sk.pal ? (sk.bg > 0.02 ? sk.pal.shapeFill : "transparent") : "#22262a"
            border.width: sk.pal ? sk.pal.edgeWidth : 0; border.color: sk.pal ? sk.pal.edge : "transparent"
        }
        WxIcon { x: 58 * sk.u; y: 82 * sk.u; size: 62 * sk.u; cond: sk.w ? sk.w.cond : ""; night: sk.night; color: sk.acc }
        T { kind: "number"; x: 126 * sk.u; y: 44 * sk.u; text: (sk.w ? sk.w.temp : "--") + "°"
            font.pixelSize: Math.round(46 * sk.u); font.weight: Font.DemiBold; color: sk.fg }
    }

    // ---- the rest, in pills that come in one after another
    component Pill: Rectangle {
        id: pl
        property int n: 0
        property real grow: 0
        height: 44 * sk.u; radius: Look.sq ? 0 : Look.rk * height / 2
        color: sk.pill
        border.width: sk.pal ? sk.pal.edgeWidth : 0; border.color: sk.pal ? sk.pal.edge : "transparent"
        opacity: grow
        transform: Translate { x: (1 - pl.grow) * -24 }
        Component.onCompleted: inT.start()
        Timer { id: inT; interval: 70 * pl.n; onTriggered: pl.grow = 1 }
        Behavior on grow { NumberAnimation { duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.decel } }
    }
    component Bit: Row {
        property string icon: ""
        property int g: 0
        property string text: ""
        anchors.centerIn: parent; spacing: 6 * sk.u
        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17 * sk.u; name: parent.icon; glyph: String.fromCodePoint(parent.g); color: sk.acc }
        T { anchors.verticalCenter: parent.verticalCenter; kind: "number"; font.pixelSize: Math.round(14 * sk.u); font.weight: Font.DemiBold; color: sk.fg; text: parent.text }
    }
    Column {
        y: 194 * sk.u
        spacing: 6 * sk.u
        Pill {
            n: 0; width: sk.width
            T { anchors.centerIn: parent; width: parent.width - 36 * sk.u; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                text: sk.w ? Tr.wx(sk.w.cond) + (sk.w.place ? " · " + sk.w.place : "") : (sk.failed ? Tr.t("No weather data") : Tr.t("Looking outside..."))
                font.pixelSize: Math.round(14 * sk.u); font.weight: Font.DemiBold; color: sk.fg }
        }
        Row {
            spacing: 6 * sk.u
            Pill { n: 1; width: (sk.width - 6 * sk.u) / 2
                Bit { icon: "air"; g: 0xF059D; text: sk.w ? sk.w.wind + (sk.w.unit === "F" ? " mph" : " km/h") : "--" } }
            Pill { n: 2; width: (sk.width - 6 * sk.u) / 2
                Bit { icon: "humidity_percentage"; g: 0xF058E; text: sk.w ? sk.w.hum + "%" : "--" } }
        }
        Pill {
            n: 3; width: sk.width
            T { anchors.centerIn: parent; kind: "number"; font.pixelSize: Math.round(13 * sk.u); font.weight: Font.DemiBold; color: sk.fg2
                text: sk.w ? "↑ " + sk.w.hi + "°   ↓ " + sk.w.lo + "°   " + Tr.t("Feels") + " " + sk.w.feels + "°" : "--" }
        }
    }
}
