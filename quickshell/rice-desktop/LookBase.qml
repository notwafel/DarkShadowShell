import QtQuick

// V10: what every look of LooksTime, LooksMusic, LooksSys, LooksInfo and LooksFun.qml has: its colors, the time, and how big it is.
// `parts` is the list of what it can draw, by "widget-look".
Item {
    id: lb
    property string wid: ""
    property string look: ""
    property var pal: null
    property real bg: 1
    property bool running: true
    property var conf: ({})
    property var parts: ({})
    property var win: null                     // its window on the desktop (WidgetWindow.qml): the keyboard. None: a picture of it
    readonly property bool live: running && !Look.covered && !Look.editHost
    readonly property color fg: pal ? pal.fg : "#F6F5F4"
    readonly property color fg2: pal ? pal.fg2 : "#c8c8cc"
    readonly property color dim: pal ? pal.fg3 : "#8a8a8f"
    readonly property color acc: pal ? pal.primary : "#9ec9bd"
    readonly property color ink: pal ? pal.inkOn : "#10201c"
    readonly property color acc2: pal ? pal.tertiary : "#e8a28c"
    readonly property color ink2: pal ? pal.inkTertiary : "#3a1a12"
    readonly property color chip: pal ? pal.chip : Qt.rgba(1, 1, 1, 0.08)
    readonly property color track: pal ? pal.track : Qt.rgba(1, 1, 1, 0.13)
    readonly property color soft: pal ? pal.shapeFill : "#22262a"
    readonly property color warn: pal ? pal.warn : "#e06c75"
    readonly property color plate: pal ? pal.cardColor : "#1d1f23"
    readonly property bool light: pal ? pal.light : false
    property var now: new Date()
    readonly property int nowM: now.getHours() * 60 + now.getMinutes()
    readonly property bool night: { const h = now.getHours(); return h < 6 || h >= 18 }
    Timer { interval: Math.max(250, 60050 - lb.now.getSeconds() * 1000 - lb.now.getMilliseconds()); repeat: true; running: lb.running; onTriggered: lb.now = new Date() }
    onRunningChanged: if (running) now = new Date()
    function two(n) { return n < 10 ? "0" + n : "" + n }
    function a(c, k) { return Qt.rgba(c.r, c.g, c.b, k) }
    function rgb(c) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a + ")" }
    // "07:52 AM" -> minutes since midnight
    function mins(s) { const m = /^(\d+):(\d+)\s*(AM|PM)?/i.exec(s || ""); if (!m) return -1; let h = Number(m[1]); if (m[3]) { h = h % 12; if (m[3].toUpperCase() === "PM") h += 12 } return h * 60 + Number(m[2]) }
    function hm(v) { return v < 0 ? "--" : two(Math.floor(v / 60)) + ":" + two(v % 60) }
    readonly property real wantW: ld.item ? ld.item.implicitWidth : 300
    readonly property real wantH: ld.item ? ld.item.implicitHeight : 200
    Loader { id: ld; anchors.fill: parent; sourceComponent: lb.parts[lb.wid + "-" + lb.look] || null }
}
