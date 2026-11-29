import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// The menu's real backdrop: the composited screen, taken once when the menu opens, so another app or the desktop
// behind the Files window is in it too (the window's own scene never contains those). Overlay only uses this where
// Hyprland can say where the window sits on its monitor; elsewhere the in-app Frosted is the fallback.
Item {
    id: sf
    property var screen: null          // the monitor to capture (a ShellScreen)
    property int winX: 0               // the Files window on that monitor
    property int winY: 0
    property int monW: 1
    property int monH: 1
    property rect area: Qt.rect(0, 0, 1, 1)   // the menu, in the window
    property real amount: 0.85
    property real tint: 0.5
    property real rad: 0
    readonly property bool ready: cap.hasContent

    // a still, not a feed: every time the menu opens it takes a fresh frame of the screen (a stale one would show
    // the windows as they were at the first right click). V7.44: the old frame is dropped first, so hasContent going
    // false hides this still and the in-app frost stands in until the new frame of this opening is ready
    function refresh() { if (sf.screen) grabT.restart() }
    Timer {
        id: grabT
        interval: 1
        onTriggered: {
            if (!sf.screen) return
            cap.captureSource = null
            cap.captureSource = sf.screen
        }
    }
    onScreenChanged: if (screen) refresh()

    ScreencopyView {
        id: cap
        visible: false
        captureSource: sf.screen
        live: false
        paintCursor: false
        width: sf.monW
        height: sf.monH
    }
    ShaderEffectSource {
        id: ss
        sourceItem: cap
        sourceRect: Qt.rect(sf.winX + sf.area.x, sf.winY + sf.area.y, sf.area.width, sf.area.height)
        live: true
        visible: false
    }
    Item {
        id: msk
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle { anchors.fill: parent; radius: sf.rad; color: "white" }
    }
    MultiEffect {
        anchors.fill: parent
        source: ss
        blurEnabled: true
        blur: sf.amount
        blurMax: 64
        maskEnabled: true
        maskSource: msk
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
    Rectangle { anchors.fill: parent; radius: sf.rad; color: Theme.alpha(Theme.surfaceHigh, sf.tint) }
}
