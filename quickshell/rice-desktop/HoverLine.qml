import QtQuick

// A short line under a module of the bar while you point at it (it grows out from the middle).
Rectangle {
    property bool on: false
    property real full: 16
    anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
    y: parent ? Math.round(parent.height / 2 + 13) : 0
    height: 2; radius: Look.sq ? 0 : Look.rk * (1)
    width: on ? full : 4
    color: "#F6F5F4"
    opacity: on ? 0.9 : 0
    Behavior on width { NumberAnimation { duration: Look.ms(350); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } }
    Behavior on opacity { NumberAnimation { duration: 160 } }
}
