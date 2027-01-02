import QtQuick

// V10: a button of the new widget looks (LookBase.qml): a circle that turns into a square while you press it.
Rectangle {
    id: bt
    property var of: null                     // the look it belongs to: its colors
    property string sign: ""
    property bool main: false
    property bool can: true
    property color tint: main ? of.acc : of.chip
    property color paint: main ? of.ink : of.fg
    signal hit()
    width: 40; height: 40; radius: Look.sq ? 0 : Look.rk * (bm.pressed ? height * 0.3 : height / 2); color: tint; opacity: can ? 1 : 0.35
    Behavior on radius { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
    scale: bm.pressed ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } }
    Rectangle { anchors.fill: parent; radius: parent.radius; color: bt.paint; opacity: bm.containsMouse ? 0.1 : 0; Behavior on opacity { NumberAnimation { duration: 160 } } }
    MIcon { anchors.centerIn: parent; size: bt.height * 0.52; name: bt.sign; glyph: ""; color: bt.paint }
    MouseArea { id: bm; anchors.fill: parent; enabled: bt.can; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); bt.hit() } }
}
