import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The shell's own ways a new wallpaper comes in (Settings > Wallpaper > Animation: Blades, Curtain, Clock, Drops,
// Water, Atom, Ink). rice-walls asks (wall-fx: time, number, style[@screens], seconds, x, y, picture); the new picture is drawn here,
// right above the old wallpaper and below the widgets (wallfx.frag). When it covers everything, awww shows the same
// picture underneath, says so (wall-fx-done) and this goes away: nothing of it stays in memory.
Scope {
    id: fx
    property bool open: false
    readonly property bool visible: open
    property string num: ""
    property string file: ""
    property var only: []
    readonly property var screens: { const l = Quickshell.screens; if (only.length === 0) return l; const o = []; for (let i = 0; i < l.length; i++) if (only.indexOf(l[i].name) >= 0) o.push(l[i]); return o }
    property string old: ""                 // a second wallpaper while the first still came in: that one stays below
    property int style: 5
    property real secs: 1.6
    property point at: Qt.point(0.5, 0.5)
    property real seed: 0.4
    property real t: 0
    property int ready: 0
    property bool started: false
    readonly property var names: ({ blades: 0, curtain: 1, clock: 2, drops: 3, water: 4, atom: 5, ink: 6 })

    Trigger {
        name: "wall-fx"; fresh: true
        onFired: function(o) {
            const w = o.split(" ")
            // V9.5.0: "atom@DP-1,HDMI-A-1": only on these screens
            const at = w[2] ? w[2].split("@") : [""]
            if (w.length < 7 || fx.names[at[0]] === undefined) return
            run.stop(); bye.stop()
            const only = at[1] ? at[1].split(",") : []
            fx.old = fx.open && fx.started && only.join() === fx.only.join() ? fx.file : ""
            fx.only = only
            fx.started = false; fx.t = 0; fx.ready = 0
            fx.num = w[1]; fx.style = fx.names[at[0]]
            fx.secs = Math.max(0.3, Math.min(6, Number(w[3]) || 1.6))
            fx.at = Qt.point(Number(w[4]), Number(w[5]))
            fx.seed = (Number(w[1]) % 97) / 97 + 0.03
            const f = w.slice(6).join(" ")
            if (f === fx.file) { fx.file = ""; }
            fx.file = f
            fx.open = true
            give.restart()
        }
    }
    Trigger { name: "wall-fx-done"; fresh: true; onFired: function(o) { if (o.split(" ")[1] === fx.num && fx.t >= 1) bye.restart() } }
    function go() {
        if (started || !open) return
        started = true
        ack.setText(num + "\n")
        run.start()
    }
    FileView { id: ack; path: Quickshell.env("HOME") + "/.cache/rice/wall-fx-ack"; printErrors: false; atomicWrites: false }
    NumberAnimation { id: run; target: fx; property: "t"; from: 0; to: 1; duration: fx.secs * 1000; onFinished: last.restart() }
    // it never came to an end (the picture could not be read, rice-walls was stopped): nothing stays on your desktop
    Timer { id: give; interval: 2500; onTriggered: if (!fx.started) fx.off() }
    Timer { id: last; interval: 5000; onTriggered: fx.off() }
    Timer { id: bye; interval: 160; onTriggered: fx.off() }
    function off() { last.stop(); open = false; started = false; t = 0; file = ""; old = "" }

    Variants {
        model: fx.open ? fx.screens : []
        PanelWindow {
            id: w
            required property var modelData
            screen: modelData
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "rice-wallfx"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { }
            readonly property real dpr: Math.max(1, modelData.devicePixelRatio || 1)
            Image { cache: false; anchors.fill: parent; visible: fx.old !== ""; source: fx.old !== "" ? "file://" + fx.enc(fx.old) : ""; fillMode: Image.PreserveAspectCrop
                sourceSize.width: w.width * w.dpr; asynchronous: true }
            Image {
                cache: false
                id: im
                visible: false; asynchronous: true; smooth: true
                source: fx.file !== "" ? "file://" + fx.enc(fx.file) : ""
                // never larger than this screen needs, and never smaller than it (the height decides for wide pictures)
                sourceSize.height: w.height * w.dpr
                property bool told: false
                onSourceChanged: told = false
                onStatusChanged: if (status === Image.Ready && !told) { told = true; Qt.callLater(fx.count) }
            }
            ShaderEffect {
                anchors.fill: parent
                visible: im.status === Image.Ready && fx.started
                fragmentShader: Qt.resolvedUrl("wallfx.frag.qsb")
                property var source: im
                property real t: fx.t
                property real style: fx.style
                property real asp: width / Math.max(1, height)
                property real seed: fx.seed
                property point at: fx.at
                property color glow: Look.accent
                property real rnd: 0
                property point sc: {
                    const a = im.implicitWidth / Math.max(1, im.implicitHeight)
                    return a > asp ? Qt.point(asp / a, 1) : Qt.point(1, a / asp)
                }
            }
        }
    }
    function enc(p) { return p.split("/").map(encodeURIComponent).join("/") }
    // every screen has the picture: only then it starts (one that is slow to read holds up the others for a moment)
    function count() { ready++; if (ready >= fx.screens.length) go() }
}
