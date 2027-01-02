pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V10.02: your notes (~/.config/rice/notes.json: a list of texts): the Notes of the Tools and the Note widget on the desktop are the same
// ones. A note of the widget from before V8.50 (note.txt) is taken over once.
Singleton {
    id: ns
    property var notes: [""]
    property int at: 0                         // the one the widget shows
    property bool read: false
    readonly property string dir: Quickshell.env("HOME") + "/.config/rice/"
    readonly property string now: notes[Math.min(at, notes.length - 1)] || ""
    property var gone: null                    // thrown away a moment ago: [place, text]
    Timer { id: goneT; interval: 7000; onTriggered: ns.gone = null }
    signal turned()                            // another note is shown, or its text came from somewhere else
    FileView { id: f; path: ns.dir + "notes.json"; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text()).filter(function(x) { return typeof x === "string" })
                if (JSON.stringify(j) !== JSON.stringify(ns.full())) { const first = !ns.read; ns.notes = j.length ? j : [""]; if (first && ns.want > 0) ns.at = ns.want; ns.at = Math.min(ns.at, ns.notes.length - 1); ns.read = true; ns.turned() }
            } catch (e) { }
            ns.read = true; old.path = ns.dir + "note.txt"
        }
        onLoadFailed: { ns.read = true; old.path = ns.dir + "note.txt" } }
    FileView { id: old; path: ""; printErrors: false
        onLoaded: { const t = text().trim(); Quickshell.execDetached(["mv", ns.dir + "note.txt", ns.dir + "note.txt.old"]); if (t !== "" && ns.full().indexOf(t) < 0) { ns.notes = ns.full().concat([t]); ns.at = ns.notes.length - 1; ns.save(); ns.turned() } } }
    property int want: 0
    FileView { id: atF; path: Quickshell.env("HOME") + "/.cache/rice/note-at"; printErrors: false; atomicWrites: true
        onLoaded: { const n = parseInt(text()); if (n > 0) { ns.want = n; if (ns.read && n < ns.notes.length) { ns.at = n; ns.turned() } } } }
    function full() { return notes.filter(function(x) { return x.trim() !== "" }) }
    function save() { saveT.stop(); f.setText(JSON.stringify(full()) + "\n") }
    Timer { id: saveT; interval: 600; onTriggered: ns.save() }
    Component.onDestruction: if (saveT.running) save()
    function set(i, t) { if (notes[i] === undefined || notes[i] === t) return; const l = notes.slice(); l[i] = t; notes = l; saveT.restart() }
    function show(i) { at = Math.max(0, Math.min(notes.length - 1, i)); atF.setText(at + "\n"); turned() }
    function add() { const e = notes.findIndex(function(x) { return x.trim() === "" }); if (e >= 0) { show(e); return } notes = [""].concat(notes); show(0) }
    function remove(i) { if (notes[i] === undefined) return; if (notes[i].trim() !== "") { gone = [i, notes[i]]; goneT.restart() } const l = notes.filter(function(x, k) { return k !== i }); notes = l.length ? l : [""]; save(); show(Math.min(i, notes.length - 1)) }
    function back() { if (!gone) return; const l = full(), i = Math.min(gone[0], l.length); l.splice(i, 0, gone[1]); notes = l; gone = null; goneT.stop(); save(); show(i) }
}
