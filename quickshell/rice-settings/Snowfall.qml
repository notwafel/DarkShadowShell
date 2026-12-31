import QtQuick

// Falling snow (Fest.qml): three pictures of flakes that repeat (five with "A lot"), near ones fall faster than far ones and all sway a little. Three moving
// pictures instead of a hundred moving flakes, thirty times a second, and only while somebody can see it.
Item {
    id: sf
    property bool running: true
    property bool thick: Fest.snow === "full"
    property real strong: 1
    property real speed: 1
    property var exposed: null
    readonly property var panes: exposed === null ? [Qt.rect(0, 0, width, height)] : exposed
    readonly property var layers: thick
        ? [[2, 400, 460, 34, 5, 0.8], [2, 330, 380, 47, 8, 0.85], [1, 480, 540, 62, 11, 0.9], [1, 390, 440, 80, 14, 0.95], [0, 560, 620, 98, 19, 1]]
        : [[2, 400, 460, 17, 5, 0.75], [1, 480, 540, 29, 11, 0.85], [0, 560, 620, 46, 19, 0.95]]
    function tileStart(offset, period) { return offset - Math.ceil(offset / period) * period }
    property real t: 40
    opacity: sf.panes.length > 0 ? 1 : 0
    Behavior on opacity {
        enabled: sf.exposed !== null && sf.panes.length > 0
        NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
    }
    Timer { interval: Fest.beat; repeat: true; running: sf.running && sf.visible && sf.panes.length > 0 && !Fest.calm; onTriggered: sf.t += interval / 1000 * sf.speed }
    // Keep existing tiles when moving windows split or merge the exposed area.
    readonly property int paneCount: panes.length
    function syncPanes() {
        while (clipModel.count < paneCount) clipModel.append({})
        if (clipModel.count > paneCount) clipModel.remove(paneCount, clipModel.count - paneCount)
    }
    onPaneCountChanged: syncPanes()
    Component.onCompleted: syncPanes()
    Repeater {
        model: ListModel { id: clipModel }
        delegate: Item {
            id: pane
            required property int index
            readonly property rect piece: sf.panes[index] || Qt.rect(0, 0, 0, 0)
            x: piece.x; y: piece.y
            width: piece.width; height: piece.height
            clip: true
            Repeater {
                model: sf.layers
                delegate: Image {
                    required property var modelData
                    required property int index
                    readonly property real tw: modelData[1]
                    readonly property real th: modelData[2]
                    visible: sf.thick || index < 2 || sf.width > 700
                    // Each pane clips the same field in output coordinates.
                    x: sf.tileStart(modelData[4] * Math.sin(sf.t * 0.42 + index * 2) + index * 130, tw) - pane.x
                    y: sf.tileStart(sf.t * modelData[3], th) - pane.y
                    width: sf.width + tw
                    height: sf.height + th
                    source: Fest.art("fall-" + modelData[0] + ".svg"); sourceSize: Qt.size(tw, th)
                    fillMode: Image.Tile
                    horizontalAlignment: Image.AlignLeft
                    verticalAlignment: Image.AlignTop
                    opacity: sf.strong * modelData[5] * (sf.thick ? 1 : 0.8)
                }
            }
        }
    }
}
