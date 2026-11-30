pragma Singleton
import Quickshell
import QtQuick

// V7.50: one 50 ms tick for the canvas waves and liquid gauges. Each of them used to keep its own Timer, all firing
// on the same beat to move a phase. A widget registers while it is actually animating (visible and not in Light mode),
// and this timer runs only while at least one is. The 20 a second is deliberate: a canvas is drawn by the processor,
// and on a 144 or 240 Hz screen per-frame drawing was wasteful (V4.84/V4.96).
Singleton {
    id: t
    property real now: Date.now()
    property var users: []
    readonly property bool active: users.length > 0
    function use(o, on) {
        const n = users.filter(function (x) { return x !== o })
        if (on) n.push(o)
        users = n
    }
    Timer { interval: 50; running: t.active; repeat: true; triggeredOnStart: true; onTriggered: t.now = Date.now() }
}
