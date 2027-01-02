import QtQuick
import QtQuick.Shapes
import Quickshell.Services.Pipewire

// V9.1.6: the Equalizer page of the Music card: the curve is a rope over ten bands. Pull it anywhere: the nearest band comes
// along; go sideways and you draw it. The wheel moves a band by half a dB, a double click puts it back. Behind it the music.
CardPage {
    id: pg
    property bool live: false                   // the card is open on this page
    implicitHeight: 346; height: implicitHeight
    onLiveChanged: if (live) Eq.ask()
    Component.onCompleted: if (live) Eq.ask()
    readonly property color line: Eq.on ? bp.acc : bp.dim

    // what is drawn: it swings over to another curve, and follows your hand at once
    property var shown: Eq.gains
    property var from: Eq.gains
    property var goal: Eq.gains
    property real k: 1
    function mix() { const o = []; for (let i = 0; i < 10; i++) o.push(from[i] + (goal[i] - from[i]) * k); shown = o }
    onKChanged: mix()
    NumberAnimation { id: swing; target: pg; property: "k"; from: 0; to: 1; duration: Look.ms(520); easing.type: Easing.OutBack; easing.overshoot: 1.1 * Look.give }
    readonly property var want: Eq.gains
    onWantChanged: { if (drag.band >= 0 || same(want, goal)) return; swing.stop(); from = shown.slice(); goal = want; if (live) swing.start(); else { k = 0; k = 1 } }
    function same(a, b) { for (let i = 0; i < 10; i++) if (Math.abs(a[i] - b[i]) > 0.04) return false; return true }
    function now(i, v) { swing.stop(); const g = shown.slice(); g[i] = v; from = g; goal = g; shown = g }

    // ---------- where the sound goes, and the switch ----------
    Item {
        width: parent.width; height: 50
        Item { width: 50; height: 50
            Blob { anchors.fill: parent; kind: Look.shape; color: Eq.on ? pg.bp.acc : pg.bp.cont; Behavior on color { ColorAnimation { duration: 240 } }
                SlowSpin { turn: 360; period: 30000; running: pg.live && Eq.on } }
            MIcon { anchors.centerIn: parent; size: 22; name: "instant_mix"; glyph: ""; color: Eq.on ? pg.bp.ink : pg.bp.inkCont } }
        Column { x: 62; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 116; spacing: 1
            Text { width: parent.width; elide: Text.ElideRight; text: Tr.t("Equalizer"); color: pg.bp.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.Bold }
            Text { width: parent.width; elide: Text.ElideRight; color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium
                readonly property var s: Pipewire.defaultAudioSink
                text: !Eq.ok ? Tr.t(Eq.why) : (s ? (s.nickname || s.description || s.name) : Tr.t("No speakers")) } }
        // hold it: how it sounds without
        Rectangle { visible: Eq.ok; opacity: Eq.on ? 1 : 0.35; anchors.right: sw.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: Look.sq ? 0 : Look.rk * (cmp.pressed ? 11 : 19); color: cmp.pressed ? pg.bp.acc : (cmp.containsMouse ? pg.bp.cont : pg.bp.chip)
            Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 140 } }
            MIcon { anchors.centerIn: parent; size: 19; name: "hearing"; glyph: ""; color: cmp.pressed ? pg.bp.ink : pg.bp.fg }
            MouseArea { id: cmp; anchors.fill: parent; hoverEnabled: true; enabled: Eq.on; cursorShape: Qt.PointingHandCursor
                onPressed: Eq.hear(Eq.presets.flat); onReleased: Eq.hear(Eq.gains); onCanceled: Eq.hear(Eq.gains) }
            ToolTipLite { show: cmp.containsMouse && !cmp.pressed; text: Tr.t("Hold: without it"); pal: pg.bp.pal; anchors.horizontalCenterOffset: -30 } }
        CardSwitch { id: sw; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; bp: pg.bp; on: Eq.on; opacity: Eq.ok ? 1 : 0.35; onFlipped: Eq.turn(!Eq.on) }
    }

    // ---------- the curve ----------
    Rectangle {
        id: pad
        y: 58; width: parent.width; height: 170; radius: Look.sq ? 0 : Look.rk * 26; color: pg.bp.chip; clip: true
        readonly property real x0: 24
        readonly property real step: (width - 2 * x0) / 9
        readonly property real mid: 72
        readonly property real per: 4.9            // pixels a dB
        function xOf(i) { return x0 + i * step }
        function yOf(v) { return mid - v * per }
        // the music behind it
        CavaUser { active: pg.live && Player.playing }
        property var lv: []
        Connections { target: CavaFeed; enabled: pg.live
            function onFrame() {
                const p = CavaFeed.bands; if (p.length < 16) return
                const o = []; for (let i = 0; i < 28; i++) { const a = Math.floor(i / 28 * p.length), b = Math.max(a + 1, Math.floor((i + 1) / 28 * p.length)); let s = 0; for (let j = a; j < b; j++) s += p[j]; o.push(Math.min(1, s / (b - a) / 100)) }
                pad.lv = o
            }
            function onBandsChanged() { if (CavaFeed.bands.length === 0) pad.lv = [] } }
        Repeater { model: 28
            Rectangle { required property int index; x: 12 + index * (pad.width - 24) / 28 + 2; width: (pad.width - 24) / 28 - 4; radius: Look.sq ? 0 : Look.rk * width / 2; anchors.bottom: parent.bottom; anchors.bottomMargin: 26
                height: (pad.lv[index] || 0) * 108; color: pg.bp.acc; opacity: 0.16; Behavior on height { NumberAnimation { duration: 80 } } } }
        // the middle: nothing changed
        Repeater { model: 24; Rectangle { required property int index; x: 14 + index * (pad.width - 28) / 24; y: pad.mid - 0.5; width: 6; height: 1.5; radius: 1; color: pg.bp.dim; opacity: 0.4 } }

        // the rope through the ten points (Catmull-Rom), a little further out at both ends
        readonly property var rope: {
            const g = pg.shown, o = [], n = 10
            function at(i) { return g[Math.max(0, Math.min(n - 1, i))] }
            o.push(Qt.point(0, yOf(g[0])))
            for (let i = 0; i < n - 1; i++) for (let j = 0; j < 8; j++) {
                const t = j / 8, a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2)
                o.push(Qt.point(xOf(i) + t * step, yOf(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t))))
            }
            o.push(Qt.point(xOf(9), yOf(g[9]))); o.push(Qt.point(width, yOf(g[9])))
            return o
        }
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; opacity: Eq.ok ? 1 : 0.4
            ShapePath { strokeWidth: -1; fillColor: Qt.rgba(pg.line.r, pg.line.g, pg.line.b, Eq.on ? 0.17 : 0.07)
                PathPolyline { path: pad.rope.concat([Qt.point(pad.width, pad.mid), Qt.point(0, pad.mid), pad.rope[0]]) } }
            ShapePath { strokeWidth: 3.5; strokeColor: pg.line; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap
                PathPolyline { path: pad.rope } }
        }
        Repeater { model: 10
            Item {
                id: kn
                required property int index
                readonly property bool hot: drag.band === index || (drag.band < 0 && drag.over === index)
                x: pad.xOf(index); y: pad.yOf(pg.shown[index])
                Rectangle { anchors.centerIn: parent; width: kn.hot ? 20 : 10; height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: kn.hot ? pg.line : pg.bp.chip; border.width: kn.hot ? 0 : 3; border.color: pg.line
                    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.2 } } }
                // how much, in a small drop beside the point
                Rectangle { visible: opacity > 0.01; opacity: kn.hot ? 1 : 0; scale: kn.hot ? 1 : 0.5; Behavior on opacity { NumberAnimation { duration: 140 } } Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                    width: vt.implicitWidth + 16; height: 24; radius: Look.sq ? 0 : Look.rk * 12; color: pg.bp.acc; readonly property bool high: kn.y < 44; x: high ? (kn.x + 22 + width < pad.width ? 20 : -20 - width) : Math.max(6 - kn.x, Math.min(pad.width - 6 - width - kn.x, -width / 2)); y: high ? -12 : -40
                    Text { id: vt; anchors.centerIn: parent; text: (pg.shown[kn.index] > 0.04 ? "+" : "") + (Math.round(pg.shown[kn.index] * 10) / 10) + " dB"; color: pg.bp.ink; font.family: Fonts.numbers; font.pixelSize: 11; font.weight: Font.Bold } }
            } }
        Repeater { model: 10
            Text { required property int index; x: pad.xOf(index) - width / 2; y: pad.height - 21; text: Eq.freqs[index]; color: drag.over === index || drag.band === index ? pg.bp.acc : pg.bp.dim; font.family: Fonts.numbers; font.pixelSize: 10; font.weight: Font.DemiBold } }
        MouseArea {
            id: drag
            anchors.fill: parent; hoverEnabled: true; enabled: Eq.ok; preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            property int band: -1
            property int over: -1
            property bool moved: false
            property real y0: 0
            property real v0: 0
            function near(x) { return Math.max(0, Math.min(9, Math.round((x - pad.x0) / pad.step))) }
            function snap(v) { const r = Math.round(Math.max(-12, Math.min(12, v)) * 2) / 2; return Math.abs(r) < 0.6 ? 0 : r }
            onPressed: function(m) { band = near(m.x); y0 = m.y; v0 = pg.shown[band]; moved = false }
            onPositionChanged: function(m) {
                over = near(m.x)
                if (!pressed || band < 0) return
                if (!moved && Math.abs(m.y - y0) < 4 && Math.abs(m.x - pad.xOf(band)) < pad.step * 0.8) return
                moved = true
                // into the next band's room: that one now (a hand that trembles stays with its own)
                if (Math.abs(m.x - pad.xOf(band)) > pad.step * 0.72) { band = near(m.x); v0 = (pad.mid - m.y) / pad.per; y0 = m.y }
                pg.now(band, snap(v0 + (y0 - m.y) / pad.per)); Eq.hear(pg.shown)
            }
            onReleased: { if (moved) Eq.set(pg.shown); band = -1 }
            onCanceled: { if (moved) Eq.set(pg.shown); band = -1 }
            onExited: over = -1
            onDoubleClicked: function(m) { pg.now(near(m.x), 0); Eq.set(pg.shown) }
            onWheel: function(e) { const i = near(e.x); pg.now(i, snap(pg.goal[i] + (Look.notches(e) > 0 ? 0.5 : -0.5) * (Math.abs(pg.goal[i]) < 0.6 ? 2 : 1))); Eq.hear(pg.shown); wheelT.restart() }
            Timer { id: wheelT; interval: 500; onTriggered: Eq.set(pg.shown) }
        }
    }

    // ---------- the curves: each drawn small, with its name ----------
    Grid {
        y: 236; columns: 3; spacing: 6; opacity: Eq.ok ? 1 : 0.4
        Repeater {
            model: ["flat", "bass", "warm", "voice", "clear", "smile", "small", "night", "own"]
            delegate: Rectangle {
                id: pr
                required property string modelData
                readonly property bool here: Eq.preset === modelData
                readonly property bool can: Eq.ok && (modelData !== "own" || !!Eq.own)
                readonly property var g: modelData === "own" ? (Eq.own || Eq.presets.flat) : Eq.presets[modelData]
                readonly property color ink: here ? pg.bp.ink : pg.bp.fg
                width: (pg.width - 12) / 3; height: 32; radius: Look.sq ? 0 : Look.rk * (here ? 12 : 16); opacity: can ? 1 : 0.4
                color: here ? pg.line : (pm.containsMouse && can ? pg.bp.cont : pg.bp.chip)
                Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                Shape { x: 10; width: 26; height: parent.height; preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeWidth: 2; strokeColor: pr.here ? pr.ink : pg.bp.acc; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap
                        PathPolyline { path: pr.g.map(function(v, i) { return Qt.point(i * 26 / 9, 16 - v * 0.95) }) } } }
                Text { x: 43; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 8; elide: Text.ElideRight; text: Tr.t(Eq.names[pr.modelData]); color: pr.ink; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; enabled: pr.can; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); Eq.pick(pr.modelData) } }
            }
        }
    }
}
