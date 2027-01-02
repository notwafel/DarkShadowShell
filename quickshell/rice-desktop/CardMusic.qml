import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import QtQuick

// V8.10: the Music card of the bar: the player (the cover in your shape inside a wavy ring that is the song), all of the
// lyrics (a click on a line goes there), how loud every app is, the equalizer (CardEq.qml), and the sound itself, drawn.
Item {
    id: mp
    property var bp: null
    readonly property var ph: [player.implicitHeight, lyr.implicitHeight, mix.implicitHeight, eqp.implicitHeight, snd.implicitHeight]
    implicitHeight: ph[bp ? bp.tab : 0] || 260
    readonly property bool on: !!bp && bp.open
    Instantiator { model: mp.on ? 1 : 0; delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }
    LyricsUser { active: mp.on && (player.on || lyr.on) }
    // one after another as the card opens
    readonly property bool clippedReveal: bp && bp.clippedReveal === true
    readonly property bool decorate: !clippedReveal || bp.settled
    property real e: 0
    onOnChanged: { eA.stop(); if (on && !clippedReveal) { e = 0; eA.start() } }
    Component.onCompleted: if (on && !clippedReveal) eA.start()
    NumberAnimation { id: eA; target: mp; property: "e"; from: 0; to: 1; duration: 900 }
    function st(i) { if (clippedReveal) return 1; const p = Math.max(0, Math.min(1, (e - 0.18 - i * 0.07) / 0.5)); return 1 - Math.pow(1 - p, 3) }

    CardPage {
        id: player
        bp: mp.bp; nth: 0
        implicitHeight: Player.has ? btns.y + btns.height + 16 : cov.height
        height: implicitHeight
        Item {
            id: cov
            width: 148; height: 148
            opacity: mp.st(0); scale: 0.6 + 0.4 * mp.st(0); rotation: -30 * (1 - mp.st(0))
            WavyArc { anchors.fill: parent; value: Player.frac; moving: false; thick: 4; color: mp.bp.acc; track: Qt.rgba(mp.bp.acc.r, mp.bp.acc.g, mp.bp.acc.b, 0.2) }
            ShapeImage { anchors.centerIn: parent; width: 116; height: 116; kind: Look.shape; source: Player.art; empty: mp.bp.cont; fallbackColor: mp.bp.inkCont }
        }
        Column {
            x: cov.width + 18; width: parent.width - x; anchors.verticalCenter: cov.verticalCenter; spacing: 5
            opacity: mp.st(1); transform: Translate { x: (1 - mp.st(1)) * 26 }
            Row { spacing: 6
                Repeater { model: Player.has ? [Player.p.identity || Tr.t("Music")] : []
                    Rectangle { required property string modelData; height: 24; width: idt.implicitWidth + 34; radius: Look.sq ? 0 : Look.rk * 12; color: mp.bp.cont
                        Row { x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            Repeater { model: [6, 11, 8]; Rectangle { required property int modelData; width: 2.5; radius: 1.2; anchors.bottom: parent.bottom; color: mp.bp.acc; height: modelData } } }
                        Text { id: idt; x: 26; anchors.verticalCenter: parent.verticalCenter; text: modelData; color: mp.bp.inkCont; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.DemiBold } } } }
            Text { width: parent.width; text: Player.title; color: mp.bp.fg; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; font.family: Fonts.main; font.pixelSize: 20; font.weight: Font.Bold; lineHeight: 0.95 }
            Text { width: parent.width; text: Player.artist; color: mp.bp.dim; elide: Text.ElideRight; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
            Text { width: parent.width; visible: Player.album !== ""; text: Player.album; color: mp.bp.dim; opacity: 0.7; elide: Text.ElideRight; font.family: Fonts.main; font.pixelSize: 11 }
        }
        // the line that is sung now; a click opens all of them
        Item {
            visible: Player.has; y: 156; width: parent.width; height: 38
            opacity: mp.st(2)
            LyricLine { anchors.fill: parent; visible: Player.has && Lyrics.lines.length > 0; size: 17; minSize: 12; maxRows: 1; lift: 12; sung: mp.bp.acc; dim: Qt.rgba(mp.bp.fg.r, mp.bp.fg.g, mp.bp.fg.b, 0.34); live: mp.on && player.on }
            MouseArea { anchors.fill: parent; enabled: Lyrics.lines.length > 0; cursorShape: Qt.PointingHandCursor; onClicked: mp.bp.setTab(1) }
        }
        Item {
            visible: Player.has; y: 200; width: parent.width; height: 22
            opacity: mp.st(3)
            Text { id: tA; x: 2; anchors.verticalCenter: parent.verticalCenter; text: Player.clock(Player.pos); color: mp.bp.dim; font.family: Fonts.numbers; font.pixelSize: 11 }
            WavyLine { anchors { left: tA.right; leftMargin: 10; right: tB.left; rightMargin: 10; verticalCenter: parent.verticalCenter } height: 20; value: Player.frac; moving: false; seekable: true
                color: mp.bp.acc; track: Qt.rgba(mp.bp.acc.r, mp.bp.acc.g, mp.bp.acc.b, 0.2); onMoved: function(v) { Player.seekTo(v) } }
            Text { id: tB; anchors.right: parent.right; anchors.rightMargin: 2; anchors.verticalCenter: parent.verticalCenter; text: Player.clock(Player.length); color: mp.bp.dim; font.family: Fonts.numbers; font.pixelSize: 11 }
        }
        // the buttons share one row: the one you press takes room from the others
        Row {
            id: btns
            visible: Player.has
            y: 240; spacing: 8; width: parent.width
            opacity: mp.st(4); transform: Translate { y: (1 - mp.st(4)) * 18 }
            property int hot: -1
            readonly property var w: { const b = [1, 1.25, 2.1, 1.25, 1]; if (hot >= 0) for (let i = 0; i < 5; i++) b[i] += i === hot ? 0.42 : -0.105; const s = b.reduce(function(a, c) { return a + c }, 0); return b.map(function(x) { return x / s * (btns.width - 32) }) }
            readonly property bool shuf: Player.has && Player.p.shuffleSupported && Player.p.shuffle
            readonly property int loop: Player.has && Player.p.loopSupported ? Player.p.loopState : 0
            Btn { nth: 0; icon: "shuffle"; lit: btns.shuf; dimmed: !(Player.has && Player.p.shuffleSupported && Player.p.canControl); onHit: if (!dimmed) Player.p.shuffle = !Player.p.shuffle }
            Btn { nth: 1; icon: "skip_previous"; onHit: Player.prev() }
            Btn { nth: 2; icon: Player.playing ? "pause" : "play_arrow"; strong: true; onHit: Player.toggle() }
            Btn { nth: 3; icon: "skip_next"; onHit: Player.next() }
            Btn { nth: 4; icon: btns.loop === MprisLoopState.Track ? "repeat_one" : "repeat"; lit: btns.loop !== MprisLoopState.None && Player.has; dimmed: !(Player.has && Player.p.loopSupported && Player.p.canControl)
                onHit: if (!dimmed) Player.p.loopState = btns.loop === MprisLoopState.None ? MprisLoopState.Playlist : (btns.loop === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None) }
        }
    }
    CardPage {
        id: lyr
        bp: mp.bp; nth: 1
        implicitHeight: 300; height: implicitHeight
        readonly property bool synced: Player.has && Lyrics.lines.length > 0
        ListView {
            id: lv
            anchors.fill: parent; visible: lyr.synced; clip: true; spacing: 2
            model: lyr.synced ? Lyrics.lines.length : 0
            // the line stays in the middle; your own scrolling holds that for a moment
            property bool held: false
            Timer { id: heldT; interval: 3500; onTriggered: { lv.held = false; lv.follow() } }
            onMovementStarted: { held = true; heldT.stop() }
            onMovementEnded: heldT.restart()
            SmoothWheel { id: lvW; flick: lv; step: 100; onUsed: { lv.held = true; heldT.restart(); go.stop() } }
            NumberAnimation { id: go; target: lv; property: "contentY"; duration: Look.ms(620); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph }
            function follow() {
                if (held || !lyr.on || Lyrics.cur < 0) return
                const at = contentY; go.stop(); lvW.stop(); positionViewAtIndex(Lyrics.cur, ListView.Center); const to = contentY; contentY = at
                if (Math.abs(to - at) < 1) return
                go.from = at; go.to = to; go.start()
            }
            Connections { target: Lyrics; function onCurChanged() { lv.follow() } }
            Connections { target: lyr; function onOnChanged() { if (lyr.on) Qt.callLater(lv.follow) } }
            topMargin: 110; bottomMargin: 110
            delegate: Item {
                id: ln
                required property int index
                readonly property bool cur: Lyrics.cur === index
                width: lv.width; height: tx.implicitHeight + 14
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 16; color: mp.bp.chip; opacity: lm.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
                Text { id: tx; x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap; text: Lyrics.textAt(ln.index) || "♪"
                    color: ln.cur ? mp.bp.acc : mp.bp.fg; opacity: ln.cur ? 1 : Math.max(0.22, 0.62 - 0.1 * Math.abs(ln.index - Lyrics.cur)); font.family: Fonts.main; font.pixelSize: 18; font.weight: Font.Bold
                    transformOrigin: Item.Left; scale: ln.cur ? 1 : 0.9
                    Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutBack } } Behavior on opacity { NumberAnimation { duration: 300 } } Behavior on color { ColorAnimation { duration: 260 } } }
                MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (Player.length > 0) Player.seekTo(Lyrics.startAt(ln.index) / Player.length) }
            }
        }
        Flickable { id: plainF; anchors.fill: parent; visible: Player.has && !lyr.synced && Lyrics.plain !== ""; clip: true; contentHeight: ptx.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            SmoothWheel { flick: plainF }
            Text { id: ptx; width: parent.width; wrapMode: Text.WordWrap; text: Lyrics.plain; color: mp.bp.fg; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.Medium; lineHeight: 1.35 } }
        Empty { visible: !lyr.synced && Lyrics.plain === ""; icon: "lyrics"; busy: Lyrics.loading
            text: Lyrics.note
            // the songs' names go to lrclib.net, so it asks once
            Rectangle { visible: Lyrics.lyOff && Player.has && !Lyrics.loading; anchors.horizontalCenter: parent.horizontalCenter; width: onTx.implicitWidth + 44; height: 40; radius: Look.sq ? 0 : Look.rk * (onM.pressed ? 12 : 20); color: mp.bp.acc
                Behavior on radius { NumberAnimation { duration: 160 } }
                Text { id: onTx; anchors.centerIn: parent; text: Tr.t("Turn on lyrics"); color: mp.bp.ink; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                MouseArea { id: onM; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Lyrics.turnOn() } } }
    }
    CardPage {
        id: mix
        bp: mp.bp; nth: 2
        readonly property var apps: Pipewire.nodes.values.filter(function(n) { return Vol.isApp(n) }).slice(0, 4)
        PwObjectTracker { objects: mix.on && mp.on ? mix.apps.concat(mp.bp.sink ? [mp.bp.sink] : []) : [] }
        implicitHeight: Math.max(2, 1 + apps.length) * 64 - 8; height: implicitHeight
        Column { width: parent.width; spacing: 8
            VRow { node: mp.bp.sink; name: Tr.t("Everything"); icon: "volume_up"; main: true }
            Repeater { model: mix.apps
                VRow { required property var modelData; node: modelData; name: (modelData.properties && modelData.properties["application.name"]) || modelData.nickname || modelData.name || "?"; icon: "apps" } }
            Text { visible: mix.apps.length === 0; width: parent.width; height: 56; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: Tr.t("No app is playing anything"); color: mp.bp.dim; font.family: Fonts.main; font.pixelSize: 13 }
        }
    }
    CardEq { id: eqp; bp: mp.bp; nth: 3; live: on && mp.on }
    CardPage {
        id: snd
        bp: mp.bp; nth: 4
        implicitHeight: 260; height: implicitHeight
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 30; color: mp.bp.chip }
        Item {
            id: rays
            anchors.centerIn: parent; width: 236; height: 236
            visible: Player.playing
            readonly property bool listening: snd.on && mp.on && Player.playing && mp.decorate && !Look.locked
            CavaUser { active: rays.listening }
            property var lv: []
            property double sampledAt: 0
            Connections { target: CavaFeed; enabled: rays.listening
                function onFrame() {
                    const now = Date.now()
                    if (now - rays.sampledAt < 55) return
                    rays.sampledAt = now
                    const p = CavaFeed.bands; if (p.length < 16) return
                    const n = 24, o = [], use = p.length * 0.75
                    for (let i = 0; i < n; i++) { const a = Math.floor(use * Math.pow(i / n, 1.5)), b = Math.max(a + 1, Math.floor(use * Math.pow((i + 1) / n, 1.5))); let s = 0; for (let k = a; k < b; k++) s += p[k]; o.push(Math.min(44, Math.round(44 * s / (b - a) / 100))) }
                    if (o.some((v, i) => v !== (rays.lv[i] || 0))) rays.lv = o
                } }
            // the notes around the cover: the low ones at the bottom, mirrored on both sides
            Repeater { model: 48
                Rectangle { required property int index
                    readonly property int i: index < 24 ? index : 47 - index
                    readonly property real v: rays.lv[i] || 0
                    width: 5; height: 6 + v; radius: 2.5; color: Qt.tint(mp.bp.acc, Qt.rgba(1, 1, 1, 0.35 * i / 24)); antialiasing: true
                    x: rays.width / 2 - 2.5; y: rays.height / 2 - 70 - height
                    transform: Rotation { origin.x: 2.5; origin.y: 70 + height; angle: 180 + (index + 0.5) * 7.5 } } }
            ShapeImage { anchors.centerIn: parent; width: 122; height: 122; kind: "circle"; source: Player.art; empty: mp.bp.cont; fallbackColor: mp.bp.inkCont }
        }
        Empty { visible: !Player.playing; icon: "equalizer"; text: Tr.t("Play something to see it") }
    }

    component Empty: Column {
        id: empty
        property string icon: ""
        property alias text: et.text
        property bool busy: false
        anchors.centerIn: parent; spacing: 12
        Item { anchors.horizontalCenter: parent.horizontalCenter; width: 74; height: 74
            Blob { anchors.fill: parent; kind: Look.shape; color: mp.bp.cont; SlowSpin { turn: 360; period: empty.busy ? 2400 : 40000; running: empty.visible && mp.on } }
            MIcon { anchors.centerIn: parent; size: 30; name: parent.parent.icon; glyph: ""; color: mp.bp.inkCont } }
        Text { id: et; anchors.horizontalCenter: parent.horizontalCenter; color: mp.bp.dim; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
    }
    component VRow: Rectangle {
        id: vr
        property var node: null
        property string name: ""
        property string icon: ""
        property bool main: false
        readonly property real vol: Vol.of(node)
        readonly property bool muted: !!node && !!node.audio && node.audio.muted
        width: parent.width; height: 56; radius: Look.sq ? 0 : Look.rk * 28; color: mp.bp.chip; clip: true
        Rectangle { height: parent.height; radius: parent.radius; color: vr.main ? mp.bp.acc : mp.bp.cont; opacity: vr.muted ? 0.35 : 1; width: Math.max(56, parent.width * Math.min(1, vr.vol)); Behavior on width { enabled: !vm.pressed; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } } }
        MIcon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 20; name: vr.muted ? "volume_off" : vr.icon; glyph: ""; color: vr.main ? mp.bp.ink : mp.bp.inkCont }
        Text { x: 68; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 142; elide: Text.ElideRight; text: vr.name; color: vr.main && vr.vol > 0.4 ? mp.bp.ink : mp.bp.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
        Text { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; text: Math.round(vr.vol * 100) + "%"; color: vr.main && vr.vol > 0.93 ? mp.bp.ink : mp.bp.fg; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold }
        MouseArea { id: vm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            function set(x) { if (vr.node && vr.node.audio) { Vol.set(vr.node, Math.max(0, Math.min(1, x / width))) } }
            property real x0: 0
            property bool moved: false
            onPressed: function(m) { x0 = m.x; moved = false }
            onPositionChanged: function(m) { if (moved || Math.abs(m.x - x0) > 4) { moved = true; set(m.x) } }
            onClicked: function(m) { if (moved) return; if (m.x < 52) { if (vr.node && vr.node.audio) vr.node.audio.muted = !vr.muted } else set(m.x) }
            onWheel: function(e) { Vol.nudge(vr.node, Look.notches(e) * 0.04) } }
    }
    component Btn: Item {
        id: b
        property int nth: 0
        property string icon: ""
        property bool strong: false
        property bool lit: false
        property bool dimmed: false
        signal hit()
        width: btns.w[nth]; height: 54
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
        opacity: dimmed ? 0.4 : 1
        Rectangle {
            anchors.fill: parent
            radius: Look.sq ? 0 : Look.rk * ((bm.pressed ? 14 : (b.strong ? (Player.playing ? 18 : 27) : (b.lit ? 18 : 27))))
            Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            color: b.strong ? mp.bp.acc : (b.lit ? mp.bp.cont : (bm.containsMouse && !b.dimmed ? mp.bp.cont : mp.bp.chip))
            Behavior on color { ColorAnimation { duration: 160 } }
        }
        MIcon { anchors.centerIn: parent; size: b.strong ? 28 : 21; name: b.icon; glyph: ""; filled: b.strong; color: b.strong ? mp.bp.ink : (b.lit ? mp.bp.acc : mp.bp.fg) }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPressed: btns.hot = b.nth; onReleased: btns.hot = -1; onCanceled: btns.hot = -1; onClicked: { Sfx.play("click"); b.hit() } }
    }
}
