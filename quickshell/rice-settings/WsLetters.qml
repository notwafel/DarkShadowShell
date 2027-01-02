import QtQuick

// V8.30: the workspaces as letters on small flaps, like the board of a train station: the one you open turns over to your color,
// the ones on the way flip once as you pass, one after another. (The same file in Settings, for the preview.)
// V9.1.7: real flaps: the upper half falls over the lower one and brings the new side with it, so a letter is always there (before,
// the whole tile turned and was gone for a moment, edge on).
Item {
    id: wl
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
    property string family: "sans-serif"
    property int dur: 260
    property int ease: Easing.OutBack
    readonly property real cw: Math.round(u * 1.1)
    // a tile without windows: the same, only quieter. Solid: the flaps lie on top of each other
    readonly property color solid: Qt.rgba(cont.r, cont.g, cont.b, 1)
    readonly property color low: Qt.rgba(cont.r * 0.62, cont.g * 0.62, cont.b * 0.62, 1)
    width: n * cw; height: u
    property int was: act
    signal passed(int from, int to)
    onActChanged: { const f = was; was = act; passed(f, act) }

    // one half of a tile, on one of its two sides
    component Half: Item {
        id: hf
        property bool up: true
        property bool lit: false                 // your color
        property bool full: false
        property bool hot: false
        property string ch: "A"
        width: Math.round(wl.u * 0.98); height: Math.round(wl.u / 2)
        y: up ? 0 : Math.round(wl.u / 2)
        clip: true
        Rectangle {
            width: parent.width; height: wl.u; y: hf.up ? 0 : -Math.round(wl.u / 2)
            radius: wl.sq ? 0 : wl.rk * wl.u * 0.3
            color: hf.lit ? wl.acc : (hf.full || hf.hot ? wl.solid : wl.low)
            Text { anchors.centerIn: parent; text: hf.ch; font.family: wl.family; font.pixelSize: Math.max(5, Math.round(wl.u * 0.6)); font.weight: Font.Bold
                color: hf.lit ? wl.ink : (hf.full || hf.hot ? wl.fg : wl.dim) }
        }
    }
    Repeater {
        model: wl.n
        delegate: Item {
            id: fl
            required property int index
            readonly property bool on: wl.act === index
            readonly property bool full: wl.occ[index] === true
            readonly property bool hot: wl.hover === index
            readonly property string ch: String.fromCharCode(65 + index)
            width: Math.round(wl.u * 0.98); height: wl.u
            x: index * wl.cw + (wl.cw - width) / 2
            // half turns: even = the letter's own side, odd = your color
            property real turn: on ? 1 : 0
            Component.onCompleted: turn = on ? 1 : 0
            NumberAnimation { id: ta; target: fl; property: "turn"; duration: Math.round(wl.dur * 1.5); easing.type: Easing.InOutSine }
            SequentialAnimation { id: wait; property int ms: 0; PauseAnimation { duration: wait.ms } ScriptAction { script: ta.restart() } }
            Connections {
                target: wl
                function onPassed(from, to) {
                    const lo = Math.min(from, to), hi = Math.max(from, to)
                    if (fl.index < lo || fl.index > hi) return
                    const now = Math.round(fl.turn), side = Math.abs(now) % 2, want = fl.index === to ? 1 : 0
                    ta.stop(); wait.stop()
                    ta.to = side === want ? now + 2 : now + 1
                    wait.ms = Math.abs(fl.index - from) * Math.round(wl.dur * 0.16)
                    wait.start()
                }
            }
            readonly property int was: Math.floor(turn + 0.0001)
            readonly property real f: Math.max(0, turn - was)                     // 0 .. 1 of this half turn
            readonly property bool a: Math.abs(was) % 2 === 1                     // lit before it
            readonly property bool b: f > 0.0001 ? !a : a                         // and after
            // what lies there: the new side above, the old one below; the flap in between falls
            Half { up: true; lit: fl.b; full: fl.full; hot: fl.hot; ch: fl.ch }
            Half { up: false; lit: fl.a; full: fl.full; hot: fl.hot; ch: fl.ch }
            Half {
                visible: fl.f > 0.0001 && fl.f < 0.5
                up: true; lit: fl.a; full: fl.full; hot: fl.hot; ch: fl.ch
                transform: Scale { origin.y: Math.round(wl.u / 2); yScale: Math.cos(fl.f * Math.PI) }
                Rectangle { anchors.fill: parent; color: "black"; opacity: 0.45 * fl.f }
            }
            Half {
                visible: fl.f >= 0.5
                up: false; lit: fl.b; full: fl.full; hot: fl.hot; ch: fl.ch
                transform: Scale { origin.y: 0; yScale: -Math.cos(fl.f * Math.PI) }
                Rectangle { anchors.fill: parent; color: "black"; opacity: 0.45 * (1 - fl.f) }
            }
            // the split in the middle
            Rectangle { y: Math.round(wl.u / 2) - 0.5; width: parent.width; height: 1; color: Qt.rgba(0, 0, 0, fl.f > 0.0001 ? 0.4 : 0.16) }
        }
    }
}
