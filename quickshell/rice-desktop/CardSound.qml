import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

// V8.20: the Sound card of the bar: how loud it is, big, in a ring you can turn with the wheel; the microphone; where the sound
// goes and where it comes from; the apps, each with its own volume.
Item {
    id: so
    property var bp: null
    readonly property var ph: [now.implicitHeight, dev.implicitHeight, app.implicitHeight]
    implicitHeight: ph[bp ? bp.tab : 0] || 260
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    function pick(f) { return Pipewire.nodes.values.filter(f) }
    readonly property var sinks: pick(function(n) { return n.audio && n.isSink && !n.isStream && !Vol.isEq(n) })
    readonly property var sources: pick(function(n) { return n.audio && !n.isSink && !n.isStream && (n.name || "").indexOf(".monitor") < 0 })
    readonly property var apps: pick(function(n) { return Vol.isApp(n) })
    PwObjectTracker { objects: [so.sink, so.source].concat(so.sinks, so.sources, so.apps) }
    function label(n) { if (!n) return ""; const p = n.properties || {}; return p["application.name"] || n.nickname || n.description || n.name || "?" }
    function iconOf(n) {
        const s = ((n && (n.name + " " + n.description + " " + n.nickname + " " + JSON.stringify((n.properties || {})["device.icon-name"] || ""))) || "").toLowerCase()
        if (/headphone|headset|earbud|buds|airpods|bluez/.test(s)) return "headphones"
        if (/hdmi|displayport|monitor|tv/.test(s)) return "tv"
        if (/usb/.test(s)) return "usb"
        return "speaker"
    }
    readonly property real vol: Vol.of(sink)
    readonly property bool muted: !!sink && !!sink.audio && sink.audio.muted
    readonly property bool mic: !!source && !source.isSink        // no microphone: the "source" is what the speakers play
    readonly property bool micMuted: !!source && !!source.audio && source.audio.muted
    function flip(n) { if (n && n.audio) n.audio.muted = !n.audio.muted }

    CardPage {
        id: now
        bp: so.bp; nth: 0
        implicitHeight: 158 + 56 + (so.mic ? 64 : 0); height: implicitHeight
        Item {
            id: dial
            width: 146; height: 146
            WavyArc { anchors.fill: parent; value: so.muted ? 0 : so.vol; moving: so.bp.open && now.on && !so.muted; thick: 5; color: so.bp.acc; track: Qt.rgba(so.bp.acc.r, so.bp.acc.g, so.bp.acc.b, 0.18) }
            Blob { id: db; anchors.centerIn: parent; width: 112; height: 112; kind: Look.shape; color: so.muted ? so.bp.chip : so.bp.cont; Behavior on color { ColorAnimation { duration: 220 } }
                // it beats a little with every change
                scale: 1 + 0.06 * kick; property real kick: 0
                Connections { target: so; function onVolChanged() { kickA.restart() } }
                SequentialAnimation { id: kickA; NumberAnimation { target: db; property: "kick"; to: 1; duration: 70 } NumberAnimation { target: db; property: "kick"; to: 0; duration: 340; easing.type: Easing.OutBack } }
                SlowSpin { turn: 360; period: 40000; running: so.bp.open && now.on } }
            Column { anchors.centerIn: parent; spacing: -3
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: so.muted ? "–" : Math.round(so.vol * 100); color: so.bp.inkCont; font.family: Fonts.numbers; font.pixelSize: 40; font.weight: Font.Bold }
                MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 17; name: so.muted ? "volume_off" : "volume_up"; glyph: ""; color: so.bp.inkCont; opacity: 0.8 } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); so.flip(so.sink) } onWheel: function(e) { Vol.nudge(so.sink, Look.notches(e) * 0.04) } }
        }
        Column {
            x: dial.width + 18; width: parent.width - x; anchors.verticalCenter: dial.verticalCenter; spacing: 8
            Text { width: parent.width; elide: Text.ElideRight; text: so.sink ? so.label(so.sink) : Tr.t("No speakers"); color: so.bp.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.Bold; wrapMode: Text.WordWrap; maximumLineCount: 2 }
            Text { width: parent.width; elide: Text.ElideRight; text: so.muted ? Tr.t("Muted") : (so.apps.length > 0 ? so.label(so.apps[0]) + (so.apps.length > 1 ? "  +" + (so.apps.length - 1) : "") : Tr.t("Nothing is playing")); color: so.bp.dim; font.family: Fonts.main; font.pixelSize: 13 }
            Row { spacing: 8
                Repeater { model: 2
                    delegate: Rectangle { id: qb; required property int index; readonly property bool mic: index === 1; readonly property bool off: mic ? so.micMuted : so.muted; visible: !mic || so.mic
                        width: 56; height: 44; radius: Look.sq ? 0 : Look.rk * (qm.pressed ? 11 : (off ? 15 : 22)); color: off ? so.bp.acc : (qm.containsMouse ? so.bp.cont : so.bp.chip)
                        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                        MIcon { anchors.centerIn: parent; size: 20; name: qb.mic ? (qb.off ? "mic_off" : "mic") : (qb.off ? "volume_off" : "volume_up"); glyph: ""; color: qb.off ? so.bp.ink : so.bp.fg }
                        MouseArea { id: qm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); so.flip(qb.mic ? so.source : so.sink) } } } } }
        }
        CardVol { y: 158; bp: so.bp; main: true; name: Tr.t("Volume"); v: so.vol; off: so.muted; onMoved: function(x) { Vol.set(so.sink, x) } onHit: so.flip(so.sink); onNudged: function(d) { Vol.nudge(so.sink, d) } }
        CardVol { y: 158 + 64; visible: so.mic; bp: so.bp; name: Tr.t("Microphone"); icon: "mic"; iconOff: "mic_off"; v: so.source && so.source.audio ? Math.min(1, so.source.audio.volume) : 0; off: so.micMuted
            function put(x) { const a = so.source ? so.source.audio : null; if (a) { a.muted = false; a.volume = Math.max(0, Math.min(1, x)) } }
            onMoved: function(x) { put(x) } onHit: so.flip(so.source); onNudged: function(d) { put(v + d) } }
    }
    CardPage {
        id: dev
        bp: so.bp; nth: 1
        implicitHeight: dl.implicitHeight; height: implicitHeight
        CardList { id: dl; width: parent.width; bp: so.bp; maxH: 330
            Text { text: Tr.t("Sound goes to"); color: so.bp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold; leftPadding: 6 }
            Repeater { model: so.sinks
                delegate: CardRow { required property var modelData; required property int index; bp: so.bp; nth: index; icon: so.iconOf(modelData); name: so.label(modelData); chosen: !!so.sink && so.sink.id === modelData.id; sub: chosen ? Tr.t("In use") : ""; onHit: Pipewire.preferredDefaultAudioSink = modelData } }
            Text { visible: so.sources.length > 0; text: Tr.t("Microphones"); color: so.bp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold; leftPadding: 6; topPadding: 6 }
            Repeater { model: so.sources
                delegate: CardRow { required property var modelData; required property int index; bp: so.bp; nth: index + 2; icon: "mic"; name: so.label(modelData); chosen: !!so.source && so.source.id === modelData.id; sub: chosen ? Tr.t("In use") : ""; onHit: Pipewire.preferredDefaultAudioSource = modelData } }
            CardRow { bp: so.bp; nth: 4; icon: "tune"; name: Tr.t("More sound settings"); sub: "pavucontrol"; onHit: { so.bp.close(); Quickshell.execDetached(["bash", "-c", "pavucontrol || pwvucontrol"]) } }
        }
    }
    CardPage {
        id: app
        bp: so.bp; nth: 2
        implicitHeight: so.apps.length ? al.implicitHeight : 180; height: implicitHeight
        CardList { id: al; width: parent.width; bp: so.bp; maxH: 330; visible: so.apps.length > 0
            Repeater { model: so.apps
                delegate: CardVol { required property var modelData; bp: so.bp; name: so.label(modelData); icon: "apps"; v: Vol.of(modelData); off: !!modelData.audio && modelData.audio.muted
                    iconSrc: { const p = modelData.properties || {}; const n = p["application.icon-name"] || p["application.process.binary"] || ""; return n !== "" ? Icons.get(n, true) : "" }
                    onMoved: function(x) { Vol.set(modelData, x) } onHit: so.flip(modelData); onNudged: function(d) { Vol.nudge(modelData, d) } } } }
        CardEmpty { visible: so.apps.length === 0; bp: so.bp; icon: "music_off"; text: Tr.t("No app is playing anything") }
    }
}
