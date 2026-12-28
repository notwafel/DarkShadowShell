import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

// niri and MangoWM: the overview's backdrop (SUPER + Tab) is your wallpaper, blurred and a little darker, behind the
// zoomed-out workspaces. A layer rule from rice-niri puts this surface into the backdrop, over the wallpaper itself.
// V9.2.9: only there while the overview is open (it comes in softly over the sharp wallpaper): no memory and no work else.
PanelWindow {
    screen: Mon.screen
    id: bd
    property string path: ""
    visible: path !== "" && (Wm.overview || soft.opacity > 0.01)
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "rice-backdrop"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { }

    Image {
        id: img
        cache: true
        // (a little bigger than the screen: the blur ran into nothing at the edges, and they turned dark)
        anchors.fill: parent; anchors.margins: -72
        visible: false
        source: bd.path !== "" ? "file://" + bd.path : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // blurred anyway: a small picture is enough (and cheap)
        sourceSize.width: Math.max(320, Math.round(bd.width / 3))
    }
    MultiEffect {
        id: soft
        anchors.fill: img
        opacity: Wm.overview && img.status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        source: img
        blurEnabled: true
        blur: 1.0
        blurMax: 48
        saturation: 0.15
        brightness: -0.18
    }
}
