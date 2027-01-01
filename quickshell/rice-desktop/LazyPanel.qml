import Quickshell
import QtQuick

// A panel that is only made when it is asked for (its command file in ~/.cache/rice changes), and let go again
// after it has been closed for a while: nothing of it sits in memory from the start (Settings > Desktop >
// Performance). The panel's own Trigger has `fresh: true`, so it still gets the line that made it.
//   LazyPanel { name: "cc-open"; ControlCenter { nf: notifs } }
Scope {
    id: lp
    property string name: ""
    property int keep: 120000                  // closed this long (ms): it is let go
    default property Component panel
    // V10: or its file: then not even its code is read before the first time
    property string file: ""
    readonly property var item: file !== "" ? lf.item : ld.item
    // another program draws it now (RustSide.qml): this one lets go of it and does not answer
    property bool off: false
    onOffChanged: if (off) ld.active = lf.active = false
    function load() { if (off) return; if (file !== "") lf.active = true; else ld.active = true; idle.restart() }
    // made by itself a few seconds after the start, and kept (what has to be there at once)
    property bool ready: false
    property bool retain: false
    Timer { interval: 5000; running: lp.ready && !ld.active; onTriggered: ld.active = true }
    Trigger { name: lp.name; onFired: lp.load() }
    LazyLoader { id: ld; active: false; component: lp.panel }
    LazyLoader { id: lf; active: false; source: lp.file }
    Timer {
        id: idle; interval: lp.keep; repeat: true; running: (ld.active || lf.active) && !lp.ready
        onTriggered: { const it = lp.item; if (it && !lp.retain && it.open !== true && it.visible !== true) ld.active = lf.active = false }
    }
}
