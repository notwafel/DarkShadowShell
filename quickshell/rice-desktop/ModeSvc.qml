pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V10: your modes and the one that is on (rice-modes; Settings > Modes). The wheel, the control center and the desktop read it here.
Singleton {
    id: ms
    readonly property string dir: Quickshell.env("HOME") + "/.config/rice/"
    property var list: []
    property string on: ""
    property string by: ""
    // the mode says that the widgets on the desktop rest
    property bool restWidgets: false
    readonly property var cur: list.find(function(m) { return m.key === on }) || null
    function nameOf(m) { return m ? (stock[m.key] === m.name ? Tr.t(m.name) : m.name) : "" }
    readonly property var stock: ({ work: "Work", game: "Game", movie: "Movie", night: "Night" })
    function run(a) { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-modes"].concat(a)) }
    // shown at once; the file says the same a moment later
    function flip(k) { const was = on === k; on = was ? "" : k; run(was ? ["off"] : ["on", k]) }
    function off() { if (on === "") return; on = ""; run(["off"]) }

    // what it does, in a few words
    readonly property var words: ({ gaming: "Gaming mode", dnd: "Do Not Disturb", awake: "Screen stays on", nightlight: "Night light", bar_hide: "Bar hides", dock_hide: "No dock", widgets_hide: "Widgets rest", quiet: "No interface sounds" })
    readonly property var powers: ({ "power-saver": "Power saver", balanced: "Balanced", performance: "Performance" })
    function saysOf(m) {
        if (!m) return []
        const o = []
        for (const k in words) if (m.acts[k] === true) o.push(Tr.t(words[k]))
        if (m.acts.power) o.push(Tr.t(powers[m.acts.power]))
        if (m.acts.look) o.push(Tr.t("Its own look"))
        if (m.acts.volume !== undefined) o.push(Tr.t("Volume") + " " + m.acts.volume + "%")
        return o
    }

    function read() { if (get.running) again = true; else get.running = true }
    property bool again: false
    Process {
        id: get
        command: [Quickshell.env("HOME") + "/.local/bin/rice-modes", "state"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); ms.list = j.modes; ms.on = j.on; ms.by = j.by } catch (e) { } } }
        onExited: if (ms.again) { ms.again = false; ms.read() }
    }
    FileView { path: ms.dir + "modes.json"; watchChanges: true; printErrors: false; onFileChanged: { reload(); ms.read() } }
    Trigger {
        path: ms.dir + "mode-now.json"; every: 6000
        onContent: function(t) {
            let j = {}
            try { j = JSON.parse(t) } catch (e) { if (t !== "") return }
            ms.on = j.key || ""; ms.by = j.by || ""
            ms.restWidgets = !!(j.key && j.set && j.set.widgets_hide === true)
        }
    }
}
