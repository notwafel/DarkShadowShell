import QtQuick

// Falling snow (Fest.qml): three pictures of flakes that repeat (five with "A lot"), near ones fall faster than far ones and all sway a little. Three moving
// pictures instead of a hundred moving flakes, thirty times a second, and only while somebody can see it.
Item {
    id: sf
    property bool running: true
    property bool thick: Fest.snow === "full"
    property real strong: 1
    property real speed: 1
    clip: true
    property real t: 40
    Timer { interval: Fest.beat; repeat: true; running: sf.running && sf.visible && !Fest.calm && !Look.covered; onTriggered: sf.t += interval / 1000 * sf.speed }
    Repeater {
        model: sf.thick ? [[2, 400, 460, 34, 5, 0.8], [2, 330, 380, 47, 8, 0.85], [1, 480, 540, 62, 11, 0.9], [1, 390, 440, 80, 14, 0.95], [0, 560, 620, 98, 19, 1]]
            : [[2, 400, 460, 17, 5, 0.75], [1, 480, 540, 29, 11, 0.85], [0, 560, 620, 46, 19, 0.95]]
        delegate: Image {
            required property var modelData
            required property int index
            readonly property real tw: modelData[1]
            readonly property real th: modelData[2]
            visible: sf.thick || index < 2 || sf.width > 700
            x: -tw + (modelData[4] * Math.sin(sf.t * 0.42 + index * 2) + tw * 10 + index * 130) % tw
            y: -th + (sf.t * modelData[3]) % th
            width: Math.ceil(sf.width / tw + 2) * tw; height: Math.ceil(sf.height / th + 2) * th
            source: Fest.art("fall-" + modelData[0] + ".svg"); sourceSize: Qt.size(tw, th)
            fillMode: Image.Tile; opacity: sf.strong * modelData[5] * (sf.thick ? 1 : 0.8)
        }
    }
}
