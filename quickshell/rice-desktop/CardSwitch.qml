import QtQuick

// V8.20: a Material 3 switch in the colors of a card
Rectangle {
    id: s
    property var bp: null
    property bool on: false
    signal flipped()
    width: 54; height: 32; radius: Look.sq ? 0 : Look.rk * 16; color: on ? bp.acc : "transparent"; border.width: on ? 0 : 2; border.color: bp.dim
    Behavior on color { ColorAnimation { duration: 180 } }
    Rectangle { readonly property real d: sm.pressed ? 26 : (s.on ? 24 : 16); width: d; height: d; radius: Look.sq ? 0 : Look.rk * d / 2; anchors.verticalCenter: parent.verticalCenter; x: s.on ? s.width - d - (32 - d) / 2 : (32 - d) / 2; color: s.on ? s.bp.ink : s.bp.dim
        Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutBack } } Behavior on width { NumberAnimation { duration: 180 } } }
    MouseArea { id: sm; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play(s.on ? "switch-off" : "switch-on"); s.flipped() } }
}
