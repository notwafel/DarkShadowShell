import Quickshell
import QtQuick

// The launcher and the wallpaper picker. They are made here for both programs that can draw them: the shell itself
// (shell.qml) and, when you switched to Rust, the small program beside it (rust-panels.qml). `off`: the other one has them now.
Scope {
    id: pn
    property var bar: null                     // the bar the launcher can pour out of
    property bool off: false
    LazyPanel { id: launchP; name: "launcher-open"; keep: 30000; off: pn.off; Launcher { bar: pn.bar } }
    Catch { output: launchP.item && launchP.item.screen ? launchP.item.screen : Mon.screen; on: launchP.item !== null && launchP.item.pre; hole: launchP.item ? launchP.item.spot : Qt.rect(0, 0, 0, 0); onHit: launchP.item.away() }
    // one of them is on the screen right now
    readonly property bool busy: (!!launchP.item && launchP.item.visible) || (!!wallsP.item && wallsP.item.visible)
    LazyPanel { id: wallsP; name: "walls-open"; off: pn.off; WallPicker { } }
}
