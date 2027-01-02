import Quickshell.Services.Mpris
import QtQuick

Item {
    id: me
    property real bg: 1   // card background opacity (widget editor)
    property var pal: null
    function pick() {
        const l = Mpris.players.values
        for (let i = 0; i < l.length; i++) if (l[i].isPlaying) return l[i]
        return l.length > 0 ? l[0] : null
    }
    readonly property var player: pick()
    property bool running: true
    // where the song is (asked for once a second while it plays)
    Instantiator { model: me.running && me.visible ? 1 : 0; delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }

    Card { anchors.fill: parent; k: me.bg; pal: me.pal }

    // the cover, with a little air around it
    RoundImage {
        id: art
        x: 12; y: 12; width: parent.height - 24; height: parent.height - 24
        cornerRadius: Math.max(8, (me.pal ? me.pal.radius : 26) - 10)
        fallback: ""
        fallbackBackground: me.pal ? me.pal.chip : "#6b323747"
        source: me.player && me.player.trackArtUrl ? me.player.trackArtUrl : ""
        MIcon { visible: art.emptyTile.visible; anchors.centerIn: parent; size: 40; name: "music_note"; glyph: "\uf001"; color: me.pal ? me.pal.fg3 : "#8a8a8f" }
    }

    Column {
        anchors.left: art.right; anchors.leftMargin: 16; anchors.right: parent.right; anchors.rightMargin: 18
        y: 17; spacing: 2
        T { width: parent.width; elide: Text.ElideRight; font.pixelSize: 17; font.weight: Font.Bold; color: me.pal ? me.pal.fg : "#F6F5F4"; text: me.player ? (me.player.trackTitle || "Unknown") : Tr.t("Nothing playing") }
        T { width: parent.width; elide: Text.ElideRight; font.pixelSize: 13; color: me.pal ? me.pal.fg2 : "#a8a8ad"; text: me.player ? (me.player.trackArtist || "") : Tr.t("Start some music") }
    }

    // how far the song is, as a wave you can drag
    WavyLine {
        anchors.left: art.right; anchors.leftMargin: 14
        anchors.right: ctrls.left; anchors.rightMargin: 12
        anchors.verticalCenter: ctrls.verticalCenter; height: 18
        visible: Player.has && Player.length > 0
        value: Player.frac; moving: false; seekable: true
        color: me.pal ? me.pal.primary : "#9ec9bd"; track: me.pal ? me.pal.track : Qt.rgba(1, 1, 1, 0.14)
        onMoved: function(v) { Player.seekTo(v) }
    }

    component Key: Rectangle {
        id: kk
        property string sym: ""
        property string glyph: ""
        signal hit()
        anchors.verticalCenter: parent.verticalCenter
        width: 34; height: 34; radius: Look.sq ? 0 : Look.rk * 17; opacity: me.player ? 1 : 0.35
        color: km.containsMouse && km.enabled ? (me.pal ? me.pal.chipHover : "#22ffffff") : "transparent"
        scale: km.pressed ? 0.9 : 1
        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on scale { NumberAnimation { duration: 140 } }
        MIcon { anchors.centerIn: parent; size: 22; name: kk.sym; glyph: kk.glyph; color: me.pal ? me.pal.fg : "#F6F5F4" }
        MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; enabled: me.player !== null; cursorShape: Qt.PointingHandCursor; onClicked: kk.hit() }
    }
    Row {
        id: ctrls
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 13
        spacing: 6
        Key { sym: "skip_previous"; glyph: "\uf048"; onHit: me.player.previous() }
        // play / pause in your shape (a circle while it waits)
        Item {
            width: 44; height: 44; opacity: me.player ? 1 : 0.35
            Blob { anchors.fill: parent; kind: me.player && me.player.isPlaying ? Look.shape : "circle"; color: me.pal ? me.pal.primary : "#F6F5F4"
                scale: pm.pressed ? 0.86 : 1
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } } }
            MIcon { anchors.centerIn: parent; size: 24; name: me.player && me.player.isPlaying ? "pause" : "play_arrow"; glyph: me.player && me.player.isPlaying ? "\uf04c" : "\uf04b"; color: me.pal ? me.pal.inkOn : "#0d0d0d" }
            MouseArea { id: pm; anchors.fill: parent; enabled: me.player !== null; cursorShape: Qt.PointingHandCursor; onClicked: me.player.togglePlaying() }
        }
        Key { sym: "skip_next"; glyph: "\uf051"; onHit: me.player.next() }
    }
}
