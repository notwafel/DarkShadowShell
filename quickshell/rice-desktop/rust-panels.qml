import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > Home > Switch to Rust: the parts of the shell that rice-settings-rs draws beside Quickshell, from the same
// files. The shell starts it (RustSide.qml), says what the bar looks like and takes the panels back when it is not there.
ShellRoot {
    Follow { }
    BarFar { id: far }
    Panels { bar: far.known ? far : null }
    // (shell.qml reads the rest of this file for the widgets and the dock)
    Trigger { path: Quickshell.env("HOME") + "/.config/rice/desktop.json"; every: 3000
        onContent: function(t) {
            let j = {}
            try { j = JSON.parse(t) } catch (e) { return }
            Icons.theme = j.icons && j.icons.theme ? j.icons.theme : ""
            Look.fps = j.fps === 0 ? 0 : Math.max(60, Math.min(90, Number(j.fps) || 60))
        } }
    Binding { target: Look; property: "eco"; value: far.eco }
    Binding { target: Fest; property: "battery"; value: Look.eco }
    Binding { target: Fest; property: "quiet"; value: Look.flat }
    Component.onCompleted: far.say("ready")
}
