import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

// Edit mode (SUPER + ALT + W, the desktop's menu). V8.10: the desktop steps back into a picture of itself, and beside it is
// what you can change. Desktop: drag the widgets, pull a corner, the clock has its own panel (InspectClock.qml). Lock
// screen: the same for its clock, the music and your name (InspectLock.qml). Dock: the screen comes back to its full size,
// so you see the real dock change. Cancel puts everything back as it was, Done keeps it.
PanelWindow {
    screen: root ? root.editScreen : Mon.widgetScreen
    id: ed
    property var root
    property string sel: ""
    // V9.1.7: whose widgets these are: the desktop's, or the lock screen's (LockDesk.qml)
    LockDesk { id: ld; desk: ed.root; onTouched: if (ed.lockOld) ed.lset("style", "depth", false) }
    // the lock screen's style: a scene is shown here as it is; Cards, Glance and Classic have no picture here, they become Depth
    readonly property string lockScene: ["atom", "orbit", "horizon", "poster", "stage", "recap"].indexOf(lockCfg.style || "") >= 0 ? lockCfg.style : ""
    readonly property bool lockOld: ["cards", "glance", "classic", "dynamic"].indexOf(lockCfg.style || "") >= 0
    readonly property var lockDesk: ld
    readonly property var book: mode === "lock" ? ld : root
    readonly property var cat: book ? book.allWidgets : []
    // V4.93: a widget of a family (Music, Weather, System, Date) shows the family's styles
    readonly property var selInfo: book && sel !== "" ? book.infoOf(sel) : null
    readonly property bool selFlat: !!selInfo && selInfo.free === true && !selInfo.term         // the visualizer: along an edge
    readonly property var selWin: sel !== "" && book && book.wins[sel] ? book.wins[sel] : null
    // ---------- desktop | lock | dock ----------
    property string mode: "desktop"
    function go(m) {
        if (m === mode) return
        settleT.stop(); settle()
        sel = ""; part = m === "lock" ? "widgets" : ""; mode = m
        past = []; future = []; settled = look(book)
        if (m === "lock") lockIn.restart()
        if (m === "dock") root.editSec = "dock"
        shelf = home
        keys.forceActiveFocus()
    }
    // ---------- the picture: 0 the whole screen .. 1 in its frame ----------
    property bool ready: false                // the wallpaper and the bar's picture are there
    property bool leaving: false
    property real pv: ready && outputsReady && !leaving && mode !== "dock" ? 1 : 0
    Behavior on pv { NumberAnimation { duration: Look.ms(560); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    // V10.01: in and out without a cut. In: the screen as it was lies over the picture (`was`) and fades while it gets smaller, windows
    // and all. Out (and on the way to the dock's tab): the picture fills the screen again, the widgets go back into their own windows
    // behind it, and it fades. Nothing of the editor ever stands over your windows
    onPvChanged: if (pv < 0.002 && ready && !out && (leaving || mode === "dock")) hand()
    property bool out: false
    property real veil: 1
    NumberAnimation { id: veilA; target: ed; property: "veil"; onFinished: if (ed.out) ed.away() }
    function fade(to, ms) { veilA.stop(); veilA.from = veil; veilA.to = to; veilA.duration = Look.ms(ms); veilA.start() }
    function hand() {
        out = true; handT.restart()
        if (host.width < 1 || !desk.visible || !host.grabToImage(function(r) { ed.gaveUp(r.url) }, Qt.size(Math.ceil(host.width * previewMask.dpr), Math.ceil(host.height * previewMask.dpr)))) gaveUp("")
    }
    Timer { id: handT; interval: 260; onTriggered: ed.gaveUp("") }
    property bool gave: false
    function gaveUp(url) { if (!out || gave) return; gave = true; handT.stop(); keep.source = url; Look.editHost = null; goneT.restart() }
    Timer { id: goneT; interval: 70; onTriggered: ed.fade(0, 200) }
    function away() { if (leaving) { root.finishEditing(); return } out = false; gave = false; keep.source = "" }
    onModeChanged: {
        if (mode === "dock") { shelf = false; return }
        if (out) { handT.stop(); goneT.stop(); out = false; gave = false; keep.source = ""; fade(1, 120) }
        else if (ready && pv < 0.01) { veil = 0; fade(1, 220) }
    }
    // Reserve the lower corner for the widget picker on portrait displays.
    readonly property bool tall: desktopH > desktopW
    readonly property bool widePicker: tall && mode === "desktop"
    readonly property int sideW: widePicker ? Math.max(1, pw - 56) : tall ? Math.max(1, Math.min(pw - 56, 460)) : Math.min(360, Math.max(1, pw - 112))
    property var outputs: []
    property bool outputsReady: false
    readonly property var outputGeometry: screen ? outputs.find(o => o.name === screen.name) : null
    // The compositor reports dimensions after rotation, even when Qt still reports the native mode.
    Process {
        running: true
        command: [Quickshell.env("HOME") + "/.local/bin/rice-wm", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { ed.outputs = JSON.parse(text) } catch (_) { ed.outputs = [] }
            }
        }
        onExited: ed.outputsReady = true
    }
    readonly property real desktopW: Math.max(1, outputGeometry ? outputGeometry.width : screen ? screen.width : width)
    readonly property real desktopH: Math.max(1, outputGeometry ? outputGeometry.height : screen ? screen.height : height)
    readonly property real pw: width > 1 ? Math.min(width, desktopW) : desktopW
    readonly property real ph: height > 1 ? Math.min(height, desktopH) : desktopH
    // V10: the desktop is the gallery's: the picture, and every widget around it. The panel at the side is there only for something
    // that has more to set (the clock, the visualizer, a terminal). sd: 1 while there is room for it beside the picture
    readonly property bool home: !tall && mode === "desktop"
    property string making: ""                 // V10: the widget of your own that lies on the sheet (OwnMaker.qml)
    property bool makeNew: false               // it was made just now with the button at the top: Cancel takes it away again
    readonly property var owns: ["own", "own2", "own3", "own4"]
    readonly property string ownFree: { if (!book) return ""; const l = owns.filter(function(i) { return !book.enabledOf(i) && !root.enabledOf(i) }); return l.find(function(i) { return !book.wc(i).make }) || l[0] || "" }
    function create() {
        Sfx.play("select")
        if (ownFree === "") { makeNew = false; making = owns.indexOf(sel) >= 0 ? sel : "own"; return }
        const id = ownFree
        makeNew = true; book.addWidget(id); sel = ""; making = id
    }
    function made() {
        const id = making, gone = makeNew && !madeIt
        making = ""; makeNew = false; madeIt = false; keys.forceActiveFocus()
        if (gone) book.removeWidget(id); else sel = id
    }
    property bool madeIt: false
    readonly property string more: !home || sel === "" ? "" : sel === "clock" ? "clock" : sel === "visualizer" ? "visualizer" : ["term", "term2", "term3"].indexOf(sel) >= 0 ? "terminal" : ""
    property real sd: !home || more !== "" ? 1 : 0
    Behavior on sd { NumberAnimation { duration: Look.ms(480); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    readonly property real previewW: Math.max(1, pw - 56 - (tall ? 0 : (sideW + 28) * sd))
    readonly property real portraitPanelH: Math.min(420, Math.max(220, ph * 0.25))
    readonly property real previewH: Math.max(1, tall && mode === "desktop" ? ph - 214 - portraitPanelH : (ph - 184) * (tall ? 0.52 : 1))
    // V10: the widget gallery (WidgetShelf.qml): the picture makes room for it. sh: 0 without .. 1 with it
    property bool shelf: false
    readonly property bool canShelf: !tall && mode !== "dock"
    onCanShelfChanged: if (!canShelf) shelf = false; else if (home) shelf = true
    onSelChanged: if (sel === "" && home && shelf) shelfV.focusIn()
    onShelfChanged: { if (shelf) { if (!home) sel = ""; if (mode === "lock") part = "widgets"; shelfV.focusIn() } else keys.forceActiveFocus() }
    property real sh: shelf ? 1 : 0
    Behavior on sh { NumberAnimation { duration: Look.ms(520); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    readonly property real kOld: Math.min(1, previewW / desktopW, previewH / desktopH)
    readonly property real kShelf: Math.min(1, (pw - 2 * 270) / desktopW, (ph * 0.52) / desktopH)
    readonly property real k1: kOld + (kShelf - kOld) * sh
    // beside the gallery the panel is as wide as its column of looks
    readonly property real panelW: home && shelf ? Math.max(280, Math.min(sideW, (pw - desktopW * kShelf) / 2 - 44)) : sideW
    readonly property real panelX: home && shelf ? pw - panelW - 28 : sideX
    readonly property real panelH: home && shelf ? desktopH * kShelf : sideHeight
    readonly property real sideX: tall && mode === "lock" ? Math.round((pw - sideW) / 2) : pw - sideW - 28
    readonly property real sideY: tall && mode !== "dock" ? (mode === "desktop" ? ph - sideEnd - portraitPanelH : Math.round(84 + desktopH * k1 + 18)) : 84
    readonly property real sideHeight: tall && mode === "desktop" ? portraitPanelH : ph - sideY - sideEnd
    readonly property real sideEnd: tall ? 92 : 28               // (the buttons at the bottom stay free)
    readonly property real k: 1 - (1 - k1) * pv
    readonly property real ox: pv * (tall ? (pw - desktopW * k1) / 2 : (28 + (previewW - desktopW * k1) / 2) * (1 - sh) + (pw - desktopW * k1) / 2 * sh)
    readonly property real oy: pv * (tall ? 84 : 84 + (ph - 184 - desktopH * k1) / 2 * (1 - sh))
    readonly property bool solid: pv > 0.001 || out || (ready && mode !== "dock")
    // V9.7.2: the small soft copy of the wallpaper for the widgets' glass is read only while the editor's stage is
    // there and something can show it (not while the dock is edited, nor while the wallpaper is a video)
    readonly property bool glassOn: solid && Look.blur && !Look.flat && mode !== "dock"
    function leave() { if (leaving) return; ld.flush(); if (pv < 0.002) { Look.editHost = null; root.finishEditing(); return } sel = ""; leaving = true; leaveT.start() }
    Timer { id: leaveT; interval: 1500; onTriggered: ed.root.finishEditing() }
    // Cancel: the first look again, and the lock screen as it was
    property string first: ""
    property string lockFirst: ""
    function cancel() {
        settleT.stop()
        if (first !== "" && look(root) !== first) put(first, root)
        if (lockFirst !== "" && look(ld) !== lockFirst) put(lockFirst, ld)
        ld.flush()
        for (const k in lockWas) if (lockCfg[k] !== lockWas[k]) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-lock", "set", k, String(lockWas[k] === true ? "on" : lockWas[k] === false ? "off" : lockWas[k])])
        leave()
    }
    // the bar as it looks now (it lies under this window)
    readonly property string desktopWallpaper: (screen ? Walls.of(screen.name) : "") || (root ? root.wallpaper : "")
    readonly property string barPic: Quickshell.env("HOME") + "/.cache/rice/edit-bar.ppm"
    readonly property var barRef: root ? root.barRef : null
    readonly property bool barShown: !!barRef && barRef.screen === screen && barRef.on && !barRef.hideOn
    readonly property int barPart: barShown ? barRef.barH + barRef.gap * 2 + (barRef.flow ? barRef.flowR : 0) : 0
    Process {
        id: shotP
        running: true
        command: ["bash", "-c", "grim -l 1 -t ppm -o \"$1\" \"$2.tmp\" && mv \"$2.tmp\" \"$2\"", "_", ed.screen ? ed.screen.name : "", ed.barPic]
        onExited: function(c) { if (c !== 0) { readyT.restart(); return } barImg.source = ""; barImg.source = "file://" + ed.barPic; was.source = ""; was.source = "file://" + ed.barPic; readyT.restart() }
    }
    Timer { id: readyT; interval: 30; onTriggered: if (was.status === Image.Loading || (was.status !== Image.Ready && wallImg.status === Image.Loading)) restart(); else ed.ready = true }
    Timer { interval: 1500; running: true; onTriggered: ed.ready = true }

    // ---------- the lock screen ----------
    property var lockCfg: ({})
    property var lockWas: ({})
    property int lockRev: 0
    property string part: ""                  // widgets | clock | side | user | back
    property bool depthBusy: false
    readonly property var lockKeys: ["depth", "d_look", "d_stack", "d_size", "d_tall", "d_x", "d_y", "d_color", "d_dim", "d_side", "media", "notifications", "avatar", "power", "greeting", "date", "style"]
    Process { id: lockP; running: true; command: [Quickshell.env("HOME") + "/.local/bin/rice-lock", "state"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text), w = {}; ed.lockKeys.forEach(function(k) { w[k] = j[k] }); ed.lockWas = w; ed.lockCfg = j; ed.lockRev++; ld.load(j); ed.lockFirst = ed.look(ld); if (ed.mode === "lock") ed.settled = ed.lockFirst } catch (e) { } } } }
    property var napps: []
    Process { running: true; command: [Quickshell.env("HOME") + "/.local/bin/rice-lock", "notif-apps"]
        stdout: StdioCollector { onStreamFinished: { try { ed.napps = JSON.parse(text) } catch (e) { } if (ed.napps.length === 0) ed.napps = [{ app: "Discord", n: 2, icon: "" }, { app: "Telegram", n: 1, icon: "" }] } } }
    function lget(k, d) { return lockCfg[k] !== undefined ? lockCfg[k] : d }
    function lset(k, v, live) {
        const c = Object.assign({}, lockCfg); c[k] = v; lockCfg = c; lockRev++
        if (!live) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-lock", "set", k, v === true ? "on" : v === false ? "off" : String(v)])
        // what you change is what you see when it locks
        if (!live && k !== "style" && lockCfg.style !== "depth" && (lockOld || k === "depth" || (k.indexOf("d_") === 0 && k !== "d_side"))) lset("style", "depth", false)
    }
    readonly property var clockNames: ({ style: "d_look", size: "d_size", tall: "d_tall", stack: "d_stack", tint: "d_color", depth: "depth" })
    function clockGet(k, d) {
        if (mode === "lock") { const v = lget(clockNames[k], d); return k === "style" && v === "line" ? "pen" : v }
        if (k === "style") return root.styleOf("clock")
        if (k === "size") return selWin ? selWin.sc : 1
        const c = root.cfg.clock || {}
        return c[k] !== undefined ? c[k] : d
    }
    function clockSet(k, v, live) {
        if (mode === "lock") {
            if (k === "auto") { lset("d_x", -1, false); lset("d_y", -1, false); return }
            lset(clockNames[k], k === "style" && v === "pen" ? "line" : v, live); return
        }
        const w = selWin
        if (k === "auto") {
            if (!w || !Depth.on) return
            // as big as it is now, smaller only when it would not fit beside the person
            const o = []; for (let i = 0; i < 4; i++) o.push({ x: i * 0.26, y: 0.17, w: 0.21, h: 0.83 })
            const s = Depth.place(w.dispW / pw, w.dispH / ph, root.cfg.clock && root.cfg.clock.stack === true ? [{ x: 0, y: 0.1, w: 1, h: 0.42 }, { x: 0, y: 0.56, w: 1, h: 0.42 }] : o, pw, ph)
            w.sc = Math.max(0.4, w.sc * s.f); w.px = Math.round(s.x * ed.pw - w.dispW / 2); w.py = Math.round(s.y * ed.ph - w.dispH / 2)
            root.saveGeom("clock"); return
        }
        if (k === "style") { root.setStyle("clock", v); return }
        if (k === "size") {
            if (!w) return
            const cx = w.px + w.dispW / 2, cy = w.py + w.dispH / 2
            w.dragging = live; w.sc = v
            w.px = Math.max(0, Math.min(ed.pw - w.dispW, cx - w.dispW / 2)); w.py = Math.max(0, Math.min(ed.ph - w.dispH, cy - w.dispH / 2))
            if (!live) root.saveGeom("clock")
            return
        }
        const o = {}; o[k] = v; root.patch("clock", o)
        if (!live) root.wset("clock", k, v === true ? "on" : v === false ? "off" : v)
    }
    readonly property bool clockPull: !!root && pullOf(root.styleOf("clock")) !== null
    // what an edge of the clock pulls: the setting, its value when nothing is set, from, to, and the part of its height that keeps
    // its size (the date). The round clocks (shape, analog) have none
    function pullOf(s) {
        if (["pen", "bubble", "glass", "fine", "rail", "beads"].indexOf(s) >= 0) return { key: "tall", at: 2, lo: 0.9, hi: 6, rest: 44 }
        s = ({ digital: "stacked", line: "expressive", pixel: "expressive" })[s] || s
        return s === "expressive" ? { key: "lift", at: 1, lo: 1, hi: 3, rest: 63 } : s === "stacked" ? { key: "lift", at: 1, lo: 1, hi: 3, rest: 72 } : null
    }
    property var now: new Date()
    Timer { interval: 5000; running: ed.visible; repeat: true; onTriggered: ed.now = new Date() }
    function two(n) { return n < 10 ? "0" + n : "" + n }

    // the dock on the right edge stays in sight next to the panel
    readonly property real topRoom: mode === "dock" && barRef && !barRef.atBottom ? barPart : 0
    readonly property real rightRoom: mode === "dock" && root && root.dockRef && root.dockRef.on && root.dockRef.edge === "right" ? root.dockRef.thick + 24 : 0
    NPal { id: pal; theme: "shell"; alpha: 1; noGlass: true }
    readonly property var epal: pal

    visible: root ? root.editing : false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-widget-editor"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onVisibleChanged: { if (visible) { sel = ""; keys.forceActiveFocus() } }
    // Edit mode on one of its tabs (desktop-set edit on dock, the dock's menu ...)
    function byTab(t) { if (t === "dock" || t === "dock-add" || t === "icons") mode = "dock"; else if (t === "lock") go("lock") }
    Connections { target: ed.root; function onEditSecChanged() { ed.byTab(ed.root.editSec) } }

    // the widgets themselves: one window with everything in it, so a frame of dragging is one surface to draw.
    // They move in once this window is on the screen (else they would be gone for a moment)
    Rectangle { anchors.fill: parent; visible: ed.solid; opacity: ed.veil; color: Qt.darker(pal.surface, 1.25)
        // a soft light in your color behind the picture
        Blob { x: -width * 0.3; y: parent.height - height * 0.6; width: parent.height * 1.1; height: width; kind: Look.shape; color: pal.container; opacity: 0.25 * ed.pv; visible: !Look.sq } }
    Item {
        id: stage
        x: ed.ox; y: ed.oy; width: ed.desktopW; height: ed.desktopH; clip: true
        transformOrigin: Item.TopLeft; scale: ed.k; opacity: ed.veil
        layer.enabled: ed.solid && !Look.sq && GraphicsInfo.api !== GraphicsInfo.Software
        layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * ed.k1 * previewMask.dpr)),
                                   Math.max(1, Math.ceil(height * ed.k1 * previewMask.dpr)))
        layer.smooth: true
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: previewMask
        }
        Image {
            id: wallImg
            anchors.fill: parent; visible: ed.solid
            source: ed.desktopWallpaper !== "" && !/\.(mp4|webm|mkv|mov|avi|m4v)$/i.test(ed.desktopWallpaper) ? "file://" + ed.desktopWallpaper : ""
            // (read once, as big as the screen: a size that follows the picture as it grows means reading it again in every frame, and nothing to see until then)
            sourceSize: Qt.size(Math.ceil(stage.width * previewMask.dpr), Math.ceil(stage.height * previewMask.dpr)); fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true
        }
        Image { id: softImg; visible: false; width: 480; height: Math.round(480 * stage.height / Math.max(1, stage.width)); source: ed.glassOn ? wallImg.source : ""; sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true }
        MultiEffect { id: softWall; visible: false; width: softImg.width; height: softImg.height; source: softImg; autoPaddingEnabled: false; blurEnabled: true; blurMax: 32; blur: 0.8; saturation: 0.2; layer.enabled: true }
        Binding { target: Look; property: "editSoft"; value: softImg.status === Image.Ready && Look.blur && !Look.flat ? softWall : null }
        Binding { target: Look; property: "editSoftK"; value: 480 / Math.max(1, stage.width) }
        // the desktop, or the lock screen in its place
        Item {
            id: desk
            anchors.fill: parent
            opacity: ed.mode === "lock" ? 0 : 1; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 320 } }
            Item { visible: ed.solid && ed.barPart > 0; clip: true; width: parent.width; height: ed.barPart; y: ed.barRef && ed.barRef.atBottom ? parent.height - height : 0
                Image { id: barImg; cache: false; asynchronous: true; mipmap: true; width: stage.width; height: stage.height; y: ed.barRef && ed.barRef.atBottom ? parent.height - stage.height : 0 } }
            Item { id: host; anchors.fill: parent; enabled: false }
            Image { id: keep; anchors.fill: parent; cache: false }
        }
        Loader {
            id: lockL
            anchors.fill: parent; active: ed.mode === "lock" || opacity > 0
            opacity: ed.mode === "lock" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 320 } }
            readonly property bool glassOn: status === Loader.Ready && item.frostWanted && opacity > 0.01
            sourceComponent: Item {
                readonly property alias frost: lface.frost; readonly property alias frostWanted: lface.frostWanted
                readonly property var clockItem: ed.lockScene === "" ? lface.clockItem : null; readonly property alias sideItem: lface.sideItem; readonly property alias userItem: lface.userItem
                Loader { anchors.fill: parent; active: ed.lockScene !== ""; sourceComponent: Scene {
                    style: ed.lockScene || "atom"; live: lockL.opacity > 0.01; fps: 30; sq: Look.sq; hh: lface.hh; mm: lface.mm; dateText: lface.dateText
                    font: Fonts.main; num: Fonts.numbers; shape: Look.shape; wall: lface.wall !== "" ? "file://" + String(lface.wall).split("/").map(encodeURIComponent).join("/") : ""
                    primary: lpal.primary; inkPrimary: lpal.inkPrimary; container: lpal.container; inkContainer: lpal.inkContainer; surface: Qt.rgba(lpal.surface.r, lpal.surface.g, lpal.surface.b, 1); dim: lpal.dim
                    t: ed.lockT; hasMusic: Player.has; title: Player.title; artist: Player.artist; art: Player.art; playing: Player.playing; frac: Player.frac
                    items: ed.napps.slice(0, 3).map(function(a) { return { icon: "bell", img: a.icon ? "file://" + a.icon : "", title: a.app, sub: Tr.t("Notifications"), n: String(a.n) } })
                    head: Tr.t("Since you left"); quiet: Tr.t("Nothing new. All quiet.")
                    soft: Component { Item { property string src: ""
                        Image { id: sim; anchors.fill: parent; visible: false; source: parent.src; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 480 }
                        MultiEffect { anchors.fill: parent; source: sim; visible: sim.status === Image.Ready; autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.1; saturation: 0.1 } } } } }
                LockFace {
                id: lface; anchors.fill: parent; bare: ed.lockScene !== ""; sided: ["atom", "orbit", "horizon"].indexOf(ed.lockScene) >= 0
                edit: true; pal: lpal; cfg: ed.lockCfg; wall: ed.root ? ed.root.wallpaper : ""
                cut: ed.lockCfg.depth !== false && Depth.on ? Depth.cut : ""
                hh: ed.lockCfg.clock_24h === false ? String((ed.now.getHours() + 11) % 12 + 1) : ed.two(ed.now.getHours()); mm: ed.two(ed.now.getMinutes())
                dateText: Tr.day(ed.now.getDay()) + ", " + ed.now.getDate() + " " + Tr.month(ed.now.getMonth(), true)
                weather: BarSvc.wx ? BarSvc.wx.cond + "  " + BarSvc.wx.temp + "°" : ""
                player: Player; napps: ed.napps
                user: { const n = Quickshell.env("USER") || ""; return n.charAt(0).toUpperCase() + n.slice(1) }
                faceSrc: ed.lockCfg.has_face ? "file://" + Quickshell.env("HOME") + "/.face" : ""
                t: ed.lockT
            } }
        }
        NPal { id: lpal; theme: "shell"; alpha: 0.62; soft: true }
        // the lock screen's own widgets
        Loader { anchors.fill: parent; active: lockL.active && ld.ready; opacity: lockL.opacity
            sourceComponent: LockWidgets { conf: ld.cfg.widgets; base: [ld.sw, ld.sh]; book: ld; soft: lockL.item ? lockL.item.frost : null; t: ed.lockT; enabled: false; live: opacity > 0.01 } }
        // the screen as it was when this opened
        Image { id: was; anchors.fill: parent; cache: false; asynchronous: true; mipmap: true; visible: status === Image.Ready && opacity > 0.01
            opacity: ed.ready && wallImg.status !== Image.Loading ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Look.ms(340); easing.type: Easing.InOutQuad } }
            onOpacityChanged: if (opacity === 0) source = "" }
        Item { id: lockMarks; anchors.fill: parent; visible: ed.mode === "lock" && ed.lockT > 0.9 }
        Item {
            id: frames
            anchors.fill: parent; opacity: ed.pv; visible: ed.solid && !ed.out && (ed.mode === "desktop" || (ed.mode === "lock" && ed.lockT > 0.75))
            // ---------- one frame per widget on the desktop ----------
            Repeater {
                model: ed.book && ed.mode !== "dock" ? ed.book.allWidgets : []
                delegate: Item {
                    id: fr
                    readonly property var w: ed.book.wins[modelData.id] || null
                    readonly property bool on: ed.book.enabledOf(modelData.id) && w !== null
                    readonly property bool picked: ed.sel === modelData.id
                    visible: on
                    x: w ? w.px : 0
                    y: w ? w.py : 0
                    width: w ? w.dispW : 0
                    height: w ? w.dispH : 0
                    z: picked ? 5 : 1

                    // V10: everything that lies on its edge turns with it. The outline is a wave in the color of your wallpaper that
                    // runs around it (WavyFrame.qml): strong around the one you hold, a whisper around the others
                    readonly property real trn: w && w.trn ? w.trn : 0
                    readonly property bool strong: picked || body.containsMouse
                    Item {
                        id: tilt
                        z: 2
                        anchors.centerIn: parent; rotation: fr.trn
                        width: !fr.w || fr.trn === 0 ? fr.width : fr.w.cw * fr.w.sc; height: !fr.w || fr.trn === 0 ? fr.height : fr.w.ch * fr.w.sc
                        WavyFrame {
                            anchors.fill: parent; anchors.margins: -6 / ed.k
                            visible: fr.visible; r: Look.sq ? 0 : Look.rk * 20; z1: 1 / ed.k; phase: fr.picked ? ed.wave : ed.waveSlow
                            amp: fr.strong ? 2.6 : 1.5; thick: fr.picked ? 3 : 1.8; wlen: fr.picked ? 26 : 22
                            color: Qt.alpha(pal.primary, fr.picked ? 1 : body.containsMouse ? 0.85 : 0.5)
                            Behavior on color { ColorAnimation { duration: 160 } }
                            Behavior on thick { NumberAnimation { duration: 200 } }
                        }
                        // what holds the dot that turns it (the dot itself: further down, in the frame of the whole picture)
                        Rectangle { visible: fr.picked && tb.turns; width: 2 / ed.k; height: 26 / ed.k; x: tilt.width / 2 - width / 2; y: tb.knobDown ? tilt.height + 6 / ed.k : -height - 6 / ed.k; color: pal.primary; opacity: 0.8 }
                        // resize handles: corners (and edges for free-size widgets)
                        Repeater {
                            // (V9.1.3: the clock with drawn digits is pulled up and down by its edges: taller, not bigger)
                            model: fr.picked ? (modelData.free ? ["tl", "tr", "bl", "br", "t", "b", "l", "r"] : fr.pull ? ["tl", "tr", "bl", "br", "t", "b"] : ["tl", "tr", "bl", "br"]) : []
                            delegate: Rectangle {
                                readonly property string h: modelData
                                readonly property bool corner: h.length === 2
                                readonly property bool grip: fr.pull && !corner
                                width: corner ? 16 : grip ? 58 : (h === "t" || h === "b" ? 26 : 8)
                                height: corner ? 16 : grip ? 16 : (h === "t" || h === "b" ? 8 : 26)
                                radius: Look.sq ? 0 : Look.rk * (corner ? 8 : height / 2)
                                color: pal.primary
                                Rectangle { visible: parent.grip; anchors.centerIn: parent; width: 22; height: 3; radius: 1.5; color: pal.inkPrimary }
                                border.width: 2
                                border.color: pal.inkPrimary
                                x: (h.indexOf("l") >= 0 ? 0 : (h.indexOf("r") >= 0 ? tilt.width : tilt.width / 2)) - width / 2
                                y: (h.indexOf("t") >= 0 ? 0 : (h.indexOf("b") >= 0 ? tilt.height : tilt.height / 2)) - height / 2 - (grip && h === "t" ? 12 / ed.k : 0)       // (the date stays readable)
                                scale: (hm.containsMouse || hm.pressed ? 1.25 : 1) / ed.k
                                Behavior on scale { NumberAnimation { duration: 100 } }
                                MouseArea {
                                    id: hm
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: parent.h === "tl" || parent.h === "br" ? Qt.SizeFDiagCursor
                                               : parent.h === "tr" || parent.h === "bl" ? Qt.SizeBDiagCursor
                                               : parent.h === "t" || parent.h === "b" ? Qt.SizeVerCursor : Qt.SizeHorCursor
                                    property real l0: 0
                                    property real t0: 0
                                    property real r0: 0
                                    property real b0: 0
                                    onPressed: {
                                        Sfx.play("select")
                                        const w = fr.w
                                        l0 = w.px; t0 = w.py; r0 = w.px + w.dispW; b0 = w.py + w.dispH
                                        w.dragging = true
                                        if (parent.grip) { how = ed.pullOf(ed.root.styleOf("clock")); const c = ed.root.cfg.clock || {}; tall0 = c[how.key] !== undefined ? Number(c[how.key]) : how.at }
                                    }
                                    property real tall0: 2
                                    property var how: null
                                    onPositionChanged: function(m) {
                                        if (!pressed) return
                                        const w = fr.w, h = parent.h
                                        const g = mapToItem(stage, m.x, m.y)
                                        const SW = ed.pw, SH = ed.ph
                                        if (parent.grip) {
                                            // the other edge stays; the date over the digits keeps its size
                                            const top = h === "t", d = how.rest * w.sc
                                            const want = top ? b0 - Math.max(0, g.y) : Math.min(SH, g.y) - t0
                                            const most = ((top ? b0 : SH - t0) - d) / Math.max(1, b0 - t0 - d) * tall0
                                            const v = Math.max(how.lo, Math.min(how.hi, most, (want - d) / Math.max(1, b0 - t0 - d) * tall0))
                                            const o = {}; o[how.key] = Math.round(v * 100) / 100; ed.root.patch("clock", o)
                                            if (top) w.py = Math.max(0, b0 - w.dispH)
                                        } else if (fr.modelFree) {
                                            let l = l0, t = t0, r = r0, b = b0
                                            if (h.indexOf("l") >= 0) l = Math.max(0, Math.min(r0 - 120, g.x))
                                            if (h.indexOf("r") >= 0) r = Math.min(SW, Math.max(l0 + 120, g.x))
                                            if (h.indexOf("t") >= 0) t = Math.max(0, Math.min(b0 - 40, g.y))
                                            if (h.indexOf("b") >= 0) b = Math.min(SH, Math.max(t0 + 40, g.y))
                                            w.px = l; w.py = t; w.fw = r - l; w.fh = b - t
                                        } else if (w.trn) {
                                            // turned: it grows out of its middle
                                            const cx = (l0 + r0) / 2, cy = (t0 + b0) / 2
                                            w.sc = Math.max(0.4, Math.min(3, Math.hypot(g.x - cx, g.y - cy) / (Math.hypot(w.cw, w.ch) / 2)))
                                            w.px = Math.max(0, Math.min(SW - w.dispW, cx - w.dispW / 2)); w.py = Math.max(0, Math.min(SH - w.dispH, cy - w.dispH / 2))
                                        } else {
                                            // keep the opposite corner still, keep the shape
                                            const ax = h.indexOf("l") >= 0 ? r0 : l0
                                            const ay = h.indexOf("t") >= 0 ? b0 : t0
                                            let s = Math.max(Math.abs(g.x - ax) / w.cw, Math.abs(g.y - ay) / w.ch)
                                            const maxS = Math.min((h.indexOf("l") >= 0 ? ax : SW - ax) / w.cw, (h.indexOf("t") >= 0 ? ay : SH - ay) / w.ch)
                                            s = Math.max(0.4, Math.min(3, Math.min(maxS, s)))
                                            w.sc = s
                                            w.px = h.indexOf("l") >= 0 ? ax - w.cw * s : ax
                                            w.py = h.indexOf("t") >= 0 ? ay - w.ch * s : ay
                                        }
                                    }
                                    onReleased: {
                                        const w = fr.w
                                        w.px = Math.round(w.px); w.py = Math.round(w.py)
                                        w.fw = Math.round(w.fw); w.fh = Math.round(w.fh)
                                        w.dragging = false
                                        if (parent.grip) ed.root.wset("clock", how.key, ed.root.cfg.clock[how.key] !== undefined ? ed.root.cfg.clock[how.key] : how.at)
                                        ed.book.saveGeom(fr.wid)
                                    }
                                }
                            }
                        }
                    }
                    // name tag
                    Rectangle {
                        visible: !fr.picked
                        x: 8; y: 8
                        transformOrigin: Item.TopLeft; scale: 1 / ed.k
                        width: tagT.implicitWidth + 14; height: 20; radius: Look.sq ? 0 : Look.rk * (10)
                        color: Qt.rgba(0.05, 0.05, 0.06, 0.75)
                        T { id: tagT; anchors.centerIn: parent; text: Tr.t(modelData.name); font.pixelSize: 10; color: "#d0d0d4" }
                    }

                    // move
                    MouseArea {
                        id: body
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real sx: 0
                        property real sy: 0
                        property real ox: 0
                        property real oy: 0
                        property bool moved: false
                        onPressed: function(m) {
                            moved = false
                            Sfx.play("select")
                            ed.sel = modelData.id; if (ed.mode === "lock") ed.part = "widgets"
                            keys.forceActiveFocus()
                            const g = mapToItem(stage, m.x, m.y)
                            sx = g.x; sy = g.y; ox = fr.w.px; oy = fr.w.py
                            ed.gather(modelData.id)
                            fr.w.dragging = true
                        }
                        onPositionChanged: function(m) {
                            if (!pressed) return
                            const g = mapToItem(stage, m.x, m.y)
                            if (!moved && Math.abs(g.x - sx) + Math.abs(g.y - sy) < 3) return
                            moved = true
                            const rx = ox + g.x - sx, ry = oy + g.y - sy, W = fr.w.dispW, H = fr.w.dispH
                            let nx, ny
                            if (m.modifiers & Qt.AltModifier) {
                                ed.gv = null; ed.gh = null
                                nx = Math.max(0, Math.min(ed.pw - W, rx)); ny = Math.max(0, Math.min(ed.ph - H, ry))
                            } else { nx = ed.snapTo(rx, W, ed.pw, ry, H, true); ny = ed.snapTo(ry, H, ed.ph, nx, W, false) }
                            fr.w.px = nx
                            fr.w.py = ny
                        }
                        onReleased: {
                            ed.gv = null; ed.gh = null
                            fr.w.px = Math.round(fr.w.px); fr.w.py = Math.round(fr.w.py)
                            fr.w.dragging = false
                            if (moved) ed.book.saveGeom(modelData.id)
                        }
                    }

                    readonly property bool modelFree: modelData.free === true
                    readonly property bool pull: modelData.id === "clock" && ed.pullOf(ed.root.styleOf("clock")) !== null
                    readonly property string wid: modelData.id
                }
            }
        }
    }
    // V10: the dot over the widget you hold turns it: pull it round. It stands below where there is no room above
    Rectangle {
        id: knob
        parent: frames; z: 9
        readonly property var w: ed.selWin
        readonly property real reach: 44 / ed.k
        readonly property real far: w ? (w.ch * w.sc / 2 + reach) * (tb.knobDown ? -1 : 1) : 0
        readonly property real rad: w ? (w.trn || 0) * Math.PI / 180 : 0
        visible: !!w && tb.turns && ed.book.enabledOf(ed.sel)
        width: 26; height: 26; radius: Look.sq ? 0 : Look.rk * 13
        x: w ? w.px + w.dispW / 2 + Math.sin(rad) * far - 13 : 0; y: w ? w.py + w.dispH / 2 - Math.cos(rad) * far - 13 : 0
        scale: (km.containsMouse || km.pressed ? 1.18 : 1) / ed.k
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
        color: pal.primary; border.width: 2; border.color: pal.inkPrimary
        MIcon { anchors.centerIn: parent; name: "rotate_right"; glyph: ""; size: 15; color: pal.inkPrimary; rotation: knob.w ? knob.w.trn || 0 : 0 }
        MouseArea {
            id: km
            anchors.fill: parent; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real cx: 0
            property real cy: 0
            onPressed: { Sfx.play("select"); const w = knob.w; cx = w.px + w.dispW / 2; cy = w.py + w.dispH / 2; tb.turning = true; w.dragging = true }
            onPositionChanged: function(m) {
                if (!pressed) return
                const g = mapToItem(stage, m.x, m.y)
                let a = Math.atan2(g.x - cx, cy - g.y) * 180 / Math.PI + (tb.knobDown ? 180 : 0)
                a = Math.round(a > 180 ? a - 360 : a)
                for (const h of [-180, -135, -90, -45, 0, 45, 90, 135, 180]) if (Math.abs(a - h) < 4) a = h
                tb.turn(a, cx, cy)
            }
            onReleased: { knob.w.dragging = false; tb.turning = false; ed.book.wset(ed.sel, "turn", knob.w.trn); ed.book.saveGeom(ed.sel) }
            onDoubleClicked: { tb.turn(0); ed.book.wset(ed.sel, "turn", 0); ed.book.saveGeom(ed.sel) }
        }
        // how far, while you turn it
        Rectangle { visible: km.pressed; x: 36; anchors.verticalCenter: parent.verticalCenter; width: kd.implicitWidth + 22; height: 30; radius: Look.sq ? 0 : Look.rk * 15; color: pal.primary
            Text { id: kd; anchors.centerIn: parent; text: (knob.w ? knob.w.trn || 0 : 0) + "°"; color: pal.inkPrimary; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Bold } }
    }
    property real lockT: 0
    // the waves around the widgets (30 pictures a second are plenty for them)
    property real wave: 0
    property real waveSlow: 0
    Timer { interval: 33; repeat: true; running: ed.visible && frames.visible && !Look.calm && Look.wavy && ed.making === "" && !ed.leaving
        onTriggered: { const n = Date.now(); ed.wave = n % 1600 / 1600 * Math.PI * 2; if (Math.floor(n / 33) % 2 === 0) ed.waveSlow = n % 3600 / 3600 * Math.PI * 2 } }
    NumberAnimation { id: lockIn; target: ed; property: "lockT"; from: 0; to: 1; duration: 1500 }
    Rectangle {
        id: previewMask
        readonly property real dpr: Math.max(1, ed.screen ? ed.screen.devicePixelRatio || 1 : 1)
        width: stage.width; height: stage.height
        radius: 24 * ed.pv / Math.max(0.01, ed.k)
        visible: false
        layer.enabled: stage.layer.enabled
        layer.textureSize: stage.layer.textureSize
    }
    Rectangle {
        visible: ed.solid
        x: stage.x; y: stage.y; width: stage.width * ed.k; height: stage.height * ed.k
        radius: stage.layer.enabled ? 24 * ed.pv : 0
        color: "transparent"; border.color: pal.line
        opacity: ed.pv
    }
    // (only while the picture is there: on the dock's tab they stay on the desktop, under your windows)
    readonly property bool hosts: visible && ready && solid && !out
    onHostsChanged: if (hosts && backingWindowVisible) Look.editHost = host
    Timer { interval: 16; repeat: true; running: ed.hosts && Look.editHost !== host
        onTriggered: if (ed.backingWindowVisible) Look.editHost = host }
    Component.onDestruction: { if (Look.editHost === host) Look.editHost = null; Look.editSoft = null }

    function info(id) { for (let i = 0; i < cat.length; i++) if (cat[i].id === id) return cat[i]; return null }
    // ---------- magnets: the screen's edges and center, and the other widgets (their edges and centers, and a gap of
    // 16 px beside them). The line it caught on shows while you hold it; Alt: no magnets
    property var gv: null                  // the line that stands: { p, a, b } (its place, from, to)
    property var gh: null                  // the line that lies
    property var others: []
    function gather(id) {
        const l = []
        for (const k in book.wins) { const w = book.wins[k]; if (k !== id && w && book.enabledOf(k) && !w.free) l.push({ x: w.px, y: w.py, w: w.dispW, h: w.dispH }) }
        others = l
    }
    // one direction: v the place, size its length, c / cs the place and length in the other direction
    function snapTo(v, size, hi, c, cs, stand) {
        let best = null, d = 9
        function tryAt(nv, line, a, b) { const k = Math.abs(nv - v); if (k < d) { d = k; best = { v: nv, line: line, a: a, b: b } } }
        const far = stand ? ph : pw
        tryAt(0, null); tryAt(hi - size, null); tryAt((hi - size) / 2, hi / 2, 0, far)
        for (const o of others) {
            const p = stand ? o.x : o.y, s = stand ? o.w : o.h, q = stand ? o.y : o.x, qs = stand ? o.h : o.w
            const a = Math.min(q, c), b = Math.max(q + qs, c + cs)
            tryAt(p, p, a, b); tryAt(p + s - size, p + s, a, b); tryAt(p + s / 2 - size / 2, p + s / 2, a, b)
            tryAt(p + s, p + s, a, b); tryAt(p - size, p, a, b)
            if (q < c + cs && q + qs > c) { tryAt(p + s + 16, p + s + 8, a, b); tryAt(p - size - 16, p - 8, a, b) }
        }
        const g = best && best.line !== null ? { p: best.line, a: best.a, b: best.b } : null
        if (stand) gv = g; else gh = g
        return Math.max(0, Math.min(hi - size, best ? best.v : v))
    }

    // ---------- undo and redo: every settled look of the widgets while you edit ----------
    property var past: []
    property var future: []
    property string settled: ""
    readonly property bool canUndo: past.length > 0
    readonly property bool canRedo: future.length > 0
    // the widgets as one text: what is the default is left out, so the same look is always the same text
    function look(d) {
        const c = d ? d.cfg : null
        if (!c || !c.widgets) return ""
        function one(w) {
            const o = {}
            Object.keys(w || {}).sort().forEach(function(k) {
                const v = w[k]
                if (v === undefined || v === null || (k === "scale" && Number(v) === 1) || ((k === "opacity" || k === "bg") && Number(v) === 1) || (k === "flip" && v === false) || (k === "enabled" && v !== true)) return
                o[k] = v
            })
            return o
        }
        const l = { clock: one(c.clock), widgets: {} }
        Object.keys(c.widgets).sort().forEach(function(k) { const o = one(c.widgets[k]); if (Object.keys(o).length) l.widgets[k] = o })
        return JSON.stringify(l)
    }
    function settle() {
        const n = look(book)
        if (n === "") return
        if (settled === "") { settled = n; return }
        if (n === settled) return
        past = past.concat([settled]).slice(-40); future = []; settled = n
    }
    Timer { id: settleT; interval: 600; onTriggered: if (ed.selWin && ed.selWin.dragging) restart(); else ed.settle() }
    Connections { target: ed.book; function onCfgChanged() { settleT.restart() } }
    Component.onCompleted: { settled = look(root); first = settled; byTab(root.editSec !== "" ? root.editSec : root.editTab); shelf = home }
    function put(text, d) {
        const root = d || book
        const l = JSON.parse(text), c = JSON.parse(JSON.stringify(root.cfg))
        if (root === ld) { ld.put({ clock: {}, widgets: l.widgets }); settled = text; if (sel !== "" && !ld.enabledOf(sel)) sel = ""; Sfx.play("select"); return }
        c.clock = Object.assign({ enabled: false }, l.clock)
        for (const k in c.widgets) c.widgets[k] = Object.assign({ enabled: false }, l.widgets[k] || {})
        settled = text
        root.cfg = c
        root.ds(["layout-put", text])
        if (sel !== "" && !root.enabledOf(sel)) sel = ""
        Sfx.play("select")
    }
    // a whole look at once, one step back brings the old one
    function stepTo(text) { settleT.stop(); if (settled !== "" && settled !== text) { past = past.concat([settled]).slice(-40); future = [] } sel = ""; put(text) }
    function undo() { settleT.stop(); settle(); if (!canUndo) return; const t = past[past.length - 1]; future = future.concat([settled]); past = past.slice(0, -1); put(t) }
    function redo() { settleT.stop(); settle(); if (!canRedo) return; const t = future[future.length - 1]; past = past.concat([settled]); future = future.slice(0, -1); put(t) }

    function pick(id) {
        if (!book.enabledOf(id)) book.addWidget(id)
        // a family: the widget of it that is on
        if (book.families[id]) { const m = book.memberOn(id); sel = m !== "" ? m : book.families[id][0][1] } else sel = id
        keys.forceActiveFocus()
    }
    function nudge(dx, dy) {
        const w = selWin
        if (!w) return
        w.px = Math.max(0, Math.min(ed.pw - w.dispW, w.px + dx))
        w.py = Math.max(0, Math.min(ed.ph - w.dispH, w.py + dy))
        book.saveGeom(sel)
    }

    // ---------- keyboard ----------
    Item {
        id: keys
        focus: true
        Keys.onPressed: function(e) {
            const step = (e.modifiers & Qt.ShiftModifier) ? 10 : 1
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Z) { if (e.modifiers & Qt.ShiftModifier) ed.redo(); else ed.undo(); e.accepted = true }
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Y) { ed.redo(); e.accepted = true }
            else if (e.key === Qt.Key_Escape) { if (ed.shelf && !ed.home) ed.shelf = false; else if (ed.sel !== "") ed.sel = ""; else if (ed.mode === "lock" && ed.part !== "widgets") ed.part = "widgets"; else ed.leave(); e.accepted = true }
            else if ((e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) && ed.sel !== "") { ed.book.removeWidget(ed.sel); ed.sel = ""; e.accepted = true }
            else if (e.key === Qt.Key_A && ed.canShelf && e.modifiers === Qt.NoModifier) { ed.shelf = !ed.shelf; e.accepted = true }
            else if (e.key === Qt.Key_Left) { ed.nudge(-step, 0); e.accepted = true }
            else if (e.key === Qt.Key_Right) { ed.nudge(step, 0); e.accepted = true }
            else if (e.key === Qt.Key_Up) { ed.nudge(0, -step); e.accepted = true }
            else if (e.key === Qt.Key_Down) { ed.nudge(0, step); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { ed.leave(); e.accepted = true }
        }
    }

    // click on empty space: nothing selected
    MouseArea {
        anchors.fill: parent; z: -1
        onClicked: { ed.sel = ""; if (ed.mode === "lock") ed.part = "widgets"; if (ed.home && ed.shelf) shelfV.focusIn(); else keys.forceActiveFocus() }
    }

    // the line a widget caught on
    Rectangle { parent: stage; visible: ed.gv !== null; z: 8; x: ed.gv ? Math.round(ed.gv.p) : 0; y: ed.gv ? ed.gv.a - 12 : 0; width: 1.5 / ed.k; height: ed.gv ? ed.gv.b - ed.gv.a + 24 : 0; color: Look.accentHi }
    Rectangle { parent: stage; visible: ed.gh !== null; z: 8; y: ed.gh ? Math.round(ed.gh.p) : 0; x: ed.gh ? ed.gh.a - 12 : 0; height: 1.5 / ed.k; width: ed.gh ? ed.gh.b - ed.gh.a + 24 : 0; color: Look.accentHi }

    // ---------- toolbar under the selected widget ----------
    Column {
        id: tb
        visible: ed.selWin !== null && (!ed.shelf || ed.home) && ed.mode !== "dock" && ed.book.enabledOf(ed.sel) && !ed.leaving
        spacing: 8
        z: ed.shelf ? 28 : 20
        readonly property real fx: ed.selWin ? ed.ox + ed.selWin.px * ed.k : 0
        readonly property real fy: ed.selWin ? ed.oy + ed.selWin.py * ed.k : 0
        readonly property real fw: ed.selWin ? ed.selWin.dispW * ed.k : 0
        readonly property real fh: ed.selWin ? ed.selWin.dispH * ed.k : 0
        readonly property bool below: fy + fh + 16 + height + (knobDown ? 48 : 0) < (ed.shelf ? ed.oy + ed.desktopH * ed.k + 4 : ed.height - 96)
        x: Math.max(12, Math.min(ed.width - (ed.tall || ed.home ? 12 + (ed.more !== "" ? ed.panelW + 28 : 0) : ed.sideW + 50) - width, fx + fw / 2 - width / 2))
        y: below ? Math.max(fy + fh, knobY) + 16 : Math.max(12, Math.min(fy, knobY) - height - 16)
        // the dot that turns it: over the widget, below it where the edge of the screen is near (not while you hold it)
        property bool turning: false
        property bool knobDown: false
        readonly property bool wantDown: !!ed.selWin && turns && ed.selWin.py * ed.k < 46
        onWantDownChanged: if (!turning) knobDown = wantDown
        onTurningChanged: if (!turning) knobDown = wantDown
        readonly property real knobY: !turns || !ed.selWin ? (below ? fy + fh : fy) : fy + fh / 2 - Math.cos((ed.selWin.trn || 0) * Math.PI / 180) * (ed.selWin.ch * ed.selWin.sc * ed.k / 2 + 48) * (knobDown ? -1 : 1)
        Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        // V10: turned around its middle
        readonly property bool turns: !!ed.selWin && !ed.selWin.free
        function turn(a, x, y) { const w = ed.selWin, cx = x !== undefined ? x : w.px + w.dispW / 2, cy = y !== undefined ? y : w.py + w.dispH / 2; w.trn = a; w.px = Math.round(Math.max(0, Math.min(ed.pw - w.dispW, cx - w.dispW / 2))); w.py = Math.round(Math.max(0, Math.min(ed.ph - w.dispH, cy - w.dispH / 2))) }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            EdChip { text: Math.round(tb.fw / ed.k) + "x" + Math.round(tb.fh / ed.k) }
            EdChip { text: (tb.fh > 0 ? (tb.fw / tb.fh).toFixed(2) : "1") + ":1" }
            EdChip { visible: ed.selInfo && !ed.selInfo.free; text: Math.round((ed.selWin ? ed.selWin.sc : 1) * 100) + "%" }
            EdIcon {
                icon: ""
                tip: ed.selFlat ? Tr.t("Full width") : Tr.t("Actual size")
                onClicked: {
                    const w = ed.selWin
                    if (ed.selFlat) { w.px = 0; w.fw = ed.pw }
                    else if (ed.selInfo.term) { w.fw = w.defW; w.fh = w.defH; w.px = Math.max(0, Math.min(ed.pw - w.fw, w.px)); w.py = Math.max(0, Math.min(ed.ph - w.fh, w.py)) }
                    else { const cx = w.px + w.dispW / 2, cy = w.py + w.dispH / 2; w.sc = 1
                           w.px = Math.max(0, Math.min(ed.pw - w.cw, cx - w.cw / 2)); w.py = Math.max(0, Math.min(ed.ph - w.ch, cy - w.ch / 2)) }
                    ed.book.saveGeom(ed.sel)
                }
            }
            EdIcon {
                icon: ed.selFlat ? "" : ""
                tip: ed.selFlat ? Tr.t("Flip") : Tr.t("Center on screen")
                active: ed.selFlat ? (ed.selWin ? ed.selWin.flp : false) : false
                onClicked: {
                    const w = ed.selWin
                    if (ed.selFlat) { w.flp = !w.flp; ed.book.wset(ed.sel, "flip", w.flp ? "on" : "off") }
                    else { w.px = Math.round((ed.pw - w.dispW) / 2); w.py = Math.round((ed.ph - w.dispH) / 2); ed.book.saveGeom(ed.sel) }
                }
            }
            EdIcon { visible: !!ed.selInfo && ed.selInfo.own === true; icon: ""; tip: Tr.t("Make it"); active: true; onClicked: ed.making = ed.sel }
            EdIcon { icon: ""; tip: Tr.t("Mirror"); visible: !ed.selFlat; active: !!ed.selWin && ed.selWin.mir; onClicked: { const w = ed.selWin; w.mir = !w.mir; ed.book.wset(ed.sel, "mirror", w.mir ? "on" : "off") } }
            EdIcon { icon: ""; tip: Tr.t("Upside down"); visible: tb.turns; active: !!ed.selWin && Math.abs(ed.selWin.trn) === 180; onClicked: { tb.turn(Math.abs(ed.selWin.trn) === 180 ? 0 : 180); ed.book.wset(ed.sel, "turn", ed.selWin.trn); ed.book.saveGeom(ed.sel) } }
            EdIcon { icon: ""; tip: Tr.t("Reset"); onClicked: ed.book.resetWidget(ed.sel) }
            EdIcon { icon: ""; tip: Tr.t("Remove"); danger: true; onClicked: { ed.book.removeWidget(ed.sel); ed.sel = "" } }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            EdDrop {
                up: !tb.below
                visible: ed.selInfo && ed.selInfo.styles !== undefined && ed.sel !== "clock"
                options: ed.selInfo && ed.selInfo.styles ? ed.selInfo.styles : []
                current: ed.book.styleOf(ed.sel)
                onChosen: function(v) { const n = ed.book.setStyle(ed.sel, v); if (n && n !== ed.sel) ed.sel = n }
            }
            EdDrop {
                up: !tb.below
                visible: ed.selInfo && ed.selInfo.opts !== undefined && !(ed.sel === "clock" && icl.isDrawn)
                options: ed.selInfo && ed.selInfo.opts ? ed.selInfo.opts : []
                current: ed.selInfo && ed.selInfo.opts ? ed.book.optOf(ed.sel, ed.selInfo.optKey, ed.selInfo.optDefault) : ""
                onChosen: function(v) { ed.book.setOpt(ed.sel, ed.selInfo.optKey, v) }
            }
            EdSlider {
                icon: ""
                tip: Tr.t("Opacity")
                value: ed.selWin ? ed.selWin.op : 1
                from: 0.1
                onMoved: function(v) { if (ed.selWin) ed.selWin.op = v }
                onDone: function(v) { ed.book.wset(ed.sel, "opacity", v.toFixed(2)) }
            }
            EdSlider {
                visible: ed.selInfo && ed.selInfo.card === true
                icon: ""
                tip: Tr.t("Background")
                value: ed.selWin ? ed.selWin.bgv : 1
                from: 0
                onMoved: function(v) { if (ed.selWin) ed.selWin.bgv = v }
                onDone: function(v) { ed.book.wset(ed.sel, "bg", v.toFixed(2)) }
            }
        }
    }

    // ---------- the lock screen's parts: click one, the clock moves and stretches ----------
    component Mark: Item {
        id: mk
        parent: lockMarks
        property string key: ""
        property Item of: null
        readonly property bool on: ed.part === key
        property bool hot: false
        visible: of !== null && of.visible
        x: of ? of.x - 12 : 0; y: of ? of.y - 12 : 0; width: of ? of.width + 24 : 0; height: of ? of.height + 24 : 0
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 26; color: "transparent"; border.width: (mk.on ? 2 : 1) / ed.k; border.color: mk.on ? pal.primary : Qt.rgba(1, 1, 1, mk.hot ? 0.6 : 0.22); Behavior on border.color { ColorAnimation { duration: 140 } } }
    }
    Mark {
        id: mkC
        key: "clock"; of: lockL.item ? lockL.item.clockItem : null
        hot: cma.containsMouse
        MouseArea {
            id: cma
            anchors.fill: parent; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real gx: 0
            property real gy: 0
            property bool moved: false
            function to(m, live) {
                const q = mapToItem(stage, m.x, m.y), c = mkC.of, W = stage.width, H = stage.height
                let x = q.x - gx + c.width / 2, y = q.y - gy + c.height / 2
                if (!(m.modifiers & Qt.AltModifier) && Math.abs(x - W / 2) < 14) { x = W / 2; ed.gv = { p: W / 2, a: 0, b: H } } else ed.gv = null
                ed.lset("d_x", Math.round(Math.max(0, Math.min(1, x / W)) * 1000) / 1000, live); ed.lset("d_y", Math.round(Math.max(0, Math.min(1, y / H)) * 1000) / 1000, live)
            }
            onPressed: function(m) { ed.sel = ""; ed.part = "clock"; moved = false; Sfx.play("select"); const q = mapToItem(stage, m.x, m.y); gx = q.x - mkC.of.x; gy = q.y - mkC.of.y; keys.forceActiveFocus() }
            onPositionChanged: function(m) { if (!pressed) return; if (!moved) { // where it stands now, at the size it has now
                    moved = true; ed.lset("d_size", Math.round((ed.lget("d_stack", false) ? mkC.of.height / 2.13 : mkC.of.height) / stage.height * 1000) / 1000, true) }
                to(m, true) }
            onReleased: function(m) { ed.gv = null; if (moved) { ed.lset("d_size", ed.lget("d_size", 0.32), false); to(m, false) } }
        }
        // the corner: bigger; the lower edge: taller
        Repeater { model: ["b", "br"]
            delegate: Rectangle {
                id: hd
                required property string modelData
                visible: mkC.on
                width: modelData === "b" ? 34 : 16; height: modelData === "b" ? 10 : 16; radius: Look.sq ? 0 : Look.rk * height / 2; color: "#F6F5F4"; border.width: 2; border.color: "#101012"
                x: (modelData === "b" ? mkC.width / 2 : mkC.width) - width / 2; y: mkC.height - height / 2
                scale: (hdm.containsMouse || hdm.pressed ? 1.25 : 1) / ed.k
                MouseArea {
                    id: hdm
                    anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; preventStealing: true; cursorShape: hd.modelData === "b" ? Qt.SizeVerCursor : Qt.SizeFDiagCursor
                    property real h0: 1
                    property real y0: 0
                    property real top0: 0
                    property real cx0: 0
                    property real s0: 0.3
                    property real t0: 2
                    onPressed: function(m) { const c = mkC.of; h0 = c.height; top0 = c.y; cx0 = c.x + c.width / 2; y0 = mapToItem(stage, m.x, m.y).y; s0 = (ed.lget("d_stack", false) ? c.height / 2.13 : c.height) / stage.height; t0 = ed.lget("d_tall", 2) }
                    function to(m, live) {
                        const f = Math.max(0.2, (h0 + mapToItem(stage, m.x, m.y).y - y0) / h0)
                        let s = s0 * f, t = t0
                        if (hd.modelData === "b") { t = Math.max(0.9, Math.min(3.6, t0 * f)); s = s0 * t / t0 }
                        s = Math.max(0.1, Math.min(0.8, s))
                        ed.lset("d_size", Math.round(s * 1000) / 1000, live); if (hd.modelData === "b") ed.lset("d_tall", Math.round(t * 100) / 100, live)
                        // the upper edge stays where it is
                        ed.lset("d_x", Math.round(cx0 / stage.width * 1000) / 1000, live); ed.lset("d_y", Math.round((top0 + h0 * s / s0 / 2) / stage.height * 1000) / 1000, live)
                    }
                    onPositionChanged: function(m) { if (pressed) to(m, true) }
                    onReleased: function(m) { to(m, false) }
                }
            } }
    }
    Mark { key: "side"; of: lockL.item ? lockL.item.sideItem : null; hot: sma.containsMouse; visible: of !== null && of.height > 10
        MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); ed.sel = ""; ed.part = "side"; keys.forceActiveFocus() } } }
    Mark { key: "user"; of: lockL.item ? lockL.item.userItem : null; hot: uma.containsMouse
        MouseArea { id: uma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); ed.sel = ""; ed.part = "user"; keys.forceActiveFocus() } } }

    // ---------- around the picture ----------
    readonly property real show: ready && !leaving ? 1 : 0
    property real ui: show
    Behavior on ui { NumberAnimation { duration: Look.ms(520); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }

    // the title, and Cancel / Done
    Text {
        x: 32; y: 20 - (1 - ed.ui) * 30; opacity: ed.ui * (ed.mode === "dock" ? 0 : 1)
        text: ed.mode === "lock" ? Tr.t("Lock screen") : Tr.t("Desktop"); color: pal.fg; font.family: Fonts.main; font.pixelSize: 26; font.weight: Font.Bold
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }
    Text {
        x: 34; y: 58 - (1 - ed.ui) * 30; width: Math.min(ed.width - (ed.tall ? 430 : 520), ed.home || ed.sh > 0.5 ? ed.swX - 60 : 100000); elide: Text.ElideRight; opacity: ed.ui * (ed.mode === "dock" ? 0 : 1)
        text: ed.mode === "lock" ? Tr.t("Drag a widget or the clock  ·  a corner makes it bigger  ·  arrows nudge  ·  Ctrl+Z undoes") : ed.sel === "clock" && ed.clockPull ? Tr.t("Pull the upper or lower edge of the clock: it gets taller  ·  a corner makes it bigger") : Tr.t("Drag to move, pull a corner  ·  arrows nudge  ·  Ctrl+Z undoes  ·  Alt: no magnets"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 12
    }
    // with the gallery the three stand at the top, between the title and the buttons
    readonly property real swX: Math.round(Math.min((pw - sw.width) / 2, topRow.x - sw.width - 20))
    Row {
        id: topRow
        anchors.right: parent.right; anchors.rightMargin: 28 + ed.rightRoom; y: 22 + ed.topRoom - (1 - ed.ui) * 30; opacity: ed.ui; spacing: 8; z: 31
        layoutDirection: Qt.RightToLeft
        Repeater {
            model: [["done", "check", Tr.t("Done")], ["cancel", "close", Tr.t("Cancel")], ["shelf", ed.home ? (ed.shelf ? "open_in_full" : "widgets") : ed.shelf ? "keyboard_arrow_down" : "add", ed.shelf ? (ed.home ? Tr.t("Bigger picture") : Tr.t("Close the gallery")) : Tr.t("Widget gallery")], ["redo", "redo", ""], ["undo", "undo", ""], ["make", "brush", ed.width < 1560 ? "" : ed.ownFree === "" ? Tr.t("Change your own widget") : Tr.t("Create your own widget")]]
            delegate: Rectangle {
                id: hb
                required property var modelData
                readonly property bool main: modelData[0] === "done"
                readonly property bool can: modelData[0] === "undo" ? ed.canUndo : modelData[0] === "redo" ? ed.canRedo : true
                readonly property bool make: modelData[0] === "make"
                visible: make ? ed.mode !== "dock" : modelData[0] === "shelf" ? ed.canShelf : modelData[2] !== "" || ed.mode !== "dock"
                width: modelData[2] === "" ? 46 : hr.implicitWidth + 40; height: 46; radius: Look.sq ? 0 : Look.rk * (hbm.pressed ? 14 : 23)
                color: main ? pal.primary : make ? (hbm.containsMouse ? Qt.lighter(pal.container, 1.12) : pal.container) : (hbm.containsMouse && can ? pal.cardHi : pal.card); opacity: can ? 1 : 0.4
                Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                Row { id: hr; anchors.centerIn: parent; spacing: 7
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 19; name: hb.modelData[1]; glyph: ""; color: hb.main ? pal.inkPrimary : hb.make ? pal.inkContainer : pal.fg }
                    Text { visible: hb.modelData[2] !== ""; anchors.verticalCenter: parent.verticalCenter; text: hb.modelData[2]; color: hb.main ? pal.inkPrimary : hb.make ? pal.inkContainer : pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold } }
                MouseArea { id: hbm; anchors.fill: parent; hoverEnabled: true; cursorShape: hb.can ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: { const a = hb.modelData[0]; if (a === "shelf") { Sfx.play("click"); ed.shelf = !ed.shelf } else if (a === "done") { settleT.stop(); ld.flush(); ed.leave() } else if (a === "cancel") ed.cancel(); else if (a === "undo") ed.undo(); else if (a === "make") ed.create(); else ed.redo() } }
            }
        }
    }
    // Desktop | Lock screen | Dock
    Rectangle {
        id: sw
        z: 31
        x: Math.round(ed.mode === "dock" ? 32 : (ed.ox + (stage.width * ed.k - width) / 2) * (1 - ed.sh) + ed.swX * ed.sh)
        y: ed.mode === "dock" ? 22 + ed.topRoom : (ed.ph - 74 + (1 - ed.ui) * 40) * (1 - ed.sh) + (18 - (1 - ed.ui) * 40) * ed.sh; opacity: ed.ui; visible: opacity > 0.01
        Behavior on x { enabled: ed.ui > 0.98 && (ed.sh === 0 || ed.sh === 1); NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
        Behavior on y { enabled: ed.ui > 0.98 && (ed.sh === 0 || ed.sh === 1); NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
        width: swr.width + 12; height: 54; radius: Look.sq ? 0 : Look.rk * 27; color: pal.card
        readonly property var modes: [["desktop", "desktop_windows", Tr.t("Desktop")], ["lock", "lock", Tr.t("Lock screen")], ["dock", "dock_to_bottom", Tr.t("Dock and icons")]]
        property Item cur: null
        Rectangle { visible: sw.cur !== null; x: 6 + (sw.cur ? sw.cur.x : 0); y: 6; width: sw.cur ? sw.cur.width : 0; height: 42; radius: Look.sq ? 0 : Look.rk * 21; color: pal.primary
            Behavior on x { NumberAnimation { duration: Look.ms(380); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } Behavior on width { NumberAnimation { duration: Look.ms(380); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
        Row { id: swr; x: 6; y: 6
            Repeater { model: sw.modes
                delegate: Item { id: sg; required property var modelData; readonly property bool on: ed.mode === modelData[0]
                    width: sgr.implicitWidth + 36; height: 42
                    onOnChanged: if (on) sw.cur = sg
                    Component.onCompleted: if (on) sw.cur = sg
                    Row { id: sgr; anchors.centerIn: parent; spacing: 8
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: sg.modelData[1]; glyph: ""; color: sg.on ? pal.inkPrimary : pal.fg }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: sg.modelData[2]; color: sg.on ? pal.inkPrimary : pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); ed.go(sg.modelData[0]) } } } } }
    }
    Loader {
        id: shelfV
        anchors.fill: parent; z: 25
        readonly property bool want: (ed.shelf || ed.sh > 0.001) && (ed.pv > 0.7 || (kept && ed.pv > 0.01))
        property bool kept: false
        property real come: 0
        NumberAnimation { id: comeA; onFinished: if (ed.shelf && ed.home && ed.sel === "" && ed.making === "" && !ed.leaving) shelfV.focusIn(); target: shelfV; property: "come"; from: 0; to: 1; duration: Look.ms(560); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph }
        onWantChanged: if (want) { kept = true; if (source == "") setSource("WidgetShelf.qml", { ed: ed, pal: ed.epal }) } else { kept = false; source = "" }
        onLoaded: { item.t = Qt.binding(function() { return ed.sh * ed.ui * shelfV.come }); comeA.restart(); item.focusIn() }
        function focusIn() { if (item) item.focusIn() }
    }
    // the side: the widgets (or the dock), the clock, the lock screen's parts
    readonly property bool clockPanel: (mode === "desktop" && sel === "clock") || (mode === "lock" && part === "clock")
    EditPanel {
        id: panel
        ed: ed
        mode: ed.mode
        only: ed.more === "visualizer" || ed.more === "terminal" ? ed.more : ""
        width: ed.panelW
        x: ed.panelX - ed.rightRoom
        y: ed.widePicker ? ed.ph - ed.sideEnd - height : ed.sideY + ed.topRoom + ed.tabsH
        maxH: ed.panelH - ed.topRoom - ed.tabsH
        shown: ed.ready && !ed.leaving && (ed.home ? ed.more === "visualizer" || ed.more === "terminal" : !ed.shelf) && (ed.mode !== "lock" || ed.part === "widgets") && !ed.clockPanel
        z: 30
    }
    // V9.1.7: the lock screen: its widgets, its clock, the music, you and the picture, one tab each
    readonly property real tabsH: mode === "lock" ? 64 : 0
    Rectangle {
        id: lt
        z: 31
        readonly property var all: [["widgets", "widgets", Tr.t("Widgets")], ["clock", "schedule", Tr.t("Clock")], ["side", "music_note", Tr.t("Music")], ["user", "person", Tr.t("You")], ["back", "wallpaper", Tr.t("Picture")]]
        property real p: ed.ready && !ed.leaving && !ed.shelf && ed.mode === "lock" ? 1 : 0
        Behavior on p { NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        visible: p > 0.01; opacity: p
        x: ed.sideX + 60 * (1 - p); y: ed.sideY; width: ed.sideW; height: 52; radius: Look.sq ? 0 : Look.rk * 26; color: pal.surface; border.width: 1; border.color: pal.line
        readonly property int at: { for (let i = 0; i < all.length; i++) if (all[i][0] === ed.part) return i; return 0 }
        readonly property real small: 46
        readonly property real big: width - 12 - small * (all.length - 1)
        Rectangle { x: 6 + lt.at * lt.small; y: 6; width: lt.big; height: 40; radius: Look.sq ? 0 : Look.rk * 20; color: pal.primary
            Behavior on x { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
        Row { x: 6; y: 6
            Repeater { model: lt.all
                delegate: Item {
                    id: lti
                    required property var modelData
                    required property int index
                    readonly property bool on: lt.at === index
                    width: on ? lt.big : lt.small; height: 40; clip: true
                    Behavior on width { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
                    Row { anchors.centerIn: parent; spacing: 7
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 19; name: lti.modelData[1]; glyph: ""; color: lti.on ? pal.inkPrimary : (ltm.containsMouse ? pal.fg : pal.dim) }
                        Text { visible: lti.on; anchors.verticalCenter: parent.verticalCenter; text: lti.modelData[2]; color: pal.inkPrimary; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold } }
                    MouseArea { id: ltm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); ed.sel = ""; ed.part = lti.modelData[0]; keys.forceActiveFocus() } }
                }
            }
        }
    }
    Rectangle {
        id: ins
        z: 30
        readonly property bool shown: ed.ready && !ed.leaving && ((ed.mode === "lock" && ed.part !== "widgets") || ed.clockPanel)
        property real p: shown ? 1 : 0
        Behavior on p { NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        visible: p > 0.01; opacity: p
        x: ed.panelX + 60 * (1 - p); y: ed.sideY + ed.tabsH; width: ed.panelW; height: Math.min(ed.panelH - ed.tabsH, insF.contentHeight + 36); radius: Look.sq ? 0 : Look.rk * 30; color: pal.surface; border.width: 1; border.color: pal.line
        Behavior on height { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        Frame { visible: Look.sq && Look.frameIn > 0 }
        MouseArea { anchors.fill: parent }
        Flickable {
            SmoothWheel { flick: insF }
            id: insF
            anchors.fill: parent; anchors.margins: 18; clip: true; boundsBehavior: Flickable.StopAtBounds
            contentHeight: ed.clockPanel || (ed.mode !== "lock") ? icl.implicitHeight : ilk.implicitHeight
            InspectClock {
                id: icl
                width: parent.width; visible: ed.clockPanel || ed.mode !== "lock"
                pal: epal; lock: ed.mode === "lock"; hh: ed.two(ed.now.getHours()); mm: ed.two(ed.now.getMinutes())
                rev: ed.lockRev + (ed.root && ed.root.cfgText ? 0 : 0)
                get: ed.clockGet; set: ed.clockSet
            }
            InspectLock {
                id: ilk
                width: parent.width; visible: ed.mode === "lock" && !ed.clockPanel
                pal: epal; part: ed.part === "" ? "back" : ed.part; rev: ed.lockRev; get: ed.lget; set: ed.lset; busy: ed.depthBusy
                onSetup: { ed.depthBusy = true; depthP.running = true }
            }
        }
    }
    Connections { target: ed.root; function onCfgChanged() { ed.lockRev++ } }
    Process { id: depthP; command: [Quickshell.env("HOME") + "/.local/bin/rice-depth", "setup"]; onExited: ed.depthBusy = false }

    // ---------- small parts ----------
    component EdChip: Rectangle {
        property string text: ""
        height: 30
        width: ct.implicitWidth + 18
        radius: Look.sq ? 0 : Look.rk * (15)
        color: pal.surface
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        T { id: ct; anchors.centerIn: parent; text: parent.text; font.pixelSize: 11; color: pal.fg }
    }
    component EdIcon: Rectangle {
        id: ei
        property string icon: ""
        property string tip: ""
        property bool danger: false
        property bool active: false
        property bool big: false
        signal clicked()
        width: big ? 40 : 30
        height: width
        radius: Look.sq ? 0 : Look.rk * (height / 2)
        color: danger ? (im.containsMouse ? "#e0505a" : "#b8434b")
                      : (active ? pal.fg : (im.containsMouse ? pal.cardHi : pal.surface))
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        scale: im.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Behavior on color { ColorAnimation { duration: 100 } }
        T { kind: "icon"; anchors.centerIn: parent; text: ei.icon; font.pixelSize: ei.big ? 15 : 13; color: ei.active ? "#0d0d0d" : pal.fg }
        Rectangle {
            visible: im.containsMouse && ei.tip.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: -height - 6
            width: tt.implicitWidth + 14; height: 22; radius: Look.sq ? 0 : Look.rk * (7)
            color: pal.fg
            z: 30
            T { id: tt; anchors.centerIn: parent; text: ei.tip; font.pixelSize: 10; font.bold: true; color: "#0d0d0d" }
        }
        MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ei.clicked() }
    }
    component EdSlider: Rectangle {
        id: es
        property string icon: ""
        property string tip: ""
        property real value: 1
        property real from: 0
        property real shown: value
        property var say: function(v) { return Math.round(v * 100) + "%" }
        signal moved(real v)
        signal done(real v)
        onValueChanged: if (!sm.pressed) shown = value
        height: 32
        width: 186
        radius: Look.sq ? 0 : Look.rk * (16)
        color: pal.surface
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        T { id: si; kind: "icon"; x: 10; anchors.verticalCenter: parent.verticalCenter; text: es.icon; font.pixelSize: 12; color: pal.dim }
        T { id: sv; x: 28; anchors.verticalCenter: parent.verticalCenter; text: es.say(es.shown); font.pixelSize: 11; color: pal.fg; width: 38 }
        Rectangle {
            id: track
            x: 70; anchors.verticalCenter: parent.verticalCenter
            width: es.width - 82; height: 8; radius: Look.sq ? 0 : Look.rk * (4)
            color: Qt.rgba(1, 1, 1, 0.1)
            Rectangle { width: Math.max(8, parent.width * (es.shown - es.from) / (1 - es.from)); height: parent.height; radius: Look.sq ? 0 : Look.rk * (4); color: pal.primary }
            MouseArea {
                id: sm
                anchors.fill: parent
                anchors.margins: -8
                cursorShape: Qt.PointingHandCursor
                function at(mx) { return Math.max(es.from, Math.min(1, es.from + (1 - es.from) * (mx - 8) / track.width)) }
                onPressed: function(m) { es.shown = at(m.x); es.moved(es.shown) }
                onPositionChanged: function(m) { if (pressed) { es.shown = at(m.x); es.moved(es.shown) } }
                onReleased: es.done(es.shown)
            }
        }
        Rectangle {
            visible: (sm.containsMouse || sm.pressed) && es.tip.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height + 6
            width: stt.implicitWidth + 14; height: 22; radius: Look.sq ? 0 : Look.rk * (7)
            color: pal.fg
            T { id: stt; anchors.centerIn: parent; text: es.tip; font.pixelSize: 10; font.bold: true; color: "#0d0d0d" }
        }
    }
    component EdDrop: Rectangle {
        id: dd
        property var options: []       // [[value, label], ...]
        property string current: ""
        property bool open: false
        property bool up: false         // open the list upwards
        signal chosen(string v)
        function labelOf(v) { for (let i = 0; i < options.length; i++) if (options[i][0] === v) return options[i][1]; return options.length ? options[0][1] : "" }
        height: 32
        width: 140
        radius: Look.sq ? 0 : Look.rk * (16)
        color: dmo.containsMouse || open ? pal.cardHi : pal.surface
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        z: open ? 40 : 0
        T { x: 12; anchors.verticalCenter: parent.verticalCenter; text: Tr.t(dd.labelOf(dd.current)); font.pixelSize: 12 }
        T { kind: "icon"; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: dd.open ? "" : ""; font.pixelSize: 10; color: "#b0b0b6" }
        MouseArea { id: dmo; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dd.open = !dd.open }
        Rectangle {
            visible: dd.open
            y: dd.up ? -height - 6 : parent.height + 6
            width: parent.width
            height: Math.min(optCol.implicitHeight + 8, 9 * 30 + 8)
            clip: true
            radius: Look.sq ? 0 : Look.rk * (10)
            color: pal.surface
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.1)
            // (many looks: it scrolls)
            Flickable { id: optF; anchors.fill: parent; anchors.margins: 4; contentHeight: optCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                SmoothWheel { flick: optF }
            Column {
                id: optCol
                width: optF.width
                Repeater {
                    model: dd.options
                    delegate: Rectangle {
                        width: optCol.width; height: 30; radius: Look.sq ? 0 : Look.rk * (7)
                        color: om.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        T { x: 10; anchors.verticalCenter: parent.verticalCenter; text: Tr.t(modelData[1]); font.pixelSize: 12; font.bold: modelData[0] === dd.current }
                        T { visible: modelData[0] === dd.current; kind: "icon"; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: ""; font.pixelSize: 10 }
                        MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { dd.open = false; dd.chosen(modelData[0]) } }
                    }
                }
            } }
            Rectangle { visible: optF.contentHeight > optF.height + 1; anchors.right: parent.right; anchors.rightMargin: 3; width: 3; radius: 1.5; color: pal.dim; height: Math.max(20, optF.height * optF.height / Math.max(1, optF.contentHeight)); y: 4 + (optF.height - height) * optF.contentY / Math.max(1, optF.contentHeight - optF.height) }
        }
    }

    // V10: the sheet on which you make a widget of your own
    Loader { anchors.fill: parent; z: 70; active: ed.making !== ""; sourceComponent: OwnMaker { book: ed.book; pal: ed.epal; wid: ed.making; blank: ed.makeNew; onDone: function(kept) { ed.madeIt = kept; ed.made() } } }
    // a soft click on every button here (Settings > Sfx & sounds)
    SfxTap { visible: ed.visible }
}
