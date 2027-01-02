import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Shapes

// V9.2.2: the volume pop-up in columns (Settings > Sound > Pop-up): the speakers, the microphone, the brightness and the apps that
// play, each a glass that fills with liquid. The one you change is wider and its liquid sways. Put the pointer on it and it stays:
// pull a glass, turn the wheel over it, click its sign to mute it.
PanelWindow {
    id: vc
    screen: Mon.screen
    NPal { id: pal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }
    readonly property bool leftSide: Vol.side === "left"
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool hasMic: !!source && !source.isSink
    readonly property var apps: Vol.appCols && want ? Pipewire.nodes.values.filter(n => Vol.isApp(n)).slice(0, 4) : []
    PwObjectTracker { objects: [vc.sink, vc.source].concat(vc.apps) }
    readonly property real vol: Vol.of(sink)
    readonly property bool muted: !!sink && !!sink.audio && sink.audio.muted
    readonly property real micVol: hasMic && source.audio ? Math.min(1, source.audio.volume) : 0
    readonly property bool micMuted: hasMic && !!source.audio && source.audio.muted
    function name(n) { if (!n) return ""; const p = n.properties || {}; return p["application.name"] || n.nickname || n.description || n.name || "" }
    function micSet(x) { const a = hasMic ? source.audio : null; if (a) { a.muted = false; a.volume = Math.max(0, Math.min(1, x)) } }
    function flip(n) { if (n && n.audio) n.audio.muted = !n.audio.muted }

    property bool ready: false
    Timer { running: true; interval: 2500; onTriggered: vc.ready = true }
    property string kind: "volume"
    property bool want: false
    property bool held: false                      // the pointer is on it, or a glass is being pulled
    function pop(k) { if (!ready) return; if (!held) kind = k; want = true; if (Bright.pct < 0) Bright.read(); hide.restart() }
    onHeldChanged: hide.restart()
    Timer { id: hide; interval: 1700; onTriggered: if (!vc.held) vc.want = false }
    Connections { target: Bright; function onKeyed() { vc.pop("bright") } }
    onVolChanged: pop("volume")
    onMutedChanged: pop("volume")
    onMicVolChanged: pop("mic")
    onMicMutedChanged: pop("mic")
    // another output: its volume is not a change
    onSinkChanged: { ready = false; settle.restart() }
    onSourceChanged: { ready = false; settle.restart() }
    Timer { id: settle; interval: 600; onTriggered: vc.ready = true }

    property real t: want ? 1 : 0
    Behavior on t { NumberAnimation { duration: Look.ms(vc.want ? 420 : 240); easing.type: vc.want ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.9 * Look.give } }
    visible: want || t > 0.01
    color: "transparent"
    anchors { right: !leftSide; left: leftSide }
    implicitWidth: card.width + 60
    implicitHeight: 380
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: vc.want ? card : null }
    NiriBlur { win: vc; items: [card]; radius: 34 }

    // a slow sway of the liquid while it is there; it calms down by itself
    property real sway: 0
    property real ph: 0
    FrameAnimation { running: vc.visible && vc.sway > 0.01 && !Look.flat; onTriggered: { vc.ph += frameTime * 7; vc.sway *= Math.pow(0.35, frameTime) } }

    component Glass: Item {
        id: g
        property string sym: "volume_up"
        property string iconSrc: ""
        property real v: 0
        property bool off: false
        property bool on: false                    // the one that changes
        property bool plain: false                 // brightness: nothing to mute
        signal put(real v)
        signal hit()
        signal nudge(real d)
        property real shown: !vc.visible || off ? 0 : Math.max(0, Math.min(1, v))
        Behavior on shown { enabled: vc.visible && !ga.pressed; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        width: on ? 66 : 48
        height: 268
        Behavior on width { NumberAnimation { duration: Look.ms(320); easing.type: Easing.OutBack; easing.overshoot: 1.3 * Look.give } }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 0; text: Math.round((g.off ? 0 : g.v) * 100); color: g.on ? pal.fg : pal.dim; font.family: Fonts.numbers; font.pixelSize: g.on ? 17 : 13; font.weight: Font.Bold
            Behavior on font.pixelSize { NumberAnimation { duration: 200 } } }
        ClippingRectangle {
            id: gl
            y: 28; width: parent.width; height: 240
            radius: Look.sq ? 0 : Look.rk * Math.min(24, width / 2)
            color: pal.container
            // the liquid: its surface is a wave that is high while you change it
            Shape {
                id: liq
                readonly property real level: gl.height * (1 - g.shown)
                readonly property real a: g.on && g.shown > 0.01 && g.shown < 0.995 ? 5 * vc.sway : 0
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: g.off ? "transparent" : g.on ? pal.primary : Qt.rgba(pal.primary.r, pal.primary.g, pal.primary.b, 0.55)
                    PathPolyline { path: {
                        const l = [], w = gl.width, y = liq.level, a = liq.a
                        if (a < 0.05) l.push(Qt.point(0, y), Qt.point(w, y))
                        else for (let i = 0; i <= 12; i++) l.push(Qt.point(w * i / 12, y + Math.sin(i / 12 * 5.2 + vc.ph) * a))
                        l.push(Qt.point(w, gl.height + 2), Qt.point(0, gl.height + 2), l[0])
                        return l
                    } }
                }
            }
            Item {
                anchors.horizontalCenter: parent.horizontalCenter; y: gl.height - 46; width: 34; height: 34
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 17; color: g.off ? Look.bad : "transparent"; opacity: g.off ? 0.22 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                IconImage { visible: g.iconSrc !== ""; anchors.centerIn: parent; implicitSize: 26; source: g.iconSrc; opacity: g.off ? 0.45 : 1 }
                MIcon { visible: g.iconSrc === ""; anchors.centerIn: parent; size: 21; filled: true; name: g.sym; glyph: ""; color: g.off ? Look.bad : (g.shown > 0.17 ? pal.inkPrimary : pal.inkContainer) }
            }
        }
        MouseArea {
            id: ga
            anchors.fill: gl; preventStealing: true; cursorShape: Qt.PointingHandCursor
            property real y0: 0
            property bool drag: false
            function at(y) { return Math.max(0, Math.min(1, 1 - y / height)) }
            onPressed: function(m) { y0 = m.y; drag = false }
            onPositionChanged: function(m) { if (drag || Math.abs(m.y - y0) > 4) { drag = true; vc.sway = 1; g.put(at(m.y)) } }
            onClicked: function(m) { if (drag) return; if (m.y > height - 52 && !g.plain) g.hit(); else { vc.sway = 1; g.put(at(m.y)) } }
            onWheel: function(e) { vc.sway = 1; g.nudge(Look.notches(e) * 0.04) }
        }
    }

    Connections { target: vc; function onVolChanged() { vc.sway = 1 } function onMicVolChanged() { vc.sway = 1 } }
    Connections { target: Bright; function onPctChanged() { vc.sway = 1 } }

    Rectangle {
        id: card
        Frame { }
        width: row.width + 32; height: 340
        radius: Look.sq ? 0 : Look.rk * 34
        color: pal.surface
        Fog { under: card; r: card.radius }
        border.width: 1; border.color: pal.line
        y: (parent.height - height) / 2
        // it comes out of its edge
        x: vc.leftSide ? 18 - (1 - vc.t) * (width + 30) : parent.width - width - 18 + (1 - vc.t) * (width + 30)
        opacity: Math.min(1, vc.t * 2)
        HoverHandler { onHoveredChanged: vc.held = hovered }
        Text {
            x: 18; y: 14; width: parent.width - 36; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: vc.kind === "bright" ? Tr.t("Brightness") : vc.kind === "mic" ? (vc.micMuted ? Tr.t("Microphone off") : vc.name(vc.source)) : (vc.muted ? Tr.t("Muted") : vc.name(vc.sink))
            color: pal.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium
        }
        Row {
            id: row
            x: 16; y: 44; spacing: 10
            Glass { on: vc.kind === "volume"; v: vc.vol; off: vc.muted; sym: vc.muted ? "volume_off" : vc.vol < 0.5 ? "volume_down" : "volume_up"
                onPut: function(x) { vc.kind = "volume"; Vol.set(vc.sink, x) } onHit: vc.flip(vc.sink); onNudge: function(d) { vc.kind = "volume"; Vol.nudge(vc.sink, d) } }
            Glass { visible: vc.hasMic; on: vc.kind === "mic"; v: vc.micVol; off: vc.micMuted; sym: vc.micMuted ? "mic_off" : "mic"
                onPut: function(x) { vc.kind = "mic"; vc.micSet(x) } onHit: vc.flip(vc.source); onNudge: function(d) { vc.kind = "mic"; vc.micSet(vc.micVol + d) } }
            Glass { visible: Bright.pct >= 0; on: vc.kind === "bright"; plain: true; v: Math.max(0, Bright.pct) / 100; sym: "light_mode"
                onPut: function(x) { vc.kind = "bright"; Bright.put(x * 100) } onNudge: function(d) { vc.kind = "bright"; Bright.put(Bright.pct + d * 100) } }
            Item { visible: vc.apps.length > 0; width: 5; height: 240; y: 28; Rectangle { anchors.centerIn: parent; width: 1; height: 150; color: pal.track } }
            Repeater {
                model: vc.apps
                delegate: Glass {
                    id: ag
                    required property var modelData
                    readonly property string key: "app" + modelData.id
                    on: vc.kind === key; v: Vol.of(modelData); off: !!modelData.audio && modelData.audio.muted; sym: "music_note"
                    iconSrc: { const p = modelData.properties || {}, i = p["application.icon-name"] || p["application.process.binary"] || ""; return i ? Quickshell.iconPath(i, true) || "" : "" }
                    onPut: function(x) { vc.kind = key; Vol.set(modelData, x) } onHit: vc.flip(modelData); onNudge: function(d) { vc.kind = key; Vol.nudge(modelData, d) }
                }
            }
        }
    }
}
