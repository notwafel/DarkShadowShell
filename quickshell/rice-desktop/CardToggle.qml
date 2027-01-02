import QtQuick

// V8.20: something to turn on or off in a card: an icon, a name, a line under it, a switch
Rectangle {
    id: ct
    property var bp: null
    property string icon: ""
    property string name: ""
    property string sub: ""
    property bool on: false
    signal flipped()
    width: parent ? parent.width : 300; height: 60; radius: Look.sq ? 0 : Look.rk * (on ? 22 : 30); color: cm.containsMouse ? Qt.lighter(bp.chip, 1.2) : bp.chip
    Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 150 } }
    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play(ct.on ? "switch-off" : "switch-on"); ct.flipped() } }
    MIcon { x: 19; anchors.verticalCenter: parent.verticalCenter; size: 21; name: ct.icon; glyph: ""; color: ct.on ? ct.bp.acc : ct.bp.fg }
    Column { x: 54; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 84
        Text { width: parent.width; elide: Text.ElideRight; text: ct.name; color: ct.bp.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
        Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: ct.sub; color: ct.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
    CardSwitch { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; bp: ct.bp; on: ct.on; onFlipped: ct.flipped() }
}
