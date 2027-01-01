import Quickshell
import Quickshell.Wayland
import QtQuick

// A click anywhere outside closes the open card of a bar (or its tray menu, or the island's card). It lies over everything while
// one is open, with a hole where the bar and its cards are. (Until V8.20 it lay under the windows: only the desktop counted.)
PanelWindow {
    id: dc
    property var bar: null
    property var trackedBar: null
    onBarChanged: {
        if (trackedBar && trackedBar.outsideCatcher === dc) trackedBar.outsideCatcher = null
        trackedBar = bar
        if (bar && catcher && catcher.containsMouse) bar.outsideCatcher = dc
    }
    readonly property bool ownerScreen: bar && screen && bar.screen && screen.name === bar.screen.name
    visible: !!bar && bar.sticky
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-island-catch"
    readonly property real off: bar && bar.atBottom ? height - bar.height : 0
    component Hole: Item { property Item of: null; x: of ? of.x : 0; y: of ? of.y + dc.off : 0; width: of ? of.width : 0; height: of ? of.height : 0 }
    Hole { id: h0; of: dc.ownerScreen ? dc.bar.holes[0] || null : null }
    Hole { id: h1; of: dc.ownerScreen ? dc.bar.holes[1] || null : null }
    Hole { id: h2; of: dc.ownerScreen ? dc.bar.holes[2] || null : null }
    Hole { id: h3; of: dc.ownerScreen ? dc.bar.holes[3] || null : null }
    Hole { id: h4; of: dc.ownerScreen ? dc.bar.holes[4] || null : null }
    Hole { id: h5; of: dc.ownerScreen ? dc.bar.holes[5] || null : null }
    Item { id: all; anchors.fill: parent }
    mask: Region { item: all
        Region { item: h0; intersection: Intersection.Subtract } Region { item: h1; intersection: Intersection.Subtract } Region { item: h2; intersection: Intersection.Subtract }
        Region { item: h3; intersection: Intersection.Subtract } Region { item: h4; intersection: Intersection.Subtract }
        Region { item: h5; intersection: Intersection.Subtract } }
    MouseArea {
        id: catcher
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onEntered: if (dc.bar) dc.bar.outsideCatcher = dc
        onExited: if (dc.bar && dc.bar.outsideCatcher === dc) dc.bar.outsideCatcher = null
        onPressed: if (dc.bar) dc.bar.dismissCards()
    }
}
