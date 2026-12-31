import QtQuick

// V9.1.7: tells the bar that a big card in a window of its own (the launcher, the game hub) stands on it, and how wide it is
// right now: the Notch opens as wide as the card, so both are one shape. The bar reads it like the skin of its own cards (Joint.qml).
Item {
    id: po
    property var bar: null
    property bool on: false
    property real sx: 0                   // on the screen
    property real w: 0
    property real h: 0
    property var host: bar ? bar.pourHost : null
    readonly property real at: sx - (bar ? bar.gap : 0)
    width: w; height: h
    property real progress: Math.max(0, Math.min(1, h / 26))
    property var joint: null
    property var skin: []
    readonly property real k: joint ? joint.k : Look.sq ? 0 : progress * progress * (3 - 2 * progress)
    readonly property real reach: joint ? joint.open : bar && bar.notch ? k : 0
    readonly property real outL: joint ? joint.outL : host ? host.hr * (at <= host.hx ? 1 - k : 1) : 0
    readonly property real outR: joint ? joint.outR : host ? host.hr * (at + w >= host.hx + host.hw ? 1 - k : 1) : 0
    onOnChanged: tell()
    Component.onCompleted: tell()
    Component.onDestruction: if (bar && bar.pourer === po) bar.pourer = null
    function tell() { if (!bar) return; if (on) bar.pourer = po; else if (bar.pourer === po) bar.pourer = null }
}
