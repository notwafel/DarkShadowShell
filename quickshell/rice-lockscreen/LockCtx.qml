pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The lock screen's shared state (shell.qml: the password, PAM, the way out), for every screen's view.
Singleton {
    id: lc
    property var root: null
    // V4.98 Minimal mode (Settings > Look & Feel; rice-minimal): every corner square
    property bool sqOn: false
    readonly property bool sq: sqOn || Look.sq
    readonly property real rk: Look.rk       // V10.02: how round everything is
    property string frame: "double"
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/minimal.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const j = JSON.parse(text()); lc.sqOn = j.on === true; Look.round = typeof j.round === "number" ? j.round : 100; lc.frame = j.frame || "double" } catch (e) { lc.sqOn = false } }
        onLoadFailed: lc.sqOn = false
    }
}
