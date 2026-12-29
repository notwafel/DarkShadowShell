import Quickshell
import Quickshell.Wayland
import QtQuick

// V9.1.2: a clear sheet over the whole screen that only waits for a click: it closes the menu that lies on it. The menus used
// to be windows as big as the screen themselves, so every frame of their way in was a whole screen to draw and to blur.
// Now the menu's own window is as big as the menu, and this one is drawn once. It lies one layer below the menus; over a
// game in full screen it has to be in the same one, and then leaves out the place of the menu (hole).
PanelWindow {
    id: ct
    property bool on: false
    property real dim: 0                    // the rest of the screen steps back this much
    property rect hole: Qt.rect(0, 0, 0, 0)
    signal hit(var m)
    readonly property bool full: !!ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen
    property var output: Mon.screen
    screen: output
    visible: on || shade.opacity > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: full ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "rice-catch"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    Item { id: all; width: ct.on ? ct.width : 0; height: ct.height }
    mask: Region { item: all; Region { intersection: Intersection.Subtract; x: ct.hole.x; y: ct.hole.y; width: ct.hole.width; height: ct.hole.height } }
    Rectangle { id: shade; anchors.fill: parent; color: "black"; opacity: ct.on ? ct.dim : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: function(m) { ct.hit(m) } }
}
