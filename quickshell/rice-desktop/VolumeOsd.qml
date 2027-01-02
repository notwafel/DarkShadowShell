import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import QtQuick
import "pour.js" as P

// How loud it is: a small pill near the bottom of the screen for a moment whenever the volume or mute changes
// (volume keys, headphone buttons, the bar, the sound menu). The microphone shows when you mute or unmute it.
// V8.20: the brightness of the screen too, and it looks like the island: a shape with the icon and a wavy level.
PanelWindow {
    screen: Mon.screen
    id: osd
    NPal { id: sqPal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [osd.sink, osd.source] }
    readonly property real vol: Vol.of(sink)
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property bool hasMic: !!source && !source.isSink
    readonly property real micVol: hasMic && source.audio ? Math.min(1, source.audio.volume) : 0
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false

    property bool ready: false          // nothing shows while the shell starts
    Timer { running: true; interval: 2500; onTriggered: osd.ready = true }
    property string kind: "volume"      // volume | mic | bright
    readonly property bool mic: kind === "mic"
    readonly property bool sun: kind === "bright"
    readonly property real level: sun ? Math.max(0, Bright.pct) / 100 : (mic ? (micMuted ? 0 : micVol) : muted ? 0 : Math.min(1, vol))
    property real shownLevel: visible && !islandTakes ? level : 0
    Behavior on shownLevel { enabled: osd.visible && !osd.islandTakes; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    property bool shown: false
    // V9.1.5: it comes like the cards of the bar (pour.js): a drop that rises and opens to both sides, in the style of Settings >
    // Motion
    property real t: 0
    readonly property real give: Math.min(1.1, 0.7 * Look.give)
    readonly property real kh: P.high(t, shown, give)
    readonly property real kw: P.wide(t, shown, give, 0.18 + 0.75 * Look.broad)
    NumberAnimation { id: tA; target: osd; property: "t" }
    onShownChanged: {
        tA.stop(); if (t > 0.01) t = P.turn(t, shown, give)
        tA.to = shown ? 1 : 0; tA.duration = Math.max(1, shown ? Look.ms(460) * (1 - t) : Look.ms(260) * t); tA.start()
    }
    property bool islandTakes: false    // the Dynamic bar's island shows it instead
    function pop(k) { if (!ready || islandTakes) return; kind = k; shown = true; hideTimer.restart() }
    Connections { target: Bright; function onKeyed() { osd.pop("bright") } }
    Timer { id: hideTimer; interval: 1400; onTriggered: osd.shown = false }
    onVolChanged: pop("volume")
    onMutedChanged: pop("volume")
    onMicMutedChanged: pop("mic")
    onMicVolChanged: pop("mic")
    onSinkChanged: { ready = false; settle.restart() }
    onSourceChanged: { ready = false; settle.restart() }
    Timer { id: settle; interval: 600; onTriggered: osd.ready = true }

    visible: shown || t > 0.01
    // niri: blur behind it (Hyprland blurs this layer with its own rule)
    NiriBlur { win: osd; items: [osdBg] }
    color: "transparent"
    anchors { bottom: true }
    margins { bottom: 98 }
    implicitWidth: 360
    implicitHeight: 80
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { }

    Rectangle {
        id: osdBg
        Frame { }      // V4.98 Minimal mode
        width: Math.max(56, 320 * osd.kw); height: 56
        x: (parent.width - width) / 2; y: 12 + (1 - osd.kh) * 26
        radius: Look.sq ? 0 : Look.rk * (height / 2)
        color: sqPal.surface
        border.width: 1; border.color: sqPal.line
        opacity: Math.min(1, osd.t * 5)
        Item {
        // (it grows with the pill, so nothing of it ever stands outside)
        width: 320; height: 56; x: (parent.width - width) / 2; scale: Math.min(1, osd.kw)
        opacity: Math.max(0, Math.min(1, (Math.min(1, osd.kw) - 0.72) / 0.26))
        Item { x: 8; width: 40; height: 40; anchors.verticalCenter: parent.verticalCenter
            Blob { anchors.fill: parent; kind: Look.shape; color: osd.mic ? (osd.micMuted ? sqPal.container : sqPal.primary) : (!osd.sun && osd.muted ? sqPal.container : sqPal.primary); Behavior on color { ColorAnimation { duration: 180 } } }
            SunMark { visible: osd.sun; anchors.centerIn: parent; width: 26; height: 26; v: osd.shownLevel; color: sqPal.inkPrimary }
            MIcon {
                visible: !osd.sun; anchors.centerIn: parent; size: 21; filled: true
                color: (osd.mic ? osd.micMuted : osd.muted) ? sqPal.inkContainer : sqPal.inkPrimary
                name: osd.mic ? (osd.micMuted ? "mic_off" : "mic") : (osd.muted ? "volume_off" : (osd.vol < 0.34 ? "volume_mute" : (osd.vol < 0.67 ? "volume_down" : "volume_up")))
                glyph: String.fromCodePoint(osd.mic ? (osd.micMuted ? 0xF036D : 0xF036C) : (osd.muted ? 0xF0581 : (osd.vol < 0.34 ? 0xF057F : (osd.vol < 0.67 ? 0xF0580 : 0xF057E))))
            }
        }
        WavyLine {
            visible: !osd.mic || !osd.micMuted
            x: 62; width: parent.width - 62 - 62; height: 20; anchors.verticalCenter: parent.verticalCenter
            value: osd.shownLevel; moving: osd.shown && (osd.sun || osd.mic || !osd.muted); color: sqPal.primary; track: sqPal.track
        }
        Text {
            visible: !osd.mic || !osd.micMuted
            anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
            text: !osd.sun && !osd.mic && osd.muted ? "0" : Math.round(osd.level * 100)
            color: sqPal.fg; font.family: Fonts.numbers; font.pixelSize: 16; font.weight: Font.Bold
        }
        Text {
            visible: osd.mic && osd.micMuted
            x: 62; anchors.verticalCenter: parent.verticalCenter
            text: Tr.t("Microphone off")
            color: sqPal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold
        }
        }
    }
}
