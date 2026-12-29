import QtQuick
import qs

// Only position and fill change when a new level is reported. The strip never needs a paint timer.
Item {
    id: level
    property real value: 0
    property color color: "white"
    property color track: "#444"
    property real thick: Look.waveThick
    property bool handle: true
    property bool seekable: false
    signal moved(real v)

    readonly property real fraction: drag.pressed ? drag.position : Math.max(0, Math.min(1, value))
    readonly property real edge: Math.round(width * fraction)

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: level.thick
        radius: Look.sq ? 0 : height / 2
        color: level.track
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: level.edge; height: level.thick
        radius: Look.sq ? 0 : Math.min(height, width) / 2
        color: level.color
    }
    Rectangle {
        visible: level.handle
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(level.width - width, level.edge - width / 2))
        width: 3; height: level.height - 4
        radius: Look.sq ? 0 : width / 2
        color: level.color
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.topMargin: -6; anchors.bottomMargin: -6
        enabled: level.seekable
        cursorShape: Qt.PointingHandCursor
        property real position: 0
        function at(x) { return Math.max(0, Math.min(1, x / Math.max(1, width))) }
        onPressed: function(mouse) { position = at(mouse.x) }
        onPositionChanged: function(mouse) { if (pressed) position = at(mouse.x) }
        onReleased: level.moved(position)
    }
}
