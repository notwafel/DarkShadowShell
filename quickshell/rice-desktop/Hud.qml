import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Settings > Gaming > Performance overlay and Keys on screen, over whatever you play. Clicks go through both. Each has
// a window only as large as itself, and neither exists while it is off. SUPER + SHIFT + G shows and hides them.
Scope {
    id: hud
    property var c: ({ perf: { on: false }, keys: { on: false }, when: "always" })
    Trigger { path: Quickshell.env("HOME") + "/.config/rice/hud.json"; every: 30000
        onContent: function(t) { if (t.trim() === "") return; try { hud.c = JSON.parse(t) } catch (e) { } } }
    property bool moving: false
    Trigger { name: "hud-do"; fresh: true; onFired: function(o) { hud.moving = o.split(" ")[1] === "move" } }

    // when it shows: always, over full-screen windows only, or in gaming mode only
    property bool gaming: false
    Trigger { path: hud.c.when === "gaming" ? Quickshell.env("HOME") + "/.config/rice/gaming-on" : ""; every: 4000
        onContent: function(t) { hud.gaming = t !== "" } }
    readonly property bool now: moving || (c.when === "full" ? (ToplevelManager.activeToplevel !== null && ToplevelManager.activeToplevel.fullscreen) : c.when === "gaming" ? (gaming || Look.flat) : true)
    readonly property bool perfOn: (c.perf || {}).on === true && now
    readonly property bool keysOn: (c.keys || {}).on === true && now

    property var d: ({})
    property var frames: []
    property string clock: ""
    Process {
        command: [Quickshell.env("HOME") + "/.local/bin/rice-hud", "perf", (hud.c.perf.items || []).join(",")]
        running: hud.perfOn && (hud.c.perf.items || []).length > 0
        onRunningChanged: if (!running) hud.frames = []
        stdout: SplitParser { onRead: function(l) {
            try { const j = JSON.parse(l); if (j.g) hud.frames = hud.frames.concat(j.g).slice(-60); else if (!j.fps && hud.frames.length) hud.frames = []; hud.d = j } catch (e) { }
            hud.clock = Qt.formatTime(new Date(), "HH:mm")
        } }
    }
    property bool ready: false
    readonly property var codes: (c.keys && c.keys.keys ? c.keys.keys : []).map(function(k) { return String(k.c) })
    signal key(int code, bool on)
    Process {
        id: rd
        command: [Quickshell.env("HOME") + "/.local/bin/rice-hud", "keys"].concat(hud.codes)
        // (it should never end by itself; when it does, once more after a moment)
        property bool rest: false
        running: hud.keysOn && hud.codes.length > 0 && !rest
        onRunningChanged: if (!running) hud.ready = false
        onExited: if (hud.keysOn) { rest = true; againT.start() }
        stdout: SplitParser { onRead: function(l) {
            const w = l.split(" ")
            if (w.length === 2) hud.key(Number(w[0]), w[1] === "1")
            else hud.ready = l === "ready"
        } }
    }
    Timer { id: againT; interval: 4000; onTriggered: rd.rest = false }
    readonly property color inkOn: Look.accent.hslLightness > 0.55 ? Qt.hsla(Math.max(0, Look.accent.hslHue), 0.4, 0.1, 1) : "#ffffff"

    component PerfBox: HudPerf {
        d: hud.d; frames: hud.frames; now: hud.clock
        items: hud.c.perf.items || []; inRow: hud.c.perf.row === true; size: hud.c.perf.size || 1; back: hud.c.perf.back
        accent: Look.accent; font: Fonts.main; numFont: Fonts.numbers; sharp: Look.sq
    }
    component KeysBox: HudKeys {
        id: ks
        keys: hud.c.keys.keys || []; count: hud.c.keys.count !== false; stats: hud.c.keys.stats || []; trail: hud.c.keys.trail !== false
        size: hud.c.keys.size || 1; back: hud.c.keys.back; asleep: !hud.ready
        accent: Look.accent; inkOn: hud.inkOn; font: Fonts.main; numFont: Fonts.numbers; sharp: Look.sq
        Connections { target: hud; function onKey(code, on) { ks.feed(code, on) } }
    }
    // where it stands: x and y are how far along the free room it is (0 left / top, 1 right / bottom), so it fits any screen
    component Win: PanelWindow {
        id: pw
        property string g: "perf"
        property Item what
        screen: Mon.screen
        color: "transparent"
        anchors { top: true; left: true }
        implicitWidth: Math.max(1, Math.ceil(what ? what.implicitWidth : 1)); implicitHeight: Math.max(1, Math.ceil(what ? what.implicitHeight : 1))
        margins { left: Math.round((pw.screen.width - implicitWidth) * (hud.c[g].x || 0)); top: Math.round((pw.screen.height - implicitHeight) * (hud.c[g].y || 0)) }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "rice-hud"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { }
    }
    LazyLoader { active: hud.perfOn && !hud.moving; Win { g: "perf"; what: pi; PerfBox { id: pi } } }
    LazyLoader { active: hud.keysOn && !hud.moving; Win { g: "keys"; what: ki; KeysBox { id: ki } } }

    // ---------- moving them: the screen goes a little dark, and both can be dragged ----------
    LazyLoader {
        active: hud.moving
        PanelWindow {
            id: ed
            screen: Mon.screen
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "rice-hud-move"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.42 * shown); property real shown: 0; Component.onCompleted: shown = 1; Behavior on shown { NumberAnimation { duration: 220 } } }
            Item { id: kb; focus: true; Keys.onEscapePressed: ed.done(); Keys.onReturnPressed: ed.done() }
            Timer { interval: 60; running: true; onTriggered: kb.forceActiveFocus() }
            function done() { hud.moving = false }
            function put(g, x, y) {
                const n = JSON.parse(JSON.stringify(hud.c)); n[g].x = x; n[g].y = y; hud.c = n
                const b = Quickshell.env("HOME") + "/.local/bin/rice-hud"
                Quickshell.execDetached(["sh", "-c", '"$0" set "$1.x" "$2"; "$0" set "$1.y" "$3"', b, g, x.toFixed(4), y.toFixed(4)])
            }
            // lines in the middle light up when it sits there
            component Drag: Item {
                id: dr
                property string g: "perf"
                property Item what
                default property alias kid: hold.data
                visible: hud.c[g].on === true
                width: what ? what.implicitWidth : 1; height: what ? what.implicitHeight : 1
                x: (ed.width - width) * (hud.c[g].x || 0); y: (ed.height - height) * (hud.c[g].y || 0)
                Item { id: hold; anchors.fill: parent }
                Rectangle { anchors.fill: parent; anchors.margins: -7; color: "transparent"; radius: Look.sq ? 0 : 18; border.width: 2; border.color: ma.pressed ? Look.accent : Qt.rgba(1, 1, 1, 0.55)
                    Behavior on border.color { ColorAnimation { duration: 150 } } }
                MouseArea {
                    id: ma; anchors.fill: parent; anchors.margins: -7; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real gx: 0
                    property real gy: 0
                    onPressed: function(m) { gx = m.x; gy = m.y }
                    onPositionChanged: function(m) {
                        let x = Math.max(0, Math.min(ed.width - dr.width, dr.x + m.x - gx)), y = Math.max(0, Math.min(ed.height - dr.height, dr.y + m.y - gy))
                        const cx = (ed.width - dr.width) / 2
                        if (Math.abs(x - cx) < 10) x = cx
                        dr.x = x; dr.y = y
                    }
                    onReleased: ed.put(dr.g, dr.x / Math.max(1, ed.width - dr.width), dr.y / Math.max(1, ed.height - dr.height))
                }
                Rectangle { x: ed.width / 2 - dr.x - 0.5; y: -dr.y; width: 1; height: ed.height; color: Look.accent; visible: ma.pressed && Math.abs(dr.x + dr.width / 2 - ed.width / 2) < 1 }
            }
            Drag { g: "perf"; what: p2; PerfBox { id: p2 } }
            Drag { g: "keys"; what: k2; KeysBox { id: k2 } }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.44
                width: tip.implicitWidth + 40; height: 60; radius: Look.sq ? 0 : 30; color: Qt.rgba(0.06, 0.07, 0.08, 0.94)
                Row { id: tip; anchors.centerIn: parent; spacing: 16
                    Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Drag it where you want it"); color: "#F3F5F6"; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.Medium }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: dt.implicitWidth + 36; height: 38; radius: Look.sq ? 0 : (dm.pressed ? 12 : 19); color: Look.accent
                        Behavior on radius { NumberAnimation { duration: 200 } }
                        Text { id: dt; anchors.centerIn: parent; text: Tr.t("Done"); color: hud.inkOn; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                        MouseArea { id: dm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ed.done() } }
                }
            }
        }
    }
}
