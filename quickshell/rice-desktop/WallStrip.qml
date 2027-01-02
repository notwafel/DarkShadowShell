import QtQuick

// V10, the wallpaper menu's gallery: every wallpaper of the list in a row along the bottom. It follows the one you look at.
Rectangle {
    id: ws
    required property var picker
    required property var colors
    implicitWidth: Math.max(240, picker.shown.length * 124 + 12); height: 86
    Behavior on width { NumberAnimation { duration: Look.ms(320); easing.type: Easing.OutCubic } }
    radius: Look.sq ? 0 : Look.rk * 26; color: colors.surface
    visible: picker.shown.length > 1
    Frame { }
    MouseArea { anchors.fill: parent }
    ListView {
        id: lv
        anchors.fill: parent; anchors.margins: 9
        orientation: ListView.Horizontal; clip: true; spacing: 8
        model: ws.picker.shown.length
        reuseItems: true; cacheBuffer: 300
        currentIndex: ws.picker.sel
        highlightRangeMode: ListView.ApplyRange; highlightMoveDuration: 380
        preferredHighlightBegin: width / 2 - 58; preferredHighlightEnd: width / 2 + 58
        boundsBehavior: Flickable.StopAtBounds
        // (it gets its width a moment later: it stayed a little to the side, and the first one was cut off)
        onWidthChanged: if (count > 0) positionViewAtIndex(ws.picker.sel, ListView.Center)
        delegate: Item {
            id: it
            required property int index
            readonly property var w: index < ws.picker.shown.length ? ws.picker.shown[index] : null
            readonly property bool on: ws.picker.sel === index
            width: 116; height: lv.height
            WallCardPic {
                anchors.fill: parent; readW: 240; readH: 150; rad: Look.sq ? 0 : Look.rk * 16; base: ws.colors.card
                file: it.w && it.w.thumb ? "file://" + ws.picker.enc(it.w.thumb) : ""
                dim: it.on ? 0 : im.containsMouse ? 0.12 : 0.42
                Behavior on dim { NumberAnimation { duration: 180 } }
            }
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 16; color: "transparent"; border.width: 3; border.color: ws.colors.primary; opacity: it.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } }
            Rectangle { visible: it.w !== null && it.w.live === true; x: 7; y: 7; width: 20; height: 20; radius: 10; color: Qt.rgba(0, 0, 0, 0.6); MIcon { anchors.centerIn: parent; size: 13; name: "play_arrow"; glyph: ""; color: "white" } }
            MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (it.on) ws.picker.take(it.w); else ws.picker.go(it.index) }
                onWheel: function(e) { ws.picker.wheel(-(e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x)) } }
        }
    }
}
