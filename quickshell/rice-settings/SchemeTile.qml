import QtQuick

// One color scheme (Color theme): its picture (colors/KEY.jpg: V9.3.1, every scheme has a small 3D scene in its own colors), its name
// and its three colors.
Item {
    id: t
    property var scheme: ({ key: "", name: "", preview: ["#111", "#888", "#eee"] })
    property string picture: Qt.resolvedUrl("colors/" + scheme.key + ".jpg").toString()
    property bool selected: false
    signal picked(string key)
    signal peek(string key, bool on)
    implicitHeight: width * 0.62 + 42
    height: implicitHeight
    scale: m.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * M3.rL; color: t.selected ? M3.primaryContainer : m.containsMouse ? M3.cardHi : M3.card; Behavior on color { ColorAnimation { duration: 170 } } }
    RoundImage { id: pic; x: 5; y: 5; width: parent.width - 10; height: t.width * 0.62 - 5; cornerRadius: Math.max(8, M3.rL - 5); res: 380; source: t.picture }
    Rectangle { x: 5; y: 5; width: pic.width; height: pic.height; radius: M3.sq ? 0 : M3.rk * pic.cornerRadius; color: "transparent"; border.width: t.selected ? 3 : 0; border.color: M3.primary }
    Rectangle { visible: opacity > 0.01; opacity: t.selected ? 1 : 0; scale: t.selected ? 1 : 0.4; anchors.right: pic.right; anchors.bottom: pic.bottom; anchors.margins: 8; width: 26; height: 26; radius: M3.sq ? 0 : M3.rk * 13; color: M3.primary
        Behavior on scale { NumberAnimation { duration: M3.d(340); easing.type: M3.springy; easing.overshoot: 1.8 * Prefs.bounce } } Behavior on opacity { NumberAnimation { duration: 140 } }
        Icon { anchors.centerIn: parent; name: "check"; glyph: ""; size: 16; color: M3.inkPrimary } }
    T { x: 13; y: pic.y + pic.height + 10; width: parent.width - 26 - dots.width - 6; elide: Text.ElideRight; text: t.scheme.name; font.pixelSize: 13; font.weight: t.selected ? Font.Bold : Font.DemiBold; color: t.selected ? M3.inkPrimaryC : M3.ink }
    Row { id: dots; anchors.right: parent.right; anchors.rightMargin: 12; y: pic.y + pic.height + 11; spacing: -4
        Repeater { model: t.scheme.preview; Rectangle { required property var modelData; width: 16; height: 16; radius: M3.sq ? 0 : M3.rk * 8; color: modelData; border.width: 2; border.color: t.selected ? M3.primaryContainer : M3.card } } }
    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { Sfx.play("select"); t.picked(t.scheme.key) }
        onEntered: t.peek(t.scheme.key, true)
        onExited: t.peek(t.scheme.key, false)
    }
}
