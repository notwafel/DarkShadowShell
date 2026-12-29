import Quickshell
import Quickshell.Wayland
import QtQuick

// V8.20: the cards of the bar (BarPop.qml) without the bar: opened from the dock they stand over it, from a bar on the left or
// right edge beside it, and with the bar turned off or on another screen under the edge of this one.
PanelWindow {
    id: ms
    screen: Mon.screen
    property var bc: ({})
    property real dockSpace: -1
    readonly property bool fromDock: dockSpace >= 0
    property real cy: -1
    readonly property bool side: !fromDock && bc.enabled !== false && (bc.position === "left" || bc.position === "right")
    readonly property bool atRight: bc.position === "right"
    readonly property real sideSpace: (bc.height ? bc.height + 4 : 42) + (["flow", "notch", "flat"].indexOf(bc.style) >= 0 ? 0 : 16) + 8
    readonly property bool atBottom: fromDock || bc.position === "bottom"
    readonly property real space: fromDock ? dockSpace : 12
    property alias open: card.open
    function toggle(kind, x, y, dock) { dockSpace = dock; cy = isNaN(y) ? -1 : y; card.toggle(kind, isNaN(x) || x <= 0 ? (screen ? screen.width : 1920) - 220 : x) }
    visible: card.open || card.t > 0.01
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-barmenu"
    WlrLayershell.keyboardFocus: card.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    NiriBlur { win: ms; items: [card.look] }
    MouseArea { anchors.fill: parent; onClicked: card.close() }
    Item { id: keys; focus: true; Keys.onEscapePressed: card.close() }
    // what the bar would do for them
    StatsHold { on: ms.visible && card.kind === "system" }
    Timer { interval: 1800000; repeat: true; triggeredOnStart: true; running: ms.visible && (card.kind === "weather" || card.kind === "calendar"); onTriggered: BarSvc.refreshWx() }
    NPal { id: np; theme: "shell"; alpha: Math.min(1, (ms.bc.opacity !== undefined ? ms.bc.opacity : 0.64) + 0.08); cardAlpha: Look.tiles }
    BarPop {
        id: card
        pal: np; keys: keys
        areaW: ms.width
        down: !ms.atBottom || ms.side
        st: Stats.st
        wx: BarSvc.wx
        // a side bar: it grows out of the edge, level with the icon
        x: ms.side ? (ms.atRight ? ms.width - ms.sideSpace - width : ms.sideSpace) : wantX
        edgeAt: ms.side ? (ms.atRight ? width - 30 : 30) : NaN
        y: ms.side ? Math.max(12, Math.min(ms.height - height - 12, (ms.cy < 0 ? ms.height / 2 : ms.cy) - 30)) : (down ? ms.space : ms.height - ms.space - height)
        onOpenChanged: if (open) keys.forceActiveFocus()
    }
}
