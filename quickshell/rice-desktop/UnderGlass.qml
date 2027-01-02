import Quickshell
import Quickshell.Wayland
import QtQuick

// V10, sway: nothing blurs behind a see-through window there. So the soft wallpaper (rice-soft) lies right under each of them, between
// the wallpaper and the windows: a terminal looks like glass. Only pictures: it costs nothing while the windows stay where they are.
Scope {
    Variants {
        model: Look.fogged && Wm.plain ? Quickshell.screens : []
        PanelWindow {
            id: ug
            required property var modelData
            readonly property var mine: Wm.boxes.filter(function(b) { return b.o === ug.modelData.name })
            readonly property string file: Walls.softOf(modelData.name)
            screen: modelData
            visible: mine.length > 0 && file !== ""
            color: "transparent"
            anchors { top: true; left: true; right: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "rice-underglass"
            mask: Region {}
            Repeater {
                model: ug.mine
                delegate: Item {
                    required property var modelData
                    x: modelData.x - ug.modelData.x; y: modelData.y - ug.modelData.y; width: modelData.w; height: modelData.h
                    clip: true
                    Image { x: -parent.x; y: -parent.y; width: ug.modelData.width; height: ug.modelData.height; source: "file://" + ug.file; fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: false }
                }
            }
        }
    }
}
