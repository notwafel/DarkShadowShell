import Quickshell
import Quickshell.Wayland
import QtQuick

// The Calculator's window: GNOME's shape (a small floating window), but drawn by us, so the glass, the blur and the
// theme are the shell's own. It is a layer surface on top of the windows, real-size on screen (never scaled), and it
// takes the keyboard while it is open. No rule in Hyprland or niri is needed: the size below is the window.
// ESC closes it (CalcApp's key handler), like any other floating window.
PanelWindow {
    id: w
    property url source: ""                      // CalcApp.qml
    property real pad: 24                       // the desktop shows around it, so it reads as a window, not a screen
    readonly property var scr: screen
    implicitWidth: Math.min((scr ? scr.width : 1280) - 2 * pad, 380)
    implicitHeight: Math.min((scr ? scr.height : 800) - 2 * pad, 600)
    // centered: a quarter of the screen on each side, less half of the window
    anchors {
        top: true
        bottom: true
        left: true
        right: true
        margins: Math.round((scr ? scr.height : 800) / 2 - implicitHeight / 2)
    }
    color: "transparent"
    aboveWindows: true
    exclusionMode: "Ignore"
    exclusiveZone: 1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Item {
        anchors.fill: parent
        Loader {
            id: ld
            anchors.fill: parent
            focus: true
            source: w.source
            onLoaded: if (item) { item.start([]); item.forceActiveFocus() }
        }
    }
}
