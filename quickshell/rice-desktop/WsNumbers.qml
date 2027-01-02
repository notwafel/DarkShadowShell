import QtQuick

// V8.30: the workspaces as numbers. The ones with windows are joined into one soft pill, however many there are side by side;
// your shape is the marker: it rolls to the number you open, and every number it rolls over lights up as it goes by.
// (The same file in Settings, for the preview.) u: the size, occ: which ones have windows.
Item {
    id: wn
    property int n: 5
    property int act: 0
    property var occ: []
    property int hover: -1
    property real u: 24
    property color acc: "#9ec9bd"
    property color ink: "#10201c"
    property color fg: "white"
    property color dim: "gray"
    property color cont: Qt.rgba(1, 1, 1, 0.13)
    property bool sq: false
    property real rk: 1          // how round its corners are (1: as drawn)
    property string shape: "cookie"
    property string family: "sans-serif"
    property int dur: 260
    property int ease: Easing.OutBack
    readonly property real cw: Math.round(u * 1.04)
    width: n * cw; height: u
    function full(i) { return i >= 0 && i < n && occ[i] === true }
    Repeater {
        model: wn.n
        delegate: Rectangle {
            required property int index
            readonly property bool on: wn.full(index)
            readonly property real big: wn.sq ? 0 : wn.rk * wn.u / 2
            readonly property real a: on && wn.full(index - 1) ? 0 : big
            readonly property real b: on && wn.full(index + 1) ? 0 : big
            // neighbours overlap by a hair, so no line shows between them; the color is solid for that
            x: index * wn.cw + (a > 0 ? 1 : 0); width: wn.cw - (a > 0 ? 1 : 0) - (b > 0 ? 1 : 0); height: wn.u
            color: wn.cont; opacity: on ? 1 : (wn.hover === index ? 0.5 : 0)
            topLeftRadius: on ? a : big; bottomLeftRadius: topLeftRadius; topRightRadius: on ? b : big; bottomRightRadius: topRightRadius
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on topLeftRadius { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Behavior on topRightRadius { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }
    }
    Blob {
        id: mk
        visible: wn.act >= 0 && wn.act < wn.n
        width: wn.u; height: wn.u; kind: wn.shape; color: wn.acc
        property real cx: (Math.max(0, wn.act) + 0.5) * wn.cw
        x: cx - width / 2
        // it rolls: as far round as it goes along
        rotation: cx / (wn.u / 2) * 57.3
        Behavior on cx { NumberAnimation { duration: Math.round(wn.dur * 1.5); easing.type: wn.ease; easing.overshoot: 1.1 } }
    }
    Repeater {
        model: wn.n
        delegate: Text {
            required property int index
            // how much of the marker is on it
            readonly property real p: Math.max(0, 1 - Math.abs((index + 0.5) * wn.cw - mk.cx) / (wn.cw * 0.62))
            readonly property color c: wn.full(index) ? wn.fg : wn.dim
            x: index * wn.cw; width: wn.cw; height: wn.u; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: String(index + 1); font.family: wn.family; font.pixelSize: Math.max(5, Math.round(wn.u * 0.58)); font.weight: Font.Bold
            color: Qt.rgba(c.r + (wn.ink.r - c.r) * p, c.g + (wn.ink.g - c.g) * p, c.b + (wn.ink.b - c.b) * p, 1)
            opacity: wn.full(index) || p > 0.3 ? 1 : 0.62; scale: 1 + 0.12 * p + (wn.hover === index ? 0.1 : 0)
        }
    }
}
