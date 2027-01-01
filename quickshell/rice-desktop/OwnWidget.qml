import QtQuick
import "Own.js" as Own

// V10: a widget of your own: its card and its pieces (OwnPiece.qml). OwnMaker.qml is where you make it.
Item {
    id: ow
    property var make: null                 // the design: an object, or the text of one
    property var pal: null
    property real bg: 1
    property bool running: true
    property bool bare: false               // the maker draws the pieces itself
    readonly property var d: Own.read(make)
    readonly property int natW: d.w || 320
    readonly property int natH: d.h || 200
    readonly property bool live: running && !Look.covered && !Look.editHost
    property var now: new Date()
    function has(l) { return d.el.some(function(e) { return (e.t === "data" || e.t === "ring" || e.t === "bar") && l.indexOf(e.v) >= 0 }) }
    readonly property bool secs: d.el.some(function(e) { return e.t === "time" && String(e.v).indexOf("ss") >= 0 })
    Timer { interval: ow.secs ? 1000 : Math.max(250, 60050 - ow.now.getSeconds() * 1000 - ow.now.getMilliseconds()); repeat: true; running: ow.running; onTriggered: ow.now = new Date() }
    onRunningChanged: if (running) now = new Date()
    StatsHold { on: ow.live && ow.has(["cpu", "ram", "gpu", "heat", "up"]); gpu: ow.has(["gpu"]) }
    Timer { interval: 900000; repeat: true; triggeredOnStart: true; running: ow.running && ow.has(["temp", "sky"]) && (BarSvc.wx === null || !BarSvc.shown); onTriggered: BarSvc.refreshWx() }
    readonly property real round: Look.sq ? 0 : Math.min(d.r || 0, Math.min(natW, natH) / 2)
    Card { visible: ow.d.bg === "card"; anchors.fill: parent; pal: ow.pal; k: ow.bg; radius: ow.round }
    Rectangle { visible: ["soft", "accent", "fade"].indexOf(ow.d.bg) >= 0; anchors.fill: parent; radius: ow.round; opacity: ow.bg
        color: !ow.pal ? "#22262a" : ow.d.bg === "accent" ? ow.pal.primary : ow.pal.shapeFill
        gradient: ow.d.bg === "fade" ? fadeG : null
        Gradient { id: fadeG; GradientStop { position: 0; color: ow.pal ? Qt.tint(ow.pal.shapeFill, Qt.alpha(ow.pal.primary, 0.45)) : "#445" } GradientStop { position: 0.7; color: ow.pal ? ow.pal.shapeFill : "#223" } GradientStop { position: 1; color: ow.pal ? ow.pal.shapeFill : "#223" } } }
    Repeater { model: ow.bare ? 0 : ow.d.el.length
        OwnPiece { required property int index; e: ow.d.el[index] || ({}); pal: ow.pal; live: ow.live; now: ow.now } }
}
