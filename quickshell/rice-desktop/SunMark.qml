import QtQuick

// V8.20: a sun for the brightness: its middle and its rays grow with how bright the screen is, and it turns a little as it does
Item {
    id: sm
    property real v: 0.5
    property color color: "#1b1b1b"
    rotation: v * 90
    Rectangle { anchors.centerIn: parent; width: sm.width * (0.3 + 0.2 * sm.v); height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: sm.color }
    Repeater { model: 8
        delegate: Item { required property int index; anchors.fill: parent; rotation: index * 45
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: Math.max(1.6, sm.width * 0.1); height: sm.width * (0.05 + 0.15 * sm.v); radius: width / 2; color: sm.color; y: sm.height / 2 - sm.width * (0.15 + 0.1 * sm.v) - sm.width * 0.08 - height } } }
}
