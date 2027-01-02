import Quickshell
import QtQuick

// V10: more looks for the music and the big words (Looks.js has their names).
LookBase {
    id: w
    parts: ({ "media-vinyl": vinyl, "media-cassette": cassette, "media-cover": cover, "media-ring": mring, "media-pill": mpill, "words-line": wline, "words-stack": wstack, "words-card": wcard })
    component Btn: LookBtn { of: w }
    component Num: T { kind: "number"; color: w.fg; font.weight: Font.Bold }
    Instantiator { model: w.running && w.wid === "media" ? 1 : 0; delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }
    LyricsUser { active: w.wid === "words" && w.running && !Look.covered }
    component Keys3: Row { id: k3; property real s: 40; property bool strong: true; spacing: s * 0.2
        Btn { width: k3.s * 0.86; height: width; anchors.verticalCenter: parent.verticalCenter; sign: "skip_previous"; can: Player.has; onHit: Player.prev() }
        Btn { width: k3.s * 1.16; height: width; main: k3.strong; can: Player.has; sign: Player.playing ? "pause" : "play_arrow"; onHit: Player.toggle() }
        Btn { width: k3.s * 0.86; height: width; anchors.verticalCenter: parent.verticalCenter; sign: "skip_next"; can: Player.has; onHit: Player.next() } }
    component Art: RoundImage { fallback: ""; fallbackBackground: w.chip; source: Player.art
        MIcon { anchors.centerIn: parent; visible: Player.art === ""; size: parent.width * 0.4; name: "music_note"; glyph: ""; color: w.fg2 } }

    // ---------- a record: the cover is its label, the arm comes over it while it plays ----------
    Component { id: vinyl; Item { implicitWidth: 300; implicitHeight: 372
        Item { id: disc; x: 6; y: 6; width: 262; height: 262
            Rectangle { anchors.fill: parent; radius: 131; color: "#121214" }
            Repeater { model: 7; Rectangle { required property int index; anchors.centerIn: parent; width: 248 - index * 19; height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, index % 2 ? 0.05 : 0.1) } }
            Rectangle { x: 131 - 3; y: 10; width: 6; height: 34; radius: 3; color: Qt.rgba(1, 1, 1, 0.12) } Rectangle { x: 131 - 3; y: 218; width: 6; height: 34; radius: 3; color: Qt.rgba(1, 1, 1, 0.12) }
            Art { anchors.centerIn: parent; width: 112; height: 112; cornerRadius: 56; fallbackBackground: w.acc }
            Rectangle { anchors.centerIn: parent; width: 13; height: 13; radius: 6.5; color: "#121214"; border.width: 2; border.color: Qt.rgba(1, 1, 1, 0.25) }
            SlowSpin { turn: 360; period: 5200; running: w.live && Player.playing } }
        // the arm
        Item { x: 268; y: 26; rotation: Player.playing ? 21 + 14 * Player.frac : 0; Behavior on rotation { NumberAnimation { duration: Look.ms(900); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            Rectangle { x: -4; y: 0; width: 8; height: 150; radius: 4; color: w.light ? "#8d8f96" : "#d6d8de" } Rectangle { x: -9; y: 142; width: 18; height: 32; radius: 6; color: w.acc } Rectangle { x: -15; y: -15; width: 30; height: 30; radius: 15; color: w.acc2 } }
        T { x: 6; y: 284; width: 168; elide: Text.ElideRight; text: Player.title; font.pixelSize: 19; font.weight: Font.Bold; color: w.fg } T { x: 6; y: 310; width: 168; elide: Text.ElideRight; text: Player.has ? Player.artist : Tr.t("Start some music"); font.pixelSize: 14; color: w.fg2 }
        Keys3 { anchors.right: parent.right; y: 288; s: 34 } WavyLine { x: 4; y: 342; width: 292; height: 22; thick: 6; handle: false; seekable: Player.length > 0; moving: Player.playing && w.live; value: Player.frac; color: w.acc; track: w.track; onMoved: function(v) { Player.seekTo(v) } } } }

    // ---------- a cassette: the tape goes from one reel to the other ----------
    Component { id: cassette; Item { implicitWidth: 380; implicitHeight: 246
        Rectangle { width: 380; height: 246; radius: Look.sq ? 0 : Look.rk * 26; color: w.acc }
        Repeater { model: 4; Rectangle { required property int index; x: index % 2 ? 358 : 12; y: index > 1 ? 224 : 12; width: 10; height: 10; radius: 5; color: w.a(w.ink, 0.35) } }
        Rectangle { x: 30; y: 24; width: 320; height: 150; radius: Look.sq ? 0 : Look.rk * 18; color: w.light ? "#ffffff" : "#f4f1ea"
            T { x: 18; y: 12; width: 284; elide: Text.ElideRight; text: Player.title; font.pixelSize: 18; font.weight: Font.Bold; color: "#1d1c1a" } T { x: 18; y: 36; width: 284; elide: Text.ElideRight; text: Player.has ? Player.artist : Tr.t("Start some music"); font.pixelSize: 13; color: "#6a665e" }
            Rectangle { x: 18; y: 60; width: 284; height: 2; color: w.acc2; opacity: 0.6 }
            Rectangle { x: 50; y: 74; width: 220; height: 64; radius: Look.sq ? 0 : Look.rk * 32; color: "#1a1a1d"
                Repeater { model: 2; Item { id: rl; required property int index; readonly property real full: index ? Player.frac : 1 - Player.frac; x: index ? 156 : 0; width: 64; height: 64
                    Rectangle { anchors.centerIn: parent; width: 36 + 26 * rl.full; height: width; radius: width / 2; color: "#4a3a30"; Behavior on width { NumberAnimation { duration: 900 } } }
                    Item { anchors.centerIn: parent; width: 30; height: 30; Blob { anchors.fill: parent; kind: "cookie6"; color: "#f4f1ea" } Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 4.5; color: "#1a1a1d" } SlowSpin { turn: -360; period: 3600; running: w.live && Player.playing } } } }
                Rectangle { x: 74; y: 16; width: 72; height: 32; radius: 7; color: "#2b2b30"; Num { anchors.centerIn: parent; text: Player.clock(Player.pos); font.pixelSize: 15; color: "#f4f1ea" } } } }
        Rectangle { x: 78; y: 190; width: 224; height: 56; topLeftRadius: Look.sq ? 0 : Look.rk * 20; topRightRadius: topLeftRadius; color: w.a(w.ink, 0.16) }
        Row { anchors.horizontalCenter: parent.horizontalCenter; y: 197; spacing: 10
            Repeater { model: [["skip_previous", 0], [Player.playing ? "pause" : "play_arrow", 1], ["skip_next", 2]]; Btn { required property var modelData; width: 40; height: 40; sign: modelData[0]; can: Player.has; tint: w.a(w.ink, modelData[1] === 1 ? 1 : 0.14); paint: modelData[1] === 1 ? w.acc : w.ink; onHit: modelData[1] === 0 ? Player.prev() : modelData[1] === 1 ? Player.toggle() : Player.next() } } } } }

    // ---------- only the cover ----------
    // the whole card is the cover: the song at the bottom, a round button, and a thin line that fills as it plays
    Component { id: cover; Item { id: cv; implicitWidth: 280; implicitHeight: 280
        readonly property bool mist: !!Look.sk && Look.sk.glass === true
        readonly property real r: Look.sq ? 0 : Look.rk * (mist ? 30 : 44)
        Art { anchors.fill: parent; cornerRadius: cv.mist ? 30 : 44; fallbackBackground: w.soft }
        Rectangle { anchors.fill: parent; radius: cv.r; gradient: Gradient { GradientStop { position: 0.45; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.74) } } }
        Rectangle { visible: cv.mist; anchors.fill: parent; radius: cv.r; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.16) }
        T { x: 22; y: 202; width: 166; elide: Text.ElideRight; text: Player.title; font.pixelSize: 18; font.weight: Font.Bold; color: "white" } T { x: 22; y: 227; width: 166; elide: Text.ElideRight; text: Player.has ? Player.artist : Tr.t("Start some music"); font.pixelSize: 13; color: Qt.rgba(1, 1, 1, 0.8) }
        Item { x: 200; y: 192; width: 60; height: 60; Blob { anchors.fill: parent; kind: Player.playing && !cv.mist ? Look.shape : "circle"; color: cv.mist ? Qt.rgba(0.09, 0.1, 0.11, 0.66) : w.acc; scale: cvm.pressed ? 0.88 : cvm.containsMouse ? 1.06 : 1; Behavior on scale { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } } SlowSpin { turn: 360; period: 16000; running: w.live && Player.playing && !cv.mist } }
            MIcon { anchors.centerIn: parent; size: 30; name: Player.playing ? "pause" : "play_arrow"; glyph: ""; color: cv.mist ? "white" : w.ink } MouseArea { id: cvm; anchors.fill: parent; hoverEnabled: true; enabled: Player.has; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); Player.toggle() } } }
        Rectangle { visible: Player.has; x: 22; y: 260; width: 236; height: 4; radius: Look.sq ? 0 : Look.rk * 2; color: Qt.rgba(1, 1, 1, 0.26)
            Rectangle { width: Math.max(4, parent.width * Math.max(0, Math.min(1, Player.frac))); height: 4; radius: parent.radius; color: "white" } } } }

    Component { id: mring; Item { implicitWidth: 250; implicitHeight: 344
        WavyArc { width: 250; height: 250; thick: 10; waves: 22; moving: Player.playing && w.live; value: Math.max(0.01, Player.frac); color: w.acc; track: w.track }
        Art { x: 27; y: 27; width: 196; height: 196; cornerRadius: 98; fallbackBackground: w.soft }
        MouseArea { x: 27; y: 27; width: 196; height: 196; enabled: Player.has; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); Player.toggle() } }
        T { y: 262; width: 250; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Player.title; font.pixelSize: 20; font.weight: Font.Bold; color: w.fg } T { y: 289; width: 250; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Player.has ? Player.artist : Tr.t("Start some music"); font.pixelSize: 14; color: w.fg2 }
        Num { y: 316; width: 250; horizontalAlignment: Text.AlignHCenter; text: Player.clock(Player.pos) + "  /  " + Player.clock(Player.length); font.pixelSize: 13; font.weight: Font.Medium; color: w.dim } } }
    Component { id: mpill; Item { implicitWidth: 430; implicitHeight: 76
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 38; color: w.soft }
        Art { id: pa; x: 8; y: 8; width: 60; height: 60; cornerRadius: 30; SlowSpin { turn: 360; period: 9000; running: w.live && Player.playing } }
        T { x: 82; y: 14; width: 190; elide: Text.ElideRight; text: Player.title; font.pixelSize: 16; font.weight: Font.Bold; color: w.fg } T { x: 82; y: 34; width: 190; elide: Text.ElideRight; text: Player.has ? Player.artist : Tr.t("Start some music"); font.pixelSize: 12; color: w.fg2 }
        WavyLine { x: 80; y: 52; width: 194; height: 14; thick: 4; handle: false; moving: Player.playing && w.live; value: Player.frac; color: w.acc; track: w.track }
        Keys3 { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; s: 40 } } }

    // ---------- the words ----------
    readonly property bool sample: Look.editHost !== null && Lyrics.lines.length === 0
    readonly property bool sings: Player.has && Lyrics.lines.length > 0
    function line(i) { return sample ? [Tr.t("The words of your song, big"), Tr.t("and the next line below"), ""][Math.max(0, i)] || "" : Lyrics.textAt(Lyrics.cur + i) || "" }
    component Words: Item { id: wo; opacity: w.sings || w.sample ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 500 } } }
    Component { id: wline; Words { implicitWidth: 640; implicitHeight: 66
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(640, lt.implicitWidth + 78); height: 66; radius: Look.sq ? 0 : Look.rk * 33; color: w.soft; Behavior on width { NumberAnimation { duration: Look.ms(460); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            MIcon { x: 20; anchors.verticalCenter: parent.verticalCenter; size: 23; name: "music_note"; glyph: ""; color: w.acc }
            T { id: lt; x: 52; width: parent.width - 78; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: w.line(0) || "♪"; font.pixelSize: 21; font.weight: Font.Bold; color: w.fg } } } }
    Component { id: wstack; Words { implicitWidth: 720; implicitHeight: 220
        Column { width: 720; spacing: 6
            T { width: 720; elide: Text.ElideRight; text: w.sample ? "" : w.line(-1); font.pixelSize: 24; font.weight: Font.DemiBold; color: w.a(w.fg, 0.4) }
            T { width: 720; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; lineHeight: 0.95; text: w.line(0) || "♪"; font.family: Fonts.title; font.pixelSize: 48; font.weight: Font.Black; color: w.acc }
            T { width: 720; elide: Text.ElideRight; text: w.line(1); font.pixelSize: 24; font.weight: Font.DemiBold; color: w.a(w.fg, 0.65) } } } }
    Component { id: wcard; Words { implicitWidth: 520; implicitHeight: 176
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Art { x: 18; y: 18; width: 140; height: 140; cornerRadius: 26 }
        LyricLine { visible: !w.sample; x: 178; y: 22; width: 322; height: 96; size: 29; minSize: 17; maxRows: 3; align: Text.AlignLeft; sung: w.acc; dim: w.a(w.fg, 0.92); family: Fonts.title; live: w.live }
        T { visible: w.sample; x: 178; y: 24; width: 322; wrapMode: Text.WordWrap; text: w.line(0); font.family: Fonts.title; font.pixelSize: 29; font.weight: Font.ExtraBold; color: w.acc }
        T { x: 178; y: 136; width: 322; elide: Text.ElideRight; text: w.line(1); font.pixelSize: 15; color: w.fg2 } } }
}
