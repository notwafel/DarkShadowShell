import Quickshell
import Quickshell.Io
import QtQuick

// Desktop widget "Music card": the cover, the song, a wavy line of how far it is and the buttons. The words button
// (or a click on the cover) opens it downwards: the lyrics run with the song, the line being sung bright in the
// middle (synced lyrics from LRCLIB through Lyrics, looked up only while it is open).
Item {
    id: mc
    property var pal: null
    property real bg: 1
    property bool running: true
    Instantiator { model: mc.running ? 1 : 0; delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }
    property bool open: false
    property real ex: open ? 1 : 0
    Behavior on ex { NumberAnimation { duration: 460; easing.type: Easing.BezierSpline; easing.bezierCurve: mc.open ? Look.emph : Look.accel } }
    readonly property real topH: 132
    readonly property real wordsH: 200
    readonly property real wantH: topH + wordsH * ex
    readonly property color fg: pal ? pal.fg : "#F6F5F4"
    readonly property color fg3: pal ? pal.fg3 : "#8a8a8f"
    readonly property color acc: pal ? pal.primary : "#9ec9bd"

    // ---- the lyrics (only while open)
    // V8.61: from Lyrics, as everywhere else (this one asked by itself, and did not hear that lyrics were turned on)
    LyricsUser { active: mc.open && mc.running }
    property var song: ({ art: "", title: "", artist: "", playing: false, frac: 0 })
    property var wordsState: ({ lines: [], plain: "", loading: false, cur: -1, note: "", off: false })
    readonly property var liveSong: running
        ? ({ art: Player.art, title: Player.title, artist: Player.artist, playing: Player.playing, frac: Player.frac }) : null
    readonly property var liveWords: running && open
        ? ({ lines: Lyrics.lines, plain: Lyrics.plain, loading: Lyrics.loading, cur: Lyrics.cur, note: Lyrics.note, off: Lyrics.lyOff }) : null
    onLiveSongChanged: if (liveSong !== null) song = liveSong
    onLiveWordsChanged: if (liveWords !== null) wordsState = liveWords

    Card { id: card; anchors.fill: parent; k: mc.bg; pal: mc.pal }

    // ---- the cover
    Item {
        id: cov
        x: 14; y: 14; width: mc.topH - 28; height: width
        ShapeImage { anchors.fill: parent; kind: "square"; source: mc.song.art; empty: mc.pal ? Qt.alpha(mc.pal.chip, Look.blur && !Look.flat ? 0.28 : 0.5) : "#402a2c30"; fallbackColor: mc.fg3 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mc.open = !mc.open }
    }
    // ---- the song
    Column {
        x: cov.x + cov.width + 16; y: 18
        width: mc.width - x - 18
        spacing: 2
        T { width: parent.width; elide: Text.ElideRight; text: mc.song.title; font.pixelSize: 16; font.weight: Font.DemiBold; color: mc.fg }
        T { width: parent.width; elide: Text.ElideRight; text: mc.song.artist; font.pixelSize: 12; color: mc.fg3 }
    }
    WavyLine {
        x: cov.x + cov.width + 14; y: 62
        width: mc.width - x - 18; height: 16
        value: mc.song.frac
        moving: false
        seekable: true
        color: mc.acc
        track: mc.pal ? mc.pal.track : Qt.rgba(1, 1, 1, 0.14)
        onMoved: function(v) { Player.seekTo(v) }
    }
    // ---- the buttons: words, back, play (a cookie that turns while it plays), next
    Row {
        id: btns
        anchors.right: parent.right; anchors.rightMargin: 14
        y: mc.topH - height - 14
        spacing: 6
        component Round: Item {
            id: rb
            property string icon: ""
            property int g: 0
            property bool on: false
            signal hit()
            width: 36; height: 36; anchors.verticalCenter: parent.verticalCenter
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : (rb.on ? 12 : width / 2); color: rb.on ? Qt.rgba(mc.acc.r, mc.acc.g, mc.acc.b, 0.28) : (mc.pal ? mc.pal.chip : Qt.rgba(1, 1, 1, 0.08))
                scale: rm.pressed ? 0.9 : (rm.containsMouse ? 1.06 : 1)
                Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } } }
            MIcon { anchors.centerIn: parent; size: 18; name: rb.icon; glyph: String.fromCodePoint(rb.g); color: rb.on ? mc.acc : mc.fg }
            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rb.hit() }
        }
        Round { icon: "lyrics"; g: 0xF0D3C; on: mc.open; onHit: mc.open = !mc.open }
        Round { icon: "skip_previous"; g: 0xF04AE; onHit: Player.prev() }
        Item {
            width: 46; height: 46
            Blob {
                anchors.fill: parent; kind: "cookie"; color: mc.acc
                scale: pm.pressed ? 0.9 : 1
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 2 } }

            }
            MIcon { anchors.centerIn: parent; size: 22; name: mc.song.playing ? "pause" : "play_arrow"; glyph: String.fromCodePoint(mc.song.playing ? 0xF03E4 : 0xF040A); color: mc.pal ? mc.pal.inkOn : "#10201c" }
            MouseArea { id: pm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Player.toggle() }
        }
        Round { icon: "skip_next"; g: 0xF04AD; onHit: Player.next() }
    }

    // ---- the words
    Item {
        id: words
        y: mc.topH; x: 22
        width: mc.width - 44; height: mc.wordsH * mc.ex - 14
        clip: true
        visible: mc.ex > 0.02
        opacity: Math.max(0, (mc.ex - 0.3) / 0.7)
        Rectangle { width: parent.width; height: 1; color: mc.pal ? mc.pal.track : Qt.rgba(1, 1, 1, 0.12); opacity: 0.6 }
        ListView {
            id: lv
            y: 8; width: parent.width; height: mc.wordsH - 30
            visible: mc.wordsState.lines.length > 0
            model: mc.wordsState.lines
            interactive: false
            spacing: 8
            currentIndex: Math.max(0, mc.wordsState.cur)
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: height / 2 - 14
            preferredHighlightEnd: height / 2 + 14
            highlightMoveDuration: 460
            delegate: T {
                width: lv.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: modelData[1] === "" ? "♪" : modelData[1]
                readonly property bool now: index === mc.wordsState.cur
                font.pixelSize: now ? 16 : 13
                font.weight: now ? Font.DemiBold : Font.Normal
                color: now ? mc.fg : mc.fg3
                opacity: now ? 1 : Math.max(0.2, 0.75 - Math.abs(index - mc.wordsState.cur) * 0.18)
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Behavior on font.pixelSize { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            }
        }
        Flickable {
            y: 8; width: parent.width; height: mc.wordsH - 30
            visible: mc.wordsState.lines.length === 0 && mc.wordsState.plain !== ""
            contentHeight: ptx.implicitHeight
            contentY: Math.max(0, (ptx.implicitHeight - height) * mc.song.frac)
            interactive: false
            T { id: ptx; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: mc.wordsState.plain; font.pixelSize: 13; lineHeight: 1.3; color: mc.fg3 }
        }
        Row {
            y: (mc.wordsH - 30) / 2; anchors.horizontalCenter: parent.horizontalCenter
            visible: mc.wordsState.lines.length === 0 && mc.wordsState.plain === ""
            spacing: 8
            Blob { width: 16; height: 16; kind: "cookie"; color: mc.fg3; anchors.verticalCenter: parent.verticalCenter
                RotationAnimator on rotation { from: 0; to: 360; duration: 1600; loops: Animation.Infinite; running: mc.running && mc.open && mc.wordsState.loading && parent.visible } }
            T { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 12; color: mc.fg3
                text: mc.wordsState.note
                MouseArea { anchors.fill: parent; enabled: mc.wordsState.off && !Look.locked; cursorShape: Qt.PointingHandCursor; onClicked: Lyrics.turnOn() } }
        }
    }
}
