pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V10: the state of the tools at the edge of the screen (rice-tools, tools.json): which are there, which one is open.
Singleton {
    id: tp
    property var conf: ({ edge: true, side: "right", wait: 220, order: ["calc", "convert", "notes", "timer", "draw", "system", "clicker"] })
    FileView { path: Quickshell.env("HOME") + "/.config/rice/tools.json"; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { try { tp.conf = Object.assign({}, tp.conf, JSON.parse(text())) } catch (e) { } } }
    readonly property bool left: conf.side === "left"
    readonly property var defs: ({ calc: ["calculate", "Calculator"], convert: ["swap_vert", "Converter"], notes: ["sticky_note_2", "Notes"], timer: ["timer", "Timer"], draw: ["draw", "Sketch"], system: ["monitoring", "System"], clicker: ["ads_click", "Auto clicker"] })
    property bool shown: false                 // the row of signs is there
    property string tool: ""                   // the open one
    property bool pinned: false
    property string last: "calc"
    function show(t) { shown = true; tool = t; if (t !== "") last = t }
    function hide() { shown = false; tool = ""; pinned = false }
    Trigger { name: "tools-open"; onFired: function(o) { const t = o.split(" ")[1] || "toggle"; if (t === "toggle") { if (tp.tool !== "") tp.hide(); else { Sfx.play("click"); tp.show(tp.last) } } else if (tp.defs[t]) { if (tp.tool === t) tp.hide(); else tp.show(t) } else tp.hide() } }

    property bool up: false                    // its window is there (also while it slides away)
    property var sketch: []                    // the small drawing stays while the shell runs
}
