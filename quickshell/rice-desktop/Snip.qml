import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "Ink.js" as Ink

// Screenshots (Print, the dashboard): the screen is frozen the moment you press the key, then you pick what to keep.
//   Region   drag a box     Window   click one     Screen   the whole screen     Text   the text in a box is copied     Color   of one pixel
// V10: then you draw on it right where it is (Ink.js): a bar with the tools comes up at the box. Pen, marker, arrow, box, circle, text,
// numbers, blur and pixels (they hide what must not be seen), undo and redo; then the tick (Enter) saves it, or copy it, pin it, read its
// text, translate it, look it up, read a QR code. With the pencil on the first bar off, a box is saved at once.
// The timer on the first bar takes the picture a few seconds later. The same tool is the record menu (SUPER + SHIFT + R, purpose "rec"):
// nothing is frozen, you choose a region, a window or the screen, sound and microphone, and Record starts it.
// rice-hotcorner takes the frozen picture with grim and writes "TIME PICTURE OUTPUT SCALE MODE PURPOSE X Y" to ~/.cache/rice/snip-open; the
// crop is made here at full resolution and handed back to it (shot-done) to keep.
PanelWindow {
    id: sn
    property bool open: false
    property string pic: ""
    property string outName: ""
    property real dpr: 1
    property string mode: "region"           // region | window | screen | color | text
    property string purpose: "shot"          // shot | rec (the record menu)
    readonly property bool rec: purpose === "rec"
    // where this screen starts in the whole desktop (recording a part of it)
    property real ox: 0
    property real oy: 0
    property bool recSound: true
    property bool recMic: false
    property bool draws: true                // the tools come up when something is picked (else it is saved at once)
    property bool picked: false              // the box is chosen
    readonly property bool edit: open && picked && hasSel && !rec && !busy
    property bool busy: false

    // the selection, in logical pixels of this screen
    property real sx: 0
    property real sy: 0
    property real sw: 0
    property real sh: 0
    readonly property bool hasSel: sw >= 4 && sh >= 4

    // ---------- what is drawn on it
    property string tool: ""                 // "" (move and resize the box) | pen | mark | arrow | box | oval | text | step | blur | pixel
    property int ci: 0
    readonly property var inks: [hexOf(pal.primary), "#ff4d4d", "#ffb02e", "#3ddc84", "#4da3ff", "#ffffff", "#111214"]
    readonly property string ink: tool === "mark" && ci === 0 ? "#ffe14d" : inks[ci]      // (a marker is yellow until you choose)
    property int sz: 1
    readonly property real lw: [3, 5, 9][sz]
    property var shapes: []
    property var undone: []
    property var cur: null
    property var typing: null                // { x, y } while a text is typed
    function hexOf(c) { function h(v) { const s = Math.round(v * 255).toString(16); return s.length < 2 ? "0" + s : s } return "#" + h(c.r) + h(c.g) + h(c.b) }
    function hides(s) { return s.t === "blur" || s.t === "pixel" }
    function addShape(s) { shapes = shapes.concat([s]); undone = []; art.requestPaint() }
    function undo() { if (!shapes.length) return; undone = undone.concat([shapes[shapes.length - 1]]); shapes = shapes.slice(0, -1); art.requestPaint() }
    function redo() { if (!undone.length) return; shapes = shapes.concat([undone[undone.length - 1]]); undone = undone.slice(0, -1); art.requestPaint() }
    function setTool(k) { commitText(); tool = tool === k && k !== "" ? "" : k; Sfx.play("click") }
    function commitText() { if (typing && txt.text.trim() !== "") addShape({ t: "text", x: typing.x, y: typing.y, s: txt.text, c: ink, w: lw }); typing = null; txt.text = ""; keys.forceActiveFocus() }
    function fresh() { shapes = []; undone = []; cur = null; typing = null; tool = ""; picked = false; pop = ""; art.requestPaint(); live.requestPaint() }
    property string pop: ""                  // "" | color | more: what is open over the bar of tools
    // something is picked: the tools, or it is saved
    function pick() {
        if (rec || !hasSel) return
        if (mode === "text") { finish("ocr"); return }
        if (!draws) { finish("save"); return }
        if (mode !== "region") mode = "region"
        glide = true; picked = true
    }
    function back() { fresh(); glide = true; setSel(0, 0, 0, 0) }
    // ---------- a picture a few seconds later
    property int wait: 0                     // 0 | 3 | 5 | 10 (seconds)
    property int count: 0
    Timer { interval: 1000; repeat: true; running: sn.count > 0
        onTriggered: { sn.count--; if (sn.count > 0) Sfx.play("click"); else { Sfx.play("select"); sn.wait = 0; sn.later(0.15, "shot", sn.countMode) } } }
    property string countMode: "region"
    function countDown() {
        countMode = mode === "window" || mode === "region" ? mode : "full"; count = wait
        const n = count; cancel(); count = n
    }
    function later(s, a, b) { Quickshell.execDetached(["bash", "-c", "sleep \"$1\"; exec \"$HOME/.local/bin/rice-hotcorner\" \"$2\" \"$3\"", "_", String(s), a, b]) }
    // what is drawn (glides when it jumps to a window or the whole screen, follows the mouse when you drag)
    property bool glide: false
    property real ax: sx
    property real ay: sy
    property real aw: sw
    property real ah: sh
    Behavior on ax { enabled: sn.glide; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on ay { enabled: sn.glide; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on aw { enabled: sn.glide; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on ah { enabled: sn.glide; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    // the windows on this screen (Hyprland), front ones first
    property var wins: []
    property int hoverWin: -1
    // the pointer (for the loupe)
    property real mx: -1
    property real my: -1
    property bool dragging: false

    property real t: 0
    Behavior on t { NumberAnimation { duration: sn.open ? 320 : 160; easing.type: Easing.OutCubic } }

    screen: {
        const l = Quickshell.screens
        for (let i = 0; i < l.length; i++) if (l[i].name === sn.outName) return l[i]
        return Mon.screen
    }
    visible: open || t > 0.01
    color: rec ? "transparent" : "black"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-snip"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    NPal { id: pal; theme: "shell"; alpha: 0.98; noGlass: true }
    readonly property color plate: Qt.alpha(pal.surface, Look.flat ? 1 : 0.95)
    readonly property string home: Quickshell.env("HOME")
    readonly property string outFile: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/rice-snip-out.png"

    Trigger {
        name: "snip-open"; fresh: true
        onFired: function(o) {
            const p = o.trim().split(/\s+/)
            if (p.length < 3) return
            sn.pic = p[1]
            sn.outName = p[2]
            const d = parseFloat(p[3]); sn.dpr = isNaN(d) || d <= 0 ? 1 : d
            sn.mode = ["region", "window", "screen"].indexOf(p[4]) >= 0 ? p[4] : "region"
            sn.purpose = p[5] === "rec" ? "rec" : "shot"
            const px = parseFloat(p[6]), py = parseFloat(p[7])
            sn.ox = isNaN(px) ? 0 : px; sn.oy = isNaN(py) ? 0 : py
            recCfg.running = true
            sn.glide = false
            sn.fresh(); sn.count = 0
            sn.setSel(0, 0, 0, 0)
            sn.wins = []; sn.hoverWin = -1; sn.busy = false
            sn.open = true; sn.t = 1
            ack.running = true
            if (!Wm.niri) winsProc.running = true
            if (sn.mode === "screen") sn.pickScreen()
            focusT.restart()
        }
    }
    Timer { id: focusT; interval: 30; onTriggered: keys.forceActiveFocus() }
    // tells rice-hotcorner the picture was taken in (else it falls back to the plain selection tool)
    Process { id: ack; command: ["bash", "-c", "printf '%s\\n' \"$(date +%s)\" > \"$HOME/.cache/rice/snip-ack\""] }
    // the record menu: sound and microphone as they are set (Settings > Dashboard > Recorder)
    Process {
        id: recCfg
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-hotcorner\" config"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); sn.recSound = j.rec_sound === true; sn.recMic = j.rec_mic === true; sn.draws = j.snip_edit !== false } catch (e) { } } }
    }
    function recSet(key, on) {
        Sfx.play("click")
        if (key === "rec_sound") recSound = on; else recMic = on
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-hotcorner\" set \"$1\" \"$2\"", "rec", key, on ? "true" : "false"])
    }
    function setDraws(on) { Sfx.play("click"); draws = on; Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-hotcorner\" set snip_edit \"$1\"", "_", on ? "true" : "false"]) }
    Process {
        id: winsProc
        command: Wm.sway || Wm.drift ? [Quickshell.env("HOME") + "/.local/bin/" + (Wm.drift ? "rice-drift" : "rice-sway"), "get"]
                          : Wm.mango ? ["bash", "-c", "printf '{\"m\":%s,\"c\":%s}' \"$(mmsg get all-monitors)\" \"$(mmsg get all-clients)\""]
                          : ["bash", "-c", "printf '{\"m\":%s,\"c\":%s}' \"$(hyprctl -j monitors)\" \"$(hyprctl -j clients)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    if (Wm.sway || Wm.drift) {
                        const s = j.mon.find(x => x.name === sn.outName) || j.mon.find(x => x.focused)
                        const w = j.win.filter(c => c.visible && !c.minimized && c.output === s.name && c.w > 4)
                        w.sort((a, b) => (b.fullscreen - a.fullscreen) || (b.is_floating - a.is_floating) || (b.is_focused - a.is_focused) || (Wm.recent.indexOf(a.id) - Wm.recent.indexOf(b.id)))
                        sn.wins = w.map(c => ({ x: c.x - s.x, y: c.y - s.y, w: c.w, h: c.h, title: c.title || c.app_id || "", app: c.app_id || "" }))
                        if (sn.mode === "window" && sn.mx >= 0) sn.hoverAt(sn.mx, sn.my)
                        return
                    }
                    if (Wm.mango) {
                        const s = j.m.monitors.find(x => x.name === sn.outName) || j.m.monitors.find(x => x.active)
                        const w = j.c.clients.filter(c => c.is_visible && !c.is_minimized && c.monitor === s.name && c.width > 4)
                        w.sort((a, b) => (b.is_floating - a.is_floating) || (b.is_focused - a.is_focused) || (Wm.recent.indexOf(a.id) - Wm.recent.indexOf(b.id)))
                        sn.wins = w.map(c => ({ x: c.x - s.x, y: c.y - s.y, w: c.width, h: c.height, title: c.title || c.appid || "", app: c.appid || "" }))
                        if (sn.mode === "window" && sn.mx >= 0) sn.hoverAt(sn.mx, sn.my)
                        return
                    }
                    const m = j.m.find(x => x.name === sn.outName) || j.m.find(x => x.focused)
                    if (!m) return
                    const ws = [m.activeWorkspace ? m.activeWorkspace.id : -1, m.specialWorkspace ? m.specialWorkspace.id : 0]
                    const l = j.c.filter(c => c.mapped !== false && !c.hidden && ws.indexOf(c.workspace.id) >= 0 && c.size[0] > 4)
                    // the special workspace and floating windows lie on top, then the one used last
                    l.sort((a, b) => (b.workspace.id < 0) - (a.workspace.id < 0) || (b.floating - a.floating) || (a.focusHistoryID - b.focusHistoryID))
                    sn.wins = l.map(c => ({ x: c.at[0] - m.x, y: c.at[1] - m.y, w: c.size[0], h: c.size[1],
                                            title: c.title || c["class"] || "", app: c["class"] || "" }))
                    if (sn.mode === "window" && sn.mx >= 0) sn.hoverAt(sn.mx, sn.my)
                } catch (e) { sn.wins = [] }
            }
        }
    }

    function setSel(x, y, w, h) { sx = x; sy = y; sw = w; sh = h; ax = x; ay = y; aw = w; ah = h }
    readonly property bool boxes: mode === "region" || mode === "text"      // you drag a box
    function pickScreen() { glide = true; setSel(0, 0, width, height) }
    function hoverAt(x, y) {
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i]
            if (x >= w.x && x < w.x + w.w && y >= w.y && y < w.y + w.h) {
                if (hoverWin !== i) {
                    hoverWin = i; glide = true
                    const cx = Math.max(0, w.x), cy = Math.max(0, w.y)
                    setSel(cx, cy, Math.min(width, w.x + w.w) - cx, Math.min(height, w.y + w.h) - cy)
                }
                return
            }
        }
        hoverWin = -1
        glide = true; setSel(0, 0, 0, 0)
    }
    function setMode(m) {
        if (m === "window" && Wm.niri) return
        if (m === "color" && rec) return
        fresh()
        mode = m
        Sfx.play("click")
        if (m === "screen") pickScreen()
        else if (m === "window") { hoverWin = -1; hoverAt(mx, my) }
        else { glide = true; setSel(0, 0, 0, 0) }
    }
    function cancel() {
        open = false; t = 0; busy = false; typing = null
        if (pic !== "-") Quickshell.execDetached(["rm", "-f", pic])
    }
    // the record menu: this part of the screen, in the whole desktop's pixels (the menu is gone before it starts)
    function startRec() {
        // V10: nothing chosen yet: the whole screen (the button did nothing before you had dragged a part)
        if (busy) return
        if (!hasSel) { setSel(0, 0, width, height) }
        busy = true
        Sfx.play("select")
        const g = Math.round(ox + sx) + "," + Math.round(oy + sy) + " " + Math.max(2, Math.round(sw)) + "x" + Math.max(2, Math.round(sh))
        open = false; t = 0
        Quickshell.execDetached(["bash", "-c", "sleep 0.35; exec \"$HOME/.local/bin/rice-hotcorner\" record geo \"$1\"", "rec", g])
    }
    // the color of the pixel under the pointer: a crop of that one pixel, rice-hotcorner reads and copies it
    function pickColor() {
        if (busy || rec || mx < 0) return
        busy = true
        Sfx.play("select")
        dot.cx = Math.floor(mx); dot.cy = Math.floor(my)
        dot.grabToImage(function(r) {
            const ok = r.saveToFile(sn.outFile)
            sn.open = false; sn.t = 0
            Quickshell.execDetached(["bash", "-c", "rm -f \"$1\"; " + (ok ? "\"$HOME/.local/bin/rice-hotcorner\" shot-done \"$2\" color" : "true"), "snip", sn.pic, sn.outFile])
        }, Qt.size(1, 1))
    }
    // the crop at full resolution (with what is drawn on it), handed to rice-hotcorner: save | copy | edit ...
    property string what: "save"
    function finish(w) {
        if (rec) { startRec(); return }
        if (busy || !hasSel) return
        const wrote = typing !== null
        commitText()
        what = w; busy = true
        Sfx.play("select")
        // (the last word you typed is drawn first)
        if (wrote) grabT.restart(); else grab()
    }
    Timer { id: grabT; interval: 90; onTriggered: sn.grab() }
    function grab() {
        const pw = Math.max(1, Math.round(sw * dpr)), ph = Math.max(1, Math.round(sh * dpr))
        crop.grabToImage(function(r) {
            const ok = r.saveToFile(sn.outFile)
            sn.open = false; sn.t = 0
            Quickshell.execDetached(["bash", "-c", "rm -f \"$1\"; " + (ok ? "\"$HOME/.local/bin/rice-hotcorner\" shot-done \"$2\" \"$3\""
                : "notify-send -a \"DarkShadowShell Reimagined\" 'Screenshot failed' 'The picture could not be written'"), "snip", sn.pic, sn.outFile, sn.what])
        }, Qt.size(pw, ph))
    }

    // one pixel of it (the Color mode)
    Item {
        id: dot
        property real cx: 0
        property real cy: 0
        z: -10; width: 1; height: 1; clip: true
        Image { x: -dot.cx; y: -dot.cy; width: sn.width; height: sn.height; source: frozen.source; smooth: true }
    }

    // ---------------- the frozen screen ----------------
    Image {
        id: frozen
        anchors.fill: parent
        source: sn.pic !== "" && sn.pic !== "-" ? "file://" + sn.pic : ""
        visible: !sn.rec
        // the picture has a new name every time, so it can be cached and shared by the crop and the loupe
        asynchronous: false
        smooth: true
        opacity: sn.t > 0 ? 1 : 0
    }

    // dim around the selection (all of it when nothing is chosen)
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.52 * t)
    Rectangle { x: 0; y: 0; width: parent.width; height: sn.hasSel ? sn.ay : parent.height; color: sn.scrim }
    Rectangle { visible: sn.hasSel; x: 0; y: sn.ay + sn.ah; width: parent.width; height: Math.max(0, parent.height - sn.ay - sn.ah); color: sn.scrim }
    Rectangle { visible: sn.hasSel; x: 0; y: sn.ay; width: sn.ax; height: sn.ah; color: sn.scrim }
    Rectangle { visible: sn.hasSel; x: sn.ax + sn.aw; y: sn.ay; width: Math.max(0, parent.width - sn.ax - sn.aw); height: sn.ah; color: sn.scrim }

    // ---------------- what is kept: the piece of the picture, what is hidden in it, what is drawn on it ----------------
    // a piece of the screen that nobody can read any more: the picture made tiny and big again, as soft clouds or as squares
    component Veil: Item {
        id: vl
        property var s: null
        readonly property bool soft: !!s && s.t === "blur"
        readonly property real cell: soft ? 13 : 11
        x: s ? Math.round(Math.min(s.x1, s.x2)) - crop.x : 0; y: s ? Math.round(Math.min(s.y1, s.y2)) - crop.y : 0
        width: s ? Math.round(Math.abs(s.x2 - s.x1)) : 0; height: s ? Math.round(Math.abs(s.y2 - s.y1)) : 0
        clip: true
        Repeater {
            model: vl.s ? (vl.soft ? 2 : 1) : 0
            delegate: Image {
                required property int index
                // (the second cloud lies half a cell further over the first one: no squares can be seen in it)
                readonly property real off: index * vl.cell / 2
                x: -vl.x - crop.x + off; y: -vl.y - crop.y + off; width: sn.width; height: sn.height; opacity: index ? 0.5 : 1
                source: frozen.source; sourceSize: Qt.size(Math.ceil(sn.width / vl.cell), Math.ceil(sn.height / vl.cell)); smooth: vl.soft; asynchronous: false
            }
        }
    }
    Item {
        id: crop
        visible: !sn.rec && sn.hasSel && sn.open
        x: sn.sx; y: sn.sy; width: Math.max(1, sn.sw); height: Math.max(1, sn.sh)
        clip: true
        Image { x: -crop.x; y: -crop.y; width: sn.width; height: sn.height; source: frozen.source; smooth: true }
        Repeater { model: sn.shapes.filter(sn.hides); delegate: Veil { required property var modelData; s: modelData } }
        Veil { s: sn.cur && sn.hides(sn.cur) ? sn.cur : null; visible: s !== null }
        Canvas {
            id: art
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); if (!sn.shapes.length) return; c.translate(-crop.x, -crop.y); for (const s of sn.shapes) if (!sn.hides(s)) Ink.draw(c, s, Fonts.main, Look.sq) }
        }
        Connections { target: crop; function onXChanged() { art.requestPaint() } function onYChanged() { art.requestPaint() } }
        // only the one you are drawing is drawn again while the mouse moves
        Canvas { id: live; anchors.fill: parent
            onPaint: { const c = getContext("2d"); c.reset(); if (!sn.cur || sn.hides(sn.cur)) return; c.translate(-crop.x, -crop.y); Ink.draw(c, sn.cur, Fonts.main, Look.sq) } }
    }

    // ---------------- the mouse ----------------
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: sn.edit && sn.tool !== "" && inside(mouseX, mouseY) ? (sn.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor) : sn.boxes ? (inside(mouseX, mouseY) && !sn.dragging ? Qt.SizeAllCursor : Qt.CrossCursor) : (sn.mode === "color" ? Qt.CrossCursor : Qt.PointingHandCursor)
        property string op: ""          // new | move | draw | t l b r and their pairs
        property real px: 0
        property real py: 0
        property var start: null
        function inside(x, y) { return sn.hasSel && x >= sn.sx && x <= sn.sx + sn.sw && y >= sn.sy && y <= sn.sy + sn.sh }
        function corner(x, y) {
            if (!sn.hasSel) return ""
            const r = 16, x2 = sn.sx + sn.sw, y2 = sn.sy + sn.sh
            if (x < sn.sx - r || x > x2 + r || y < sn.sy - r || y > y2 + r) return ""
            return (Math.abs(y - sn.sy) < r ? "t" : Math.abs(y - y2) < r ? "b" : "") + (Math.abs(x - sn.sx) < r ? "l" : Math.abs(x - x2) < r ? "r" : "")
        }
        // (a second move in the same frame changes nothing you could see)
        function drawTo(X, Y) {
            const s = sn.cur
            if (!s) return
            if (s.p) { const q = s.p[s.p.length - 1]; if (Math.hypot(X - q.x, Y - q.y) < 2) return; s.p.push({ x: X, y: Y }); live.requestPaint(); return }
            sn.cur = Object.assign({}, s, { x2: X, y2: Y }); live.requestPaint()
        }
        onPositionChanged: function(m) {
            sn.mx = m.x; sn.my = m.y
            if (sn.mode === "window" && !pressed) { sn.hoverAt(m.x, m.y); return }
            if (!sn.boxes || !pressed) return
            // (with two screens the mouse goes on past the edge: the box stays on this one, a recorder takes no part of two)
            const X = Math.max(0, Math.min(sn.width, m.x)), Y = Math.max(0, Math.min(sn.height, m.y)), dx = X - px, dy = Y - py
            const s = start
            if (op === "draw") { drawTo(X, Y); return }
            if (op === "") return
            if (op === "new") {
                sn.setSel(Math.min(px, X), Math.min(py, Y), Math.abs(dx), Math.abs(dy))
            } else if (op === "move") {
                sn.setSel(Math.max(0, Math.min(sn.width - s.w, s.x + dx)), Math.max(0, Math.min(sn.height - s.h, s.y + dy)), s.w, s.h)
            } else {
                let x1 = s.x, y1 = s.y, x2 = s.x + s.w, y2 = s.y + s.h
                if (op.indexOf("l") >= 0) x1 += dx; else if (op.indexOf("r") >= 0) x2 += dx
                if (op.indexOf("t") >= 0) y1 += dy; else if (op.indexOf("b") >= 0) y2 += dy
                sn.setSel(Math.min(x1, x2), Math.min(y1, y2), Math.abs(x2 - x1), Math.abs(y2 - y1))
            }
        }
        onPressed: function(m) {
            if (m.button === Qt.RightButton) { if (sn.cur) { sn.cur = null; live.requestPaint(); op = "" } else if (sn.tool !== "") sn.setTool("") ; else if (sn.hasSel && sn.boxes) sn.back(); else sn.cancel(); return }
            sn.mx = m.x; sn.my = m.y
            if (sn.mode === "color") { sn.pickColor(); return }
            if (sn.pop !== "") { sn.pop = ""; op = ""; return }
            if (!sn.boxes) return
            sn.glide = false
            px = m.x; py = m.y
            start = { x: sn.sx, y: sn.sy, w: sn.sw, h: sn.sh }
            if (sn.edit && sn.tool !== "") {
                sn.commitText()
                op = ""
                if (!inside(m.x, m.y)) return
                if (sn.tool === "step") { sn.addShape({ t: "step", x: m.x, y: m.y, n: sn.shapes.filter(function(s) { return s.t === "step" }).length + 1, c: sn.ink, w: sn.lw }); return }
                if (sn.tool === "text") { sn.typing = { x: m.x, y: m.y - Ink.fontPx(sn.lw) * 0.6 }; txt.forceActiveFocus(); return }
                op = "draw"
                const b = { t: sn.tool, c: sn.ink, w: sn.lw }
                sn.cur = sn.tool === "pen" || sn.tool === "mark" ? Object.assign(b, { p: [{ x: m.x, y: m.y }] }) : Object.assign(b, { x1: m.x, y1: m.y, x2: m.x, y2: m.y })
                return
            }
            const c = corner(m.x, m.y)
            op = c !== "" ? c : (inside(m.x, m.y) ? "move" : "new")
            if (op === "new") { if (sn.picked) sn.fresh(); sn.setSel(m.x, m.y, 0, 0) }
            sn.dragging = true
        }
        onReleased: function(m) {
            sn.dragging = false
            if (m.button !== Qt.LeftButton) return
            if (op === "draw") {
                const s = sn.cur
                sn.cur = null; op = ""; live.requestPaint()
                if (s && (s.p ? s.p.length > 1 : Math.abs(s.x2 - s.x1) + Math.abs(s.y2 - s.y1) > 5)) sn.addShape(s)
                return
            }
            const was = op
            op = ""
            if (sn.rec) { if (sn.mode !== "region" && sn.hasSel) sn.finish("save") }
            else if (!sn.boxes ? sn.mode !== "color" : was === "new") sn.pick()
        }
        onDoubleClicked: function(m) { if (sn.mode === "region" && sn.tool === "" && inside(m.x, m.y)) sn.finish("save") }
    }

    // the text you are typing, where you clicked
    TextInput {
        id: txt
        visible: sn.typing !== null
        x: sn.typing ? sn.typing.x : 0; y: sn.typing ? sn.typing.y : 0
        color: sn.ink; font.family: Fonts.main; font.pixelSize: Ink.fontPx(sn.lw); font.bold: true; cursorVisible: true
        onAccepted: sn.commitText()
        Keys.onEscapePressed: { sn.typing = null; text = ""; keys.forceActiveFocus() }
        Rectangle { z: -1; anchors.fill: parent; anchors.margins: -6; visible: parent.visible; radius: Look.sq ? 0 : Look.rk * 8; color: Qt.rgba(0, 0, 0, 0.28); border.width: 1; border.color: sn.ink }
    }

    // ---------------- the selection ----------------
    Item {
        id: frame
        visible: sn.hasSel || sn.aw > 2
        x: sn.ax; y: sn.ay; width: sn.aw; height: sn.ah
        opacity: sn.t
        readonly property bool grips: sn.boxes && !sn.busy && sn.tool === ""
        Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.85) }
        // round handles at the corners, a small bar in the middle of every side
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                width: 14; height: 14; radius: Look.sq ? 0 : Look.rk * 7
                scale: frame.grips ? 1 : 0; Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                x: (index % 2 === 0 ? 0 : sn.aw) - 7; y: (index < 2 ? 0 : sn.ah) - 7
                color: pal.primary; border.width: 3; border.color: "white"
            }
        }
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                readonly property bool flat: index < 2
                visible: frame.grips && (flat ? sn.aw : sn.ah) > 90
                width: flat ? 26 : 5; height: flat ? 5 : 26; radius: Look.sq ? 0 : Look.rk * 2.5; color: "white"
                x: flat ? sn.aw / 2 - 13 : (index === 2 ? 0 : sn.aw) - 2.5; y: flat ? (index === 0 ? 0 : sn.ah) - 2.5 : sn.ah / 2 - 13
            }
        }
        // its size, in real pixels: over the box (under its top edge when there is no room)
        Rectangle {
            id: sizePill
            visible: sn.hasSel
            readonly property bool above: sn.ay > 44
            x: Math.max(8 - sn.ax, Math.min(sn.width - sn.ax - width - 8, (sn.aw - width) / 2))
            y: above ? -height - 10 : 10
            width: sizeRow.implicitWidth + 22; height: 28; radius: Look.sq ? 0 : Look.rk * 14
            color: pal.primary
            Row {
                id: sizeRow
                anchors.centerIn: parent
                spacing: 8
                Text { anchors.verticalCenter: parent.verticalCenter; visible: sn.mode === "window" && sn.hoverWin >= 0 && !!sn.wins[sn.hoverWin]
                    text: visible ? sn.wins[sn.hoverWin].app : ""; color: pal.inkPrimary; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                Text { anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(sn.sw * sn.dpr) + " × " + Math.round(sn.sh * sn.dpr)
                    color: pal.inkPrimary; font.family: Fonts.numbers; font.pixelSize: 12; font.weight: Font.DemiBold }
            }
        }
    }

    // ---------------- the loupe (while you drag a box) ----------------
    Item {
        id: loupe
        readonly property real size: 132
        readonly property real zoom: 6
        visible: !sn.rec && sn.mx >= 0 && (sn.mode === "color" || (sn.dragging && sn.boxes && ma.op !== "move"))
        x: Math.min(sn.width - size - 16, sn.mx + 24)
        y: sn.my + 24 + size > sn.height ? sn.my - size - 24 : sn.my + 24
        width: size; height: size
        // the few pixels around the pointer: the frozen picture again (the same texture, nothing is loaded twice),
        // drawn six times bigger and cut to the frame. Plain clipping, which every graphics driver does the same way
        // (V4.75 used a shader mask here, which could come out empty)
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (12); color: "black" }
        Item {
            anchors.fill: parent; anchors.margins: 3
            clip: true
            Image {
                source: frozen.source
                smooth: false
                width: sn.width * loupe.zoom; height: sn.height * loupe.zoom
                x: parent.width / 2 - (sn.mx + 0.5) * loupe.zoom
                y: parent.height / 2 - (sn.my + 0.5) * loupe.zoom
            }
        }
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (12); color: "transparent"; border.width: 3; border.color: pal.primary }
        // the pixel under the pointer
        Rectangle { anchors.centerIn: parent; width: loupe.zoom + 4; height: loupe.zoom + 4; color: "transparent"; border.width: 2; border.color: "white" }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.bottom; anchors.topMargin: 8
            width: posT.implicitWidth + 18; height: 24; radius: Look.sq ? 0 : Look.rk * (12); color: pal.surface
            Text { id: posT; anchors.centerIn: parent; text: Math.round(sn.mx * sn.dpr) + ", " + Math.round(sn.my * sn.dpr)
                color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 11 }
        }
    }

    // ---------------- the bars ----------------
    component Key: Rectangle {
        id: kb
        property string icon: ""
        property string label: ""            // with a word beside it
        property string tip: ""
        property bool on: false
        property color onColor: pal.primary
        property color onInk: pal.inkPrimary
        property bool dim: false
        signal hit()
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: label !== "" ? kbRow.implicitWidth + 32 : 42; height: 42
        radius: Look.sq ? 0 : Look.rk * (label !== "" ? 21 : on || kbM.pressed ? 13 : 21)
        Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        color: on ? onColor : kbM.containsMouse && !dim ? pal.cardHi : "transparent"
        Behavior on color { ColorAnimation { duration: 160 } }
        opacity: dim ? 0.35 : 1
        scale: kbM.pressed ? 0.94 : 1; Behavior on scale { NumberAnimation { duration: 120 } }
        Row {
            id: kbRow
            anchors.centerIn: parent
            spacing: 8
            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 20; name: kb.icon; glyph: ""; color: kb.on ? kb.onInk : pal.fg }
            Text { visible: kb.label !== ""; anchors.verticalCenter: parent.verticalCenter; text: kb.label; color: kb.on ? kb.onInk : pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
        }
        MouseArea { id: kbM; anchors.fill: parent; hoverEnabled: true; enabled: !kb.dim; cursorShape: Qt.PointingHandCursor; onClicked: kb.hit() }
        Rectangle {
            visible: kbM.containsMouse && kb.tip !== "" && sn.pop === ""
            anchors.horizontalCenter: parent.horizontalCenter; y: -height - 14
            width: tipT.implicitWidth + 20; height: 28; radius: Look.sq ? 0 : Look.rk * 10; color: pal.fg
            Text { id: tipT; anchors.centerIn: parent; text: kb.tip; color: Qt.alpha(pal.surface, 1); font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
        }
    }
    component Cut: Rectangle { anchors.verticalCenter: parent ? parent.verticalCenter : undefined; width: 1; height: 24; color: pal.line }
    component Plate: Rectangle {
        height: 54; radius: Look.sq ? 0 : Look.rk * 27; color: sn.plate; border.width: 1; border.color: pal.line
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }     // clicks on a bar never start a box
    }
    // the button that does it: a soft square beside the bar
    component Do: Rectangle {
        id: dob
        property string icon: ""
        property color base: pal.primary
        property color inkc: pal.inkPrimary
        signal hit()
        width: 54; height: 54; radius: Look.sq ? 0 : Look.rk * (doM.pressed ? 27 : 18); color: doM.containsMouse ? Qt.lighter(base, 1.08) : base
        Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 160 } }
        scale: doM.pressed ? 0.94 : 1; Behavior on scale { NumberAnimation { duration: 120 } }
        MIcon { anchors.centerIn: parent; size: 24; name: dob.icon; glyph: ""; color: dob.inkc }
        MouseArea { id: doM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dob.hit() }
    }

    // ---- the first one: what to take
    Item {
        id: bar
        readonly property real k: sn.edit ? 0 : sn.t
        visible: opacity > 0.01
        opacity: k; Behavior on opacity { NumberAnimation { duration: 180 } }
        enabled: !sn.edit
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 64 + (1 - k) * 40
        width: barP.width + 10 + 54; height: 54
        Shadow { anchors.fill: barP; radius: barP.radius; on: Look.shadows }
        Plate {
            id: barP
            width: barRow.implicitWidth + 12
            Row {
                id: barRow
                anchors.centerIn: parent
                spacing: 3
                Key { icon: "screenshot_region"; label: sn.rec ? "" : Tr.t("Screenshot"); tip: sn.rec ? Tr.t("Screenshot") : ""; on: !sn.rec && (sn.mode === "region" || sn.mode === "window" || sn.mode === "screen")
                    onHit: if (sn.rec) { sn.cancel(); sn.later(0.3, "shot", "region") } else sn.setMode("region") }
                Key { icon: "radio_button_checked"; label: sn.rec ? Tr.t("Record") : ""; tip: sn.rec ? "" : Tr.t("Record the screen"); on: sn.rec; onColor: "#ff6b6b"; onInk: "#2a0a0a"
                    onHit: if (!sn.rec) { sn.cancel(); sn.later(0.3, "record", "region") } }
                Key { visible: !sn.rec; icon: "text_fields"; label: sn.mode === "text" ? Tr.t("Text") : ""; tip: sn.mode === "text" ? "" : Tr.t("Copy the text") + "  T"; on: sn.mode === "text"; onHit: sn.setMode("text") }
                Key { visible: !sn.rec; icon: "colorize"; label: sn.mode === "color" ? Tr.t("Color") : ""; tip: sn.mode === "color" ? "" : Tr.t("Copy a color") + "  C"; on: sn.mode === "color"; onHit: sn.setMode("color") }
                Cut { }
                Key { icon: "crop_free"; tip: Tr.t("Region") + "  1"; on: sn.mode === "region"; onColor: pal.container; onInk: pal.inkContainer; onHit: sn.setMode("region") }
                Key { icon: "select_window"; tip: Tr.t("Window") + "  2"; dim: Wm.niri; on: sn.mode === "window"; onColor: pal.container; onInk: pal.inkContainer; onHit: sn.setMode("window") }
                Key { icon: "monitor"; tip: Tr.t("Screen") + "  3"; on: sn.mode === "screen"; onColor: pal.container; onInk: pal.inkContainer; onHit: sn.setMode("screen") }
                Cut { }
                Key { visible: sn.rec; on: sn.recSound; onColor: pal.container; onInk: pal.inkContainer; icon: sn.recSound ? "volume_up" : "volume_off"; tip: Tr.t("Computer sound"); onHit: sn.recSet("rec_sound", !sn.recSound) }
                Key { visible: sn.rec; on: sn.recMic; onColor: pal.container; onInk: pal.inkContainer; icon: sn.recMic ? "mic" : "mic_off"; tip: Tr.t("Microphone"); onHit: sn.recSet("rec_mic", !sn.recMic) }
                Key { visible: !sn.rec; icon: "edit"; tip: sn.draws ? Tr.t("Draw on it first") : Tr.t("Save it at once"); on: sn.draws; onHit: sn.setDraws(!sn.draws) }
                Key { visible: !sn.rec; icon: "timer"; label: sn.wait > 0 ? sn.wait + " s" : ""; tip: sn.wait > 0 ? "" : Tr.t("Take it a few seconds later"); on: sn.wait > 0; onColor: pal.container; onInk: pal.inkContainer
                    onHit: { Sfx.play("click"); sn.wait = ({ 0: 3, 3: 5, 5: 10, 10: 0 })[sn.wait] } }
                Key { icon: "settings"; tip: Tr.t("Settings"); onHit: { sn.cancel(); Quickshell.execDetached(["bash", "-c", "exec \"$HOME/.local/bin/rice-settings\" 5"]) } }
                Key { icon: "close"; tip: Tr.t("Cancel") + "  Esc"; onHit: sn.cancel() }
            }
        }
        Shadow { anchors.fill: shoot; radius: shoot.radius; on: Look.shadows }
        Do { id: shoot; anchors.right: parent.right; icon: sn.rec ? "fiber_manual_record" : "photo_camera"; base: sn.rec ? "#ff6b6b" : pal.primary; inkc: sn.rec ? "#2a0a0a" : pal.inkPrimary; onHit: sn.shootNow() }
    }
    // the camera: what is marked, else the whole screen; with the timer on, later
    function shootNow() {
        if (rec) { finish("save"); return }
        if (wait > 0) { Sfx.play("select"); countDown(); return }
        if (!hasSel) { glide = true; setSel(0, 0, width, height) }
        if (mode === "color" || mode === "text") mode = "screen"
        pick()
    }

    // ---- the second one, at the box: what to draw on it and what to do with it
    Item {
        id: inkBar
        readonly property real k: sn.edit ? 1 : 0
        visible: opacity > 0.01
        opacity: k * sn.t; Behavior on opacity { NumberAnimation { duration: 200 } }
        enabled: sn.edit
        width: inkP.width + 10 + 54; height: 54
        readonly property bool under: sn.ay + sn.ah + 20 + height < sn.height - 8
        readonly property bool over: !under && sn.ay - 54 - height > 8
        x: Math.max(12, Math.min(sn.width - width - 12, sn.ax + (sn.aw - width) / 2))
        y: (under ? sn.ay + sn.ah + 20 : over ? sn.ay - 54 - height : sn.ay + sn.ah - height - 28) + (1 - k) * 18
        Shadow { anchors.fill: inkP; radius: inkP.radius; on: Look.shadows }
        Plate {
            id: inkP
            width: inkRow.implicitWidth + 12
            Row {
                id: inkRow
                anchors.centerIn: parent
                spacing: 3
                Key { icon: "arrow_back"; tip: Tr.t("Choose again"); onHit: { Sfx.play("click"); sn.back() } }
                Cut { }
                Repeater {
                    model: [["", "crop_free", "Move and resize"], ["pen", "draw", "Pen"], ["mark", "ink_highlighter", "Marker"], ["arrow", "arrow_outward", "Arrow"], ["box", "rectangle", "Box"], ["oval", "circle", "Circle"],
                            ["text", "title", "Text"], ["step", "counter_1", "Numbers"], ["blur", "blur_on", "Blur"], ["pixel", "grid_on", "Pixels"]]
                    delegate: Key { required property var modelData; required property int index; icon: modelData[1]; tip: Tr.t(modelData[2]) + (index > 0 ? "  " + index : ""); on: sn.tool === modelData[0]; onHit: sn.setTool(modelData[0]) }
                }
                // the color and how thick it is
                Item {
                    id: inkDot
                    anchors.verticalCenter: parent.verticalCenter; width: 42; height: 42
                    Rectangle { anchors.centerIn: parent; width: 24; height: 24; radius: Look.sq ? 0 : Look.rk * 12; color: sn.ink; border.width: 2; border.color: idM.containsMouse || sn.pop === "color" ? pal.fg : pal.line; Behavior on color { ColorAnimation { duration: 160 } } }
                    MouseArea { id: idM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); sn.pop = sn.pop === "color" ? "" : "color" } }
                }
                Cut { }
                Key { icon: "undo"; tip: Tr.t("Undo") + "  Ctrl+Z"; dim: sn.shapes.length === 0; onHit: { Sfx.play("click"); sn.undo() } }
                Key { icon: "redo"; tip: Tr.t("Redo") + "  Ctrl+Y"; dim: sn.undone.length === 0; onHit: { Sfx.play("click"); sn.redo() } }
                Cut { }
                Key { icon: "content_copy"; tip: Tr.t("Copy") + "  Ctrl+C"; onHit: sn.finish("copy") }
                Key { icon: "push_pin"; tip: Tr.t("Pin it on the screen") + "  P"; onHit: sn.finish("pin") }
                Key { icon: "document_scanner"; tip: Tr.t("Copy the text") + "  T"; onHit: sn.finish("ocr") }
                Key { id: moreK; icon: "more_horiz"; tip: Tr.t("More"); on: sn.pop === "more"; onColor: pal.container; onInk: pal.inkContainer; onHit: { Sfx.play("click"); sn.pop = sn.pop === "more" ? "" : "more" } }
            }
        }
        Shadow { anchors.fill: doneB; radius: doneB.radius; on: Look.shadows }
        Do { id: doneB; anchors.right: parent.right; icon: "check"; onHit: sn.finish("save") }

        // the colors and the three sizes
        Plate {
            id: colP
            readonly property bool open: sn.pop === "color"
            width: colRow.implicitWidth + 26; height: 50; radius: Look.sq ? 0 : Look.rk * 25
            x: Math.max(0, Math.min(inkBar.width - width, inkRow.x + inkDot.x + 21 - width / 2)); y: inkBar.over || !inkBar.under ? -height - 10 : inkBar.height + 10
            opacity: open ? 1 : 0; visible: opacity > 0.01; scale: open ? 1 : 0.94
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Row {
                id: colRow
                anchors.centerIn: parent
                spacing: 4
                Repeater { model: sn.inks
                    delegate: Item { required property int index; required property string modelData; width: 34; height: 40
                        Rectangle { anchors.centerIn: parent; width: sn.ci === parent.index ? 28 : 22; height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: parent.modelData; border.width: sn.ci === parent.index ? 3 : 1; border.color: sn.ci === parent.index ? pal.fg : pal.line
                            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); sn.ci = parent.index } } } }
                Cut { }
                Repeater { model: 3
                    delegate: Item { required property int index; width: 34; height: 40
                        Rectangle { anchors.centerIn: parent; width: 7 + parent.index * 6; height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: sn.sz === parent.index ? pal.primary : pal.dim }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); sn.sz = parent.index } } } }
            }
        }
        // what else can be done with it
        Plate {
            id: moreP
            readonly property bool open: sn.pop === "more"
            width: moreRow.implicitWidth + 12; height: 54
            x: inkP.width - width; y: inkBar.over || !inkBar.under ? -height - 10 : inkBar.height + 10
            opacity: open ? 1 : 0; visible: opacity > 0.01; scale: open ? 1 : 0.94
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Row {
                id: moreRow
                anchors.centerIn: parent
                spacing: 3
                Key { icon: "translate"; label: Tr.t("Translate"); onHit: sn.finish("translate") }
                Key { icon: "image_search"; label: Tr.t("Search"); onHit: sn.finish("search") }
                Key { icon: "qr_code_scanner"; label: Tr.t("QR code"); onHit: sn.finish("qr") }
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: bar.y + bar.height + 14
        opacity: 0.85 * bar.opacity; visible: opacity > 0.01
        text: sn.rec ? (sn.mode === "region" ? Tr.t("Drag to choose · Enter starts recording · Esc cancels")
                : sn.mode === "window" ? Tr.t("Click a window to record it · Esc cancels")
                : Tr.t("Click or Enter records the whole screen · Esc cancels"))
            : sn.mode === "text" ? Tr.t("Drag over a text to copy it · Esc cancels")
            : sn.mode === "window" ? Tr.t("Click a window · Esc cancels")
            : sn.mode === "color" ? Tr.t("Click a pixel to copy its color · Esc cancels")
            : Tr.t("Drag to choose · the camera takes the whole screen · Esc cancels")
        color: "white"; style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.5)
        font.family: Fonts.main; font.pixelSize: 12
    }

    // ---- the seconds until the picture is taken: a small window of its own, so everything under it can be used
    LazyLoader {
        active: sn.count > 0
        PanelWindow {
            screen: sn.screen
            color: "transparent"
            anchors { top: true }
            margins { top: 70 }
            implicitWidth: 150; implicitHeight: 76
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "rice-snip-count"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { }
            Rectangle {
                anchors.centerIn: parent
                width: cntRow.implicitWidth + 40; height: 56; radius: Look.sq ? 0 : Look.rk * 28; color: sn.plate; border.width: 1; border.color: pal.line
                Row { id: cntRow; anchors.centerIn: parent; spacing: 12
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 22; name: "photo_camera"; glyph: ""; color: pal.primary }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: sn.count; color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 26; font.weight: Font.Bold } }
            }
        }
    }

    // ---------------- keys ----------------
    Item {
        id: keys
        focus: true
        Keys.onPressed: function(e) {
            const k = e.key, ctrl = (e.modifiers & Qt.ControlModifier) !== 0
            const tools = ["pen", "mark", "arrow", "box", "oval", "text", "step", "blur", "pixel"]
            if (k === Qt.Key_Escape) { if (sn.pop !== "") sn.pop = ""; else if (sn.tool !== "") sn.setTool(""); else sn.cancel() }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) { if (sn.rec || sn.hasSel) sn.finish(sn.mode === "text" ? "ocr" : "save"); else sn.shootNow() }
            else if (ctrl && k === Qt.Key_C) { if (!sn.rec) sn.finish("copy") }
            else if (ctrl && k === Qt.Key_S) { if (!sn.rec) sn.finish("save") }
            else if (ctrl && (k === Qt.Key_Y || (k === Qt.Key_Z && (e.modifiers & Qt.ShiftModifier)))) sn.redo()
            else if (ctrl && k === Qt.Key_Z) sn.undo()
            else if (ctrl && k === Qt.Key_A) sn.setMode("screen")
            else if (sn.edit && k >= Qt.Key_1 && k <= Qt.Key_9) sn.setTool(tools[k - Qt.Key_1])
            else if (k === Qt.Key_E && !sn.rec && sn.hasSel) sn.finish("edit")
            else if (k === Qt.Key_T && !sn.rec) { if (sn.hasSel) sn.finish("ocr"); else sn.setMode("text") }
            else if (k === Qt.Key_L && !sn.rec) sn.finish("translate")
            else if (k === Qt.Key_G && !sn.rec) sn.finish("search")
            else if (k === Qt.Key_Q && !sn.rec) sn.finish("qr")
            else if (k === Qt.Key_P && !sn.rec) sn.finish("pin")
            else if (sn.edit) return
            else if (k === Qt.Key_4 || k === Qt.Key_C) sn.setMode("color")
            else if (k === Qt.Key_1 || k === Qt.Key_R) sn.setMode("region")
            else if (k === Qt.Key_2 || k === Qt.Key_W) sn.setMode("window")
            else if (k === Qt.Key_3 || k === Qt.Key_S || k === Qt.Key_F) sn.setMode("screen")
            else return
            e.accepted = true
        }
    }
}
