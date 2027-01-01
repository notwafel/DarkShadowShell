import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > Home > Switch to Rust: the launcher and the wallpaper picker in a small program of their own (rust-panels.qml,
// drawn by rice-settings-rs). It runs as long as the shell does. `on`: it is there and has them; when it stops, the shell has
// them again at once, so there is always a launcher.
Scope {
    id: rs
    property var bar: null
    property bool busy: false                  // the shell's own one is open: it is not taken away from under your hands
    property bool on: false
    property bool want: false
    property int tries: 0
    property double since: 0
    readonly property string home: Quickshell.env("HOME")
    FileView { path: rs.home + "/.config/rice/engine"; watchChanges: true; printErrors: false
        onFileChanged: reload(); onLoaded: rs.want = text().trim() === "rust"; onLoadFailed: rs.want = false }
    onWantChanged: { tries = 0; if (want) tell(); if (want && busy) again.restart(); else run.running = want }
    Process {
        id: run
        command: ["bash", "-c", "[ \"$(\"$HOME/.local/bin/rice-engine\" state)\" = rust ] && exec \"$HOME/.local/bin/rice-settings-rs\" --app \"$1\" 2>\"$HOME/.cache/rice/panels-rs.log\"", "_", Quickshell.shellPath("rust-panels.qml")]
        stdout: SplitParser { onRead: function(l) { rs.heard(l) } }
        onRunningChanged: {
            if (running) { rs.since = Date.now(); return }
            rs.on = false; rs.pour = null
            if (Date.now() - rs.since > 60000) rs.tries = 0
            if (rs.want && ++rs.tries < 4) again.restart()
        }
    }
    Timer { id: again; interval: 1000; onTriggered: if (!rs.want) return; else if (rs.busy) restart(); else run.running = true }

    // what it says: it is there, and how far its launcher stands out of the bar
    property var pour: null
    function heard(l) {
        if (l === "ready") { rs.on = true; return }
        if (l.indexOf("pour ") !== 0) return
        let p = null
        try { p = JSON.parse(l.substring(5)) } catch (e) { }
        rs.pour = p
    }
    component Corner: Item { property real r: 0; property int turn: 0; readonly property var ball: null; width: r; height: r; visible: r > 0.5 }
    Scope {
        readonly property var p: rs.pour || [0, 0, 0, 0, 0, 0, 0]
        id: at
        property list<Item> skin: [
            Item { id: cardO; width: at.p[1]; height: at.p[2]; readonly property real topLeftRadius: at.p[3]; readonly property real topRightRadius: at.p[3]; readonly property real bottomLeftRadius: at.p[4]; readonly property real bottomRightRadius: at.p[4] },
            Corner { id: cl; r: at.p[5]; turn: at.p[6]; x: -r; y: turn === 2 ? at.p[2] - r : 0 },
            Corner { id: cr; r: at.p[5]; turn: cl.turn === 2 ? 3 : 0; x: at.p[1]; y: cl.y }
        ]
    }
    Pourer { bar: rs.bar; on: rs.pour !== null; sx: at.p[0]; w: at.p[1]; h: at.p[2]; skin: [cardO, cl, cr] }

    // what the bar looks like, for the launcher: written when it changed
    readonly property string says: !want || !bar ? "" : JSON.stringify({ on: bar.on === true, atBottom: bar.atBottom === true, vertical: bar.vertical === true, roots: bar.roots === true, notch: bar.notch === true,
        shownBar: bar.shownBar === true, pourEdge: bar.pourEdge, gap: bar.gap, flowFill: String(bar.flowFill), eco: Look.eco })
    onSaysChanged: if (says !== "") sayT.start()
    function tell() { if (says !== "") out.setText(says + "\n") }
    Timer { id: sayT; interval: 40; onTriggered: rs.tell() }
    FileView { id: out; path: rs.want ? rs.home + "/.cache/rice/bar-says" : ""; printErrors: false; preload: false }
}
