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
    // ---------- the sketch: kept in ~/.local/share/rice/sketch (its pictures lie there too) ----------
    property var sketch: []
    property var sketchView: ({ z: 1, x: 0, y: 0 })
    property bool wide: false                  // the big sheet
    property bool sketchRead: false
    readonly property string sketchDir: Quickshell.env("HOME") + "/.local/share/rice/sketch"
    FileView { id: skF; path: tp.sketchRead ? tp.sketchDir + "/sketch.json" : ""; blockLoading: true; printErrors: false; atomicWrites: true }
    function readSketch() {
        if (sketchRead) return
        Quickshell.execDetached(["mkdir", "-p", sketchDir]); sketchRead = true
        try { const j = JSON.parse(skF.text()); if (Array.isArray(j.items)) sketch = j.items; if (j.view) sketchView = j.view; wide = j.wide === true } catch (e) { }
        // pictures nobody uses any more go after a day
        const used = sketch.filter(function(s) { return s.k === "img" }).map(function(s) { return decodeURIComponent(String(s.src).split("/").pop()) })
        Quickshell.execDetached(["bash", "-c", "cd \"$1\" 2>/dev/null || exit 0; shift; for f in pic-*; do [ -e \"$f\" ] || continue; for u; do [ \"$u\" = \"$f\" ] && continue 2; done; find \"$f\" -maxdepth 0 -mmin +1440 -delete; done", "_", sketchDir].concat(used))
    }
    onSketchChanged: if (sketchRead) skT.restart()
    onSketchViewChanged: if (sketchRead) skT.restart()
    onWideChanged: if (sketchRead) skT.restart()
    Timer { id: skT; interval: 900; onTriggered: skF.setText(JSON.stringify({ items: tp.sketch, view: tp.sketchView, wide: tp.wide }) + "\n") }
    // a picture for the sketch, or for the board: a part of the screen, the whole of it, or what you copied. The panel is out of the
    // way first, and comes back with the picture on it
    signal picture(string file, string to)
    property string incoming: ""
    property string wantFor: ""
    property string fetchWhy: ""
    function fetch(what, to) {
        if (picP.running) return
        wantFor = to; fetchWhy = ""
        const f = sketchDir + "/pic-" + Date.now() + ".png"
        picP.file = f
        picP.command = ["bash", "-c", "mkdir -p \"$(dirname \"$2\")\"; case \"$1\" in " +
            "region) sleep 0.5; g=\"$(slurp)\" && [ -n \"$g\" ] && sleep 0.1 && grim -g \"$g\" \"$2\" ;; " +
            "screen) sleep 0.6; grim -o \"$3\" \"$2\" ;; " +
            "paste) t=\"$(wl-paste -l 2>/dev/null)\"; if grep -q '^image/' <<<\"$t\"; then wl-paste -t \"$(grep -m1 '^image/' <<<\"$t\")\" > \"$2\"; else p=\"$(wl-paste -n 2>/dev/null | head -1)\"; p=\"${p#file://}\"; case \"${p,,}\" in *.png|*.jpg|*.jpeg|*.webp) cp -- \"$p\" \"$2\" ;; *) exit 3 ;; esac; fi ;; esac; [ -s \"$2\" ]",
            "_", what, f, Mon.screen ? Mon.screen.name : ""]
        if (what !== "paste" && to === "sketch") hide()
        picP.running = true
    }
    Process { id: picP; property string file: ""
        onExited: function(code) {
            if (tp.wantFor === "sketch") { if (code === 0) tp.incoming = picP.file; else tp.fetchWhy = code === 3 ? "none" : ""; if (!tp.shown) tp.show("draw") }
            tp.picture(code === 0 ? picP.file : "", tp.wantFor)
        } }
}
