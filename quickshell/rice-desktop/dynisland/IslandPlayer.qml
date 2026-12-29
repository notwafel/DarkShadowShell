import QtQuick
import qs

Item {
    required property var isl
    width: 470; height: 184
    ShapeImage {
        x: 16; y: 16; width: 78; height: 78
        kind: Look.shape; source: Player.art
        empty: isl.pal ? isl.pal.container : "#333"; fallbackColor: isl.pal ? isl.pal.inkContainer : "#ccc"
    }
    Column {
        x: 110; y: 18; width: parent.width - 110 - 70; spacing: 3
        Text { text: (Player.p && Player.p.identity ? Player.p.identity : Tr.t("Music")).toUpperCase(); color: isl.pal ? isl.pal.primary : "#aaa"
            font.family: Fonts.main; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.2 }
        Text { width: parent.width; elide: Text.ElideRight; text: Player.title; color: isl.pal ? isl.pal.fg : "white"
            font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.DemiBold }
        Text { width: parent.width; elide: Text.ElideRight; text: Player.artist; color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 13 }
    }
    // Playback state remains visible without scheduling frames.
    PlaybackMark { color: isl.pal ? isl.pal.primary : "white"; x: parent.width - 58; y: 22; h: 22; bars: 5; visible: Player.playing }
    Text { x: 16; y: 110; width: 38; text: Player.clock(Player.pos); color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.numbers; font.pixelSize: 11 }
    IslandLevel {
        x: 56; y: 105; width: parent.width - 112; height: 22
        value: Player.frac; seekable: true
        color: isl.pal ? isl.pal.primary : "white"; track: isl.pal ? isl.pal.track : "#444"
        onMoved: function(v) { Player.seekTo(v) }
    }
    Text { x: parent.width - 52; y: 110; width: 38; horizontalAlignment: Text.AlignRight
        text: Player.length > 0 ? "-" + Player.clock(Player.length - Player.pos) : ""; color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.numbers; font.pixelSize: 11 }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter; y: 134
        spacing: 22
        Btn { icon: "skip_previous"; onHit: Player.prev() }
        // play / pause: your shape while it plays, a circle while it waits; pressing squeezes it
        Item {
            width: 40; height: 40; anchors.verticalCenter: parent.verticalCenter
            Blob { anchors.fill: parent; kind: Player.playing ? Look.shape : "circle"; color: isl.pal ? isl.pal.primary : "white"
                scale: pm.pressed ? 0.86 : (pm.containsMouse ? 1.06 : 1)
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            }
            MIcon { anchors.centerIn: parent; size: 20; filled: true; name: Player.playing ? "pause" : "play_arrow"; glyph: ""
                color: isl.pal ? isl.pal.inkPrimary : "black" }
            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Player.toggle() }
        }
        Btn { icon: "skip_next"; onHit: Player.next() }
    }
    MouseArea { x: parent.width - 40; y: parent.height - 40; width: 30; height: 30; cursorShape: Qt.PointingHandCursor
        visible: isl.pinned; onClicked: isl.pinned = false
        MIcon { anchors.centerIn: parent; size: 16; name: "keyboard_arrow_up"; glyph: ""; color: isl.pal ? isl.pal.dim : "#aaa"; rotation: isl.down ? 0 : 180 } }
    component Btn: Item {
        id: bt
        property string icon: ""
        signal hit()
        width: 34; height: 34
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : (width / 2); color: isl.pal ? isl.pal.fg : "white"; opacity: bm.containsMouse ? 0.1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } } }
        MIcon { anchors.centerIn: parent; size: 20; filled: true; name: bt.icon; glyph: ""; color: isl.pal ? isl.pal.fg : "white" }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bt.hit() }
    }
}
