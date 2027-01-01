import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > Home > Switch to Rust: the front of the shell (Front.qml) in a small program of its own (rust-panels.qml, drawn by
// rice-settings-rs). It runs as long as the shell does. `has`: it has the front; when it stops, the shell has it again at once, so
// there is always a bar. They talk over its input and output, one line each time.
Scope {
    id: rs
    property bool busy: false                  // something of the shell's own front is open: it is not taken away from under your hands
    property var desk: ({})                    // how the desktop is, for the other side
    signal edit(string sec)
    property bool on: false                    // it is there
    readonly property bool has: on || (want && early)
    property bool early: true                  // the shell has just started: it waits for the other one instead of showing its own for a moment
    Timer { interval: 6000; running: true; onTriggered: rs.early = false }
    readonly property bool want: file.text().trim() === "rust"
    property int tries: 0
    property double since: 0
    readonly property string home: Quickshell.env("HOME")
    FileView { id: file; path: Quickshell.env("HOME") + "/.config/rice/engine"; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    // the notifications belong to one program at a time, and Quickshell does not let go of them while it runs: when the shell has
    // them already, it starts again, and the other side has them from the start
    property bool served: false
    onWantChanged: {
        tries = 0
        if (!want) run.running = false
        else if (served) Quickshell.execDetached([rs.home + "/.local/bin/rice-desktop", "restart"])
        else if (busy) again.restart()
        else run.running = true
    }
    Component.onCompleted: if (want) run.running = true
    Process {
        id: run
        command: ["bash", "-c", "[ \"$(\"$HOME/.local/bin/rice-engine\" state)\" = rust ] && exec \"$HOME/.local/bin/rice-settings-rs\" --app \"$1\" 2>\"$HOME/.cache/rice/panels-rs.log\"", "_", Quickshell.shellPath("rust-panels.qml")]
        stdinEnabled: true
        stdout: SplitParser { onRead: function(l) { rs.heard(l) } }
        onRunningChanged: {
            if (running) { rs.since = Date.now(); return }
            rs.on = false
            if (Date.now() - rs.since > 60000) rs.tries = 0
            if (rs.want && ++rs.tries < 4 && !rs.served) again.restart(); else rs.early = false
        }
    }
    Timer { id: again; interval: 400; onTriggered: if (!rs.want || rs.served) return; else if (rs.busy) restart(); else run.running = true }

    property alias far: ff
    FrontFar { id: ff; live: rs.has; onAsk: function(what) { rs.tell(what) } }
    // the other side has something open: the shell leaves it alone for now
    property bool farBusy: false
    function heard(l) {
        const i = l.indexOf(" "), w = i < 0 ? l : l.substring(0, i), t = i < 0 ? "" : l.substring(i + 1)
        let j = null
        switch (w) {
        case "ready": rs.on = true; rs.early = false; rs.sayDesk(); break
        case "edit": rs.edit(t); break
        case "busy": rs.farBusy = t === "1"; break
        case "bar": case "dock":
            try { j = JSON.parse(t) } catch (e) { return }
            ff.said = w === "bar" ? { bar: j, dock: ff.said.dock } : { bar: ff.said.bar, dock: j }
        }
    }
    function tell(what) { if (run.running) run.write(JSON.stringify(what) + "\n") }
    function sayDesk() { if (on) tell(Object.assign({ do: "desk" }, desk)) }
    onDeskChanged: sayT.start()
    Timer { id: sayT; interval: 8; onTriggered: rs.sayDesk() }
}
