import QtQuick
import qs

Row {
    id: eq
    property color color: "white"
    property int bars: 4
    property real h: 14
    spacing: 2.5
    Repeater {
        model: eq.bars
        delegate: Rectangle {
            id: bb
            width: 3.5; radius: Look.sq ? 0 : (2); anchors.verticalCenter: parent.verticalCenter
            color: eq.color
            height: Math.round(Math.max(4, eq.h * [0.52, 0.84, 0.66, 0.39, 0.56][index]))
        }
    }
}
