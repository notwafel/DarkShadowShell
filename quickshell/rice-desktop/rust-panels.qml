import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > Home > Switch to Rust: the front of the shell (Front.qml: the bar, the island, the dock, the control center, the
// notifications, the launcher ...), drawn by rice-settings-rs beside Quickshell, from the same files. The shell starts it
// (RustSide.qml), tells it how the desktop is (one line of JSON each time) and has the front again when this is not there.
ShellRoot {
    id: root
    property var cfg: ({})
    property string cfgText: ""
    // what the shell said: windows near the dock, Edit mode, the lock screen, the battery
    property var desk: ({})
    readonly property bool editing: desk.editing === true
    Follow { }
    // (made when the shell has put its own away: it says "desk" then)
    property bool go: false
    LazyLoader { id: frontL; active: root.go
        Front {
            cfg: root.cfg
            editing: root.editing
            windowRects: root.desk.rects || []
            windowGeometryReady: root.desk.ready === true
            onEdit: function(sec) { Rust.say("edit " + sec) }
        } }
    readonly property var front: frontL.item
    FrontSays { front: root.front }
    function heard(l) {
        let j = null
        try { j = JSON.parse(l) } catch (e) { return }
        if (j.do !== "desk" && !root.front) return
        switch (j.do) {
        case "desk": root.desk = j; root.go = true; break
        case "away": root.front.hideAway(); break
        case "back": root.front.comeBack(); break
        case "dockKey": root.front.dock.setKey(j.k, j.v); break
        case "dockPreview": root.front.dock.preview(j.k, j.v); break
        case "dockApps": root.front.dock.setApps(j.v); break
        }
    }
    Trigger { path: Quickshell.env("HOME") + "/.config/rice/desktop.json"; every: 3000
        onContent: function(t) {
            if (t.trim() === "" || t === root.cfgText) return
            let j = {}
            try { j = JSON.parse(t) } catch (e) { return }
            root.cfgText = t
            root.cfg = j
            Look.fps = j.fps === 0 ? 0 : Math.max(60, Math.min(90, Number(j.fps) || 60))
        } }
    Binding { target: Icons; property: "theme"; value: root.cfg.icons && root.cfg.icons.theme ? root.cfg.icons.theme : "" }
    Binding { target: Look; property: "eco"; value: root.desk.eco === true }
    Binding { target: Look; property: "covered"; value: root.desk.covered === true }
    Binding { target: Look; property: "locked"; value: root.desk.locked === true }
    Binding { target: Look; property: "blursAll"; value: Wm.mango && Look.glassBlur && !Look.flat }
    Binding { target: Fest; property: "battery"; value: Look.eco }
    Binding { target: Fest; property: "quiet"; value: Look.flat }
    Component.onCompleted: { Rust.listen(root.heard); Rust.say("ready") }
}
