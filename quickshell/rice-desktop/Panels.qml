import Quickshell
import QtQuick

// The launcher and the wallpaper picker (Front.qml)
Scope {
    id: pn
    property var bar: null                     // the bar the launcher can pour out of
    LazyPanel { id: launchP; name: "launcher-open"; keep: 30000; Launcher { bar: pn.bar } }
    Catch { output: launchP.item && launchP.item.screen ? launchP.item.screen : Mon.screen; on: launchP.item !== null && launchP.item.pre; hole: launchP.item ? launchP.item.spot : Qt.rect(0, 0, 0, 0); onHit: launchP.item.away() }
    // one of them is on the screen right now
    readonly property bool busy: (!!launchP.item && launchP.item.visible) || (!!wallsP.item && wallsP.item.visible)
    LazyPanel { id: wallsP; name: "walls-open"; WallPicker { } }
}
