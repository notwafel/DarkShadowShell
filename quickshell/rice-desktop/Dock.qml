import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick

// The dock (Settings > Dock), rebuilt in V3.22. Two layer windows:
//   - the dock itself, which only exists while it is shown, at its full size (it never resizes while it moves);
//   - with "Show on hover", a thin invisible strip along the screen edge that brings it back.
// Bottom, left or right edge. Pinned apps from desktop.json, then every open app; the song that plays; apps button.
Scope {
    id: dock
    property var dc: ({})
    // V4.89: how app icons look (Edit mode > Icons, desktop.json "icons") and the desktop shell (it opens Edit mode)
    property var ic: ({})
    // V10: which part of desktop.json it is: "dock", or "deskbar", the taskbar of Desktop mode: the same dock with settings of its own
    property string sect: "dock"
    // where the dock's window starts on the screen (the cards its modules open stand over them)
    readonly property real winX: !dockWin.screen || edge === "left" ? 0 : edge === "right" ? dockWin.screen.width - dockWin.width : (dockWin.screen.width - dockWin.width) / 2
    readonly property bool taskbar: sect === "deskbar"
    property var desk: null
    function editDock(sec) { if (desk) desk.startEditing(sec) }
    property bool pinned: false
    property bool hovering: false
    readonly property bool on: dc.enabled === true
    property var windowRects: []
    property bool windowGeometryReady: false
    readonly property bool smartHide: dc.smartHide === true
    readonly property bool autoHide: smartHide || dc.hover !== false
    readonly property bool windowNear: {
        if (!smartHide) return false
        if (Wm.told) return !Wm.known || Wm.busyOn(Mon.screen ? Mon.screen.name : "", true)
        if (!windowGeometryReady) return true
        if (!Mon.screen) return false
        const w = Mon.screen.width, h = Mon.screen.height
        const full = style === "full"
        const length = full ? (vert ? h : w) : list.restLength + 20
        const margin = off
        const x = edge === "left" ? margin : edge === "right" ? w - thick - margin : (w - length) / 2
        const y = vert ? (h - length) / 2 : h - thick - margin
        const r = x + (vert ? thick : length), b = y + (vert ? length : thick)
        return windowRects.some(win => win[0] <= r + 10 && win[0] + win[2] >= x - 10
            && win[1] <= b + 10 && win[1] + win[3] >= y - 10)
    }
    readonly property real bottomClearance: on && !vert ? thick + off : 0
    readonly property bool reveal: on && (!autoHide || (smartHide && !windowNear) || pinned
        || hovering || apps.open || edit.open || editing)
    // Settings > Dock > Keep room for it: while the dock stays out (no hover-to-reveal, or held open with its pin),
    // windows keep away from it, like they do from the bar (an open browser ends above it, not under it)
    readonly property bool reserve: on && dc.reserve !== false && (!autoHide || pinned)
    readonly property string edge: dc.position === "left" || dc.position === "right" ? dc.position : "bottom"
    readonly property bool vert: edge === "left" || edge === "right"
    readonly property real alpha: Look.flat ? 1 : (dc.opacity !== undefined ? Number(dc.opacity) : 0.78)
    // the app icons (AppIcon.qml): Edit mode > Icons, else Settings > Dock: in a neutral grey (Tint), in a shade of your
    // wallpaper (Match the wallpaper, the default) or as they come
    readonly property string look: {
        const l = ic && ic.look ? ic.look : "auto"
        if (l !== "auto") return l
        return dc.tint === true ? "grey" : (dc.shade !== false ? "tinted" : "original")
    }
    // V4.87: its look (right click on the dock > Edit dock): floating, pills (every app on a tile of its own) or full
    // (the whole edge); the icon size, the room between apps and a shape each app sits on
    readonly property string style: ["pills", "full", "edge"].indexOf(dc.style) >= 0 ? dc.style : "floating"
    // V10: "edge": one piece with the edge of the screen, like the tools at the side: it grows out of it, with soft corners where
    // the two meet
    readonly property bool grown: style === "edge"
    readonly property int off: style === "full" || grown ? 0 : 10       // its room to the edge
    readonly property real t1: Math.max(0, Math.min(1, t))
    property real rise: grown ? 0 : 1                                    // the apps come out of the edge one after the other
    NumberAnimation { id: riseA; target: dock; property: "rise"; to: 1; duration: Look.ms(720) }
    function up(i) { return !grown ? 1 : 1 - Math.pow(1 - Math.max(0, Math.min(1, (rise * 720 - 60 - Math.min(i, 12) * 28) / 320)), 3) }
    // the shape every app sits on: Edit mode > Icons (V4.89), else the dock's own (V4.87)
    readonly property color filledColor: ic && /^#[0-9a-f]{6}$/i.test(ic.fill || "") ? Qt.color(ic.fill) : "transparent"
    readonly property real symbolScale: Math.max(0.7, Math.min(1.25, Number(ic.symbolSize || 100) / 100))
    readonly property string shape: {
        const s = ic && ic.shape !== undefined ? ic.shape : "auto"
        if (s !== "auto") return s === "none" ? "" : s
        if (dc.iconShape) return dc.iconShape
        if (style === "pills") return "squircle"
        return ["themed", "filled", "mono"].includes(look) ? Look.shape : ""
    }
    readonly property int icon: Math.max(24, Math.min(64, dc.iconSize || 34))     // app icon size
    // V4.89: the shape takes the icon's own room (it made the dock bigger before; now the picture sits inside it)
    readonly property int tile: icon
    readonly property int gap: dc.gap !== undefined ? Math.max(0, Math.min(24, dc.gap)) : 6
    readonly property int cell: tile + 12   // room for one app along the dock
    readonly property int thick: tile + 26  // the dock's width across
    property bool editing: false

    // 0 = hidden, 1 = shown; the window stays until the slide is over
    property real t: 0
    onRevealChanged: if (slide) {
        slide.to = reveal ? 1 : 0
        slide.duration = Look.ms(reveal ? (dc.showMs ?? 210) * (grown ? 2.2 : 1) : (dc.hideMs ?? 450) * (grown ? 0.7 : 1))
        if (reveal && grown) { if (t < 0.05) rise = 0; riseA.restart() }
        slide.start()
    }
    Component.onCompleted: if (reveal && !slide.running) { t = 1; rise = 1 }
    onGrownChanged: if (!riseA.running) rise = 1
    SampledMotion {
        id: slide
        target: dock
        property: "t"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: dock.grown ? (dock.reveal ? Look.spatial : Look.away) : (dock.reveal ? Look.decel : Look.accel)
    }

    property bool initDone: false
    // Settings > Dock > Pinned at startup: at the start, and at once when you switch it (V4.95; before, it waited for the
    // next start, so the switch looked like it did nothing)
    property bool lastPinStart: false
    onDcChanged: {
        if (!initDone && dc.enabled !== undefined) { pinned = dc.pinnedStartup === true; lastPinStart = pinned; initDone = true; return }
        const ps = dc.pinnedStartup === true
        if (initDone && ps !== lastPinStart) { lastPinStart = ps; pinned = ps }
    }
    // it only hides when the pointer is really off the dock (a stray "exited" while the dock grows or while an icon
    // is clicked made it hide and come back over and over)
    Timer { id: hideTimer; interval: dock.smartHide ? 80 : 700; onTriggered: if (!dockMouse.containsMouse && !dock.overPanelItems && !apps.overPanel) dock.hovering = false }
    onWindowNearChanged: if (smartHide && windowNear && dockMouse && !dockMouse.containsMouse && !overPanelItems)
        hovering = false
    // V5.01: the pointer on the dock's own card, its apps and modules included. A module or an icon with its own
    // hover took the hover from dockMouse (it lies under the card): the dock hid under the pointer and came back,
    // over and over, when you went from an empty spot of the dock onto an icon
    property bool overPanelItems: false
    DockApps { id: apps; dock: dock }
    DockEdit { id: edit; dock: dock; appsMenu: apps }
    NPal { id: pal; theme: "shell"; alpha: dock.alpha }
    function setKey(k, v) {
        const n = JSON.parse(JSON.stringify(dc))
        // the modules come as a list ("clock,battery" or "none" for desktop-set)
        if (k === "behavior") {
            n.smartHide = v === "near"
            n.hover = v !== "always"
        } else n[k] = k === "mods" ? (v === "none" ? [] : String(v).split(",")) : v
        dc = n                                                           // at once; desktop.json says the same a moment later
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" " + sect + " \"$1\" \"$2\"", "_", k, String(v === "" ? "none" : v)])
    }
    // while a slider in Edit mode moves: the dock follows at once, desktop.json only when it is let go (setKey)
    function preview(k, v) { const n = JSON.parse(JSON.stringify(dc)); n[k] = v; dc = n }
    // a pinned icon is known by the name it was pinned under (its entry may have been found another way)
    function idOf(it) { return it.pin ? it.key : (it.eid ? it.eid.replace(/\.desktop$/, "") : it.key) }
    // V7.0 (issue #21): a row holds strings and yes/no only (key, eid, icon, ename, tkey, running, act). Quickshell
    // deletes a Toplevel when its window closes and a DesktopEntry when the desktop files reload: a row that kept
    // one made a later binding read a dead object, and the whole shell crashed. They are looked up when used
    function tlOf(it) {
        if (!it || !it.tkey) return null
        const tl = ToplevelManager.toplevels.values
        for (let j = 0; j < tl.length; j++) if (tid(tl[j]) === it.tkey) return tl[j]
        return null
    }
    function entryOf(it) {
        if (!it || !it.eid) return null
        const all = DesktopEntries.applications.values
        for (let i = 0; i < all.length; i++) if (all[i].id === it.eid) return all[i]
        return DesktopEntries.heuristicLookup(it.eid.replace(/\.desktop$/, ""))
    }
    function row(e, t, key, pin) {
        return { key: key, pin: pin === true, eid: e ? (e.id || "") : "", icon: e ? (e.icon || "") : "", ename: e ? (e.name || "") : "",
                 tkey: t ? tid(t) : "", running: t !== null, act: t !== null && t.activated === true }
    }
    function isPinned(it) { return (dc.apps || []).indexOf(idOf(it)) >= 0 }
    function setApps(l) {
        const n = JSON.parse(JSON.stringify(dc)); n.apps = l; dc = n
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" dock-apps \"$1\"", "_", JSON.stringify(l)])
    }
    // (the app menu: it has told desktop-set already)
    function pinNow(id, on) {
        const n = JSON.parse(JSON.stringify(dc)); n.apps = on ? (n.apps || []).concat([id]) : (n.apps || []).filter(function(x) { return x !== id }); dc = n
    }
    // the apps of minimized windows (Desktop mode): their dot is a ring
    readonly property var resting: {
        if (!taskbar) return ({})
        const up = {}, o = {}
        for (const w of DeskMode.wins) up[Icons.appKey(w[1], w[2])] = true
        for (const t of ToplevelManager.toplevels.values) { const k = tid(t); if (!up[k]) o[k] = true }
        return o
    }
    function pin(it, on) {
        const id = idOf(it), l = (dc.apps || []).filter(function(x) { return x !== id })
        if (on) l.push(id)
        setApps(l)
    }
    function move(it, d) {
        const l = (dc.apps || []).slice(), i = l.indexOf(idOf(it)), j = i + d
        if (i < 0 || j < 0 || j >= l.length) return
        const x = l[i]; l[i] = l[j]; l[j] = x
        setApps(l)
    }

    function pickPlayer() {
        const l = Mpris.players.values
        for (let i = 0; i < l.length; i++) if (l[i].isPlaying) return l[i]
        return l.length > 0 ? l[0] : null
    }
    readonly property var player: pickPlayer()
    // V4.92: the modules (Edit mode > Dock > Modules): "music" is the song that plays, the others are DockMod.qml
    readonly property var mods: Array.isArray(dc.mods) ? dc.mods : ["music"]
    readonly property var otherMods: mods.filter(function(m) { return m !== "music" && m !== "apps" && m !== "pin" && m !== "launcher" })
    readonly property bool showMedia: mods.indexOf("music") >= 0 && dc.media !== false && player !== null
    // V4.94: the whole row in order; "apps" is where your apps are. Before V4.94 the list had only the modules
    // (after the apps), with the pin before and the all-apps button after them
    readonly property var layout: {
        let l
        if (mods.indexOf("apps") < 0) {
            l = (dc.pinButton === true ? ["pin"] : []).concat(["apps"]).concat(mods).concat(dc.appsButton !== false ? ["launcher"] : [])
        } else l = mods.slice()
        return l.filter(function(m) { return (m !== "pin" || dc.pinButton === true) && (m !== "launcher" || dc.appsButton !== false) })
    }
    // the full order as Edit mode shows it (the pin and the all-apps button too, even when Settings hides them)
    readonly property var order: mods.indexOf("apps") >= 0 ? mods : (dc.pinButton === true ? ["pin"] : []).concat(["apps"]).concat(mods).concat(dc.appsButton !== false ? ["launcher"] : [])
    Binding { target: BarSvc; property: "dockShown"; value: dock.on && dock.otherMods.some(function(m) { return m === "network" || m === "bluetooth" || m === "notifications" }) }

    // V4.92: magnify under the pointer, like the dock of macOS (Edit mode > Dock: 0 = off .. 100 = twice as big).
    // The apps near the pointer grow out of the dock, the closer the bigger, on a soft curve over about 2.5 apps.
    readonly property real mag: Math.max(0, Math.min(1, (dc.magnify !== undefined ? Number(dc.magnify) : 0) / 100))
    property real px: -100000              // the pointer along the dock, in the window
    property bool over: false               // the pointer is on the dock
    property real hovK: over && mag > 0 ? 1 : 0
    Behavior on hovK { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    readonly property real range: 2.6 * cell
    property var mf: []                     // how much each app grows (0 .. 1)
    function magnifyAt(p) {
        if (Math.abs(px - p) < 1) return
        px = p
        magnifyFrame.running = true
    }
    // Use the same visual update budget as the dock slide.
    FrameAnimation {
        id: magnifyFrame
        property double nextFrame: 0
        onTriggered: {
            const now = Date.now()
            if (now < nextFrame) return
            const gap = slide.frameInterval
            const due = Math.max(now - gap, nextFrame)
            nextFrame = due + (Math.floor((now - due) / gap) + 1) * gap
            running = false
            dock.updateMagnification()
        }
    }
    function updateMagnification() {
        if (mag <= 0) return
        const n = items.length
        const lead = list.restLayout.appsStart
        // Map the pointer to the resting row, which does not move when an icon expands.
        const windowLength = vert ? dockWin.height : dockWin.width
        const pr = px - (windowLength - list.restLength) / 2
        const out = []
        for (let i = 0; i < n; i++) {
            const c = lead + i * (cell + gap) + cell / 2
            const d = Math.abs(pr - c)
            out.push(d >= range ? 0 : (Math.cos(d / range * Math.PI) + 1) / 2)
        }
        mf = out
    }

    function tid(t) { return Icons.appKey(t.appId, t.title) }
    function build() {
        // depends on the app list too: when it is read again the old entries are deleted, and the dock must not keep them
        const all = DesktopEntries.applications.values
        const index = dock.entryIndex(all)
        const tl = ToplevelManager.toplevels.values
        const out = []
        const used = {}
        const apps = dc.apps || []
        for (let i = 0; i < apps.length; i++) {
            // V6.11 (issue #32): a pin whose app has no .desktop file under that name (an app pinned from its open
            // window, an AppImage, a game ...) was dropped here, so after a restart it was gone from the dock. Now a
            // looser search (the app's class, name or command) finds its entry, and without one the pin still stays:
            // with the open window, or with its own icon, started by its name as a command
            const e = DesktopEntries.heuristicLookup(apps[i]) || dock.looseEntry(index, apps[i])
            const ids = [apps[i].toLowerCase(), e ? (e.id || "").replace(/\.desktop$/, "").toLowerCase() : "", e ? (e.startupClass || "").toLowerCase() : ""]
            let t = null
            for (let j = 0; j < tl.length; j++) {
                const id = tid(tl[j])
                if (id !== "" && ids.indexOf(id) >= 0) { t = tl[j]; break }
            }
            if (t) used[tid(t)] = true
            out.push(row(e, t, apps[i], true))
        }
        for (let j = 0; j < tl.length; j++) {
            const id = tid(tl[j])
            if (id === "" || used[id]) continue
            used[id] = true
            out.push(row(DesktopEntries.heuristicLookup(id.indexOf("darkshadow-") === 0 ? id : tl[j].appId), tl[j], id, false))
        }
        return out
    }
    readonly property var items: build()
    function entryIndex(all) {
        const idx = {}
        for (let i = 0; i < all.length; i++) {
            const e = all[i]
            const id = (e.id || "").replace(/\.desktop$/, "").toLowerCase()
            const cmd = e.command && e.command.length > 0 ? String(e.command[0]).split("/").pop().toLowerCase() : ""
            const keys = [id, (e.startupClass || "").toLowerCase(), (e.name || "").toLowerCase(), cmd, id.split(".").pop()]
            for (const k of keys) if (k !== "" && idx[k] === undefined) idx[k] = e
        }
        return idx
    }
    function looseEntry(index, key) {
        const k = String(key || "").toLowerCase()
        return k !== "" && index[k] !== undefined ? index[k] : null
    }
    // a pin with no app entry: start it by its name, if there is such a command
    function runKey(k) {
        if (!/^[A-Za-z0-9._+-]+$/.test(k || "")) return
        Quickshell.execDetached(["bash", "-c", "command -v \"$1\" >/dev/null 2>&1 && exec setsid -f \"$1\"", "_", k])
    }
    function iconFor(it) {
        const n = it.eid ? it.icon : (it.tkey || it.key || "")
        const p = n !== "" ? Icons.get(n, true) : ""
        return p !== "" ? p : Icons.get("application-x-executable", true)
    }

    // the pin and apps buttons: the apps' shape (a rounded square without one)
    component DockTile: Item {
        property color color: "transparent"
        anchors.fill: parent
        Rectangle { anchors.fill: parent; visible: dock.shape === ""; radius: Look.sq ? 0 : (width * 0.36); color: parent.color
            Behavior on color { ColorAnimation { duration: 140 } } }
        Blob { anchors.fill: parent; visible: dock.shape !== ""; kind: dock.shape === "squircle" ? "square" : dock.shape; corner: 0.34; color: parent.color }
    }

    // ---------------- the strip that brings the dock back ----------------
    PanelWindow {
        screen: Mon.screen
        id: strip
        visible: dock.on && dock.autoHide && !dock.reveal
        color: "transparent"
        anchors { bottom: dock.edge === "bottom"; left: dock.edge === "left"; right: dock.edge === "right" }
        readonly property int depth: dock.smartHide ? 8 : 3
        implicitWidth: dock.vert ? depth : Math.max(200, dockWin.restWidth + (dock.smartHide ? 40 : 0))
        implicitHeight: dock.vert ? Math.max(200, dockWin.restHeight + (dock.smartHide ? 40 : 0)) : depth
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "rice-dock-edge"
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: { hideTimer.stop(); dock.hovering = true }
            onExited: if (dock.smartHide && !dockMouse.containsMouse && !dock.overPanelItems) hideTimer.restart()
        }
    }

    // ---------------- the dock ----------------
    PanelWindow {
        screen: Mon.screen
        id: dockWin
        visible: dock.on && (dock.reveal || dock.t > 0.01)
        color: "transparent"
        anchors {
            bottom: dock.edge === "bottom" || (dock.vert && dock.style === "full")
            top: dock.vert && dock.style === "full"
            left: dock.edge === "left" || (!dock.vert && dock.style === "full")
            right: dock.edge === "right" || (!dock.vert && dock.style === "full")
        }
        // the full style: the window spans the edge by its anchors (its length comes from the screen, not the panel)
        // with magnifying on: room for the apps that grow out of the dock, and a window that keeps its size while they
        // do (it changed with every move of the pointer before it had that room)
        readonly property real popOut: dock.mag > 0 ? Math.ceil(dock.tile * dock.mag) + 8 : 0
        readonly property real grow: dock.mag > 0 ? Math.ceil(dock.range * dock.mag) : 0
        readonly property real restWidth: dock.vert ? dock.thick : list.restLength + 20
        readonly property real restHeight: dock.vert ? list.restLength + 20 : dock.thick
        implicitWidth: dock.style === "full" ? (dock.vert ? panel.width + popOut : 0) : (dock.vert ? dock.thick + 18 + popOut : restWidth + (dock.grown ? 64 : 24) + grow)
        implicitHeight: dock.style === "full" ? (dock.vert ? 0 : panel.height + popOut) : (dock.vert ? restHeight + (dock.grown ? 64 : 24) + grow : dock.thick + 18 + popOut)
        // Keep the edge-to-dock corridor interactive throughout the reveal.
        mask: Region {
            x: dock.vert ? 0 : Math.max(0, Math.floor(panel.x))
            y: dock.vert ? Math.max(0, Math.floor(panel.y)) : 0
            width: dock.vert ? dockWin.width : Math.ceil(panel.width)
            height: dock.vert ? Math.ceil(panel.height) : dockWin.height
        }
        exclusionMode: dock.reserve ? ExclusionMode.Normal : ExclusionMode.Ignore
        // the panel's width across and its 10 px from the edge
        exclusiveZone: dock.reserve ? dock.thick + dock.off : 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "rice-dock"
        // niri: blur behind the dock while it is out (Hyprland blurs this layer with its own rule)
        NiriBlur { win: dockWin; items: dock.grown ? [panel, earA, earB] : [panel]; on: dock.dc.background !== false }

        MouseArea {
            id: dockMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            // while it slides away, a window that appears or moves under a still pointer says "entered" by itself:
            // only a real movement of the pointer brings the dock back then
            onEntered: { hideTimer.stop(); if (dock.reveal) dock.hovering = true }
            onPositionChanged: function(m) {
                hideTimer.stop(); dock.hovering = true
            }
            onExited: if (dock.autoHide && !edit.open) hideTimer.restart()
        }

        HoverHandler {
            id: dockPointer
            blocking: false
            enabled: dock.mag > 0 && dock.reveal && dock.t > 0.8
            function track() { dock.magnifyAt(dock.vert ? point.position.y : point.position.x) }
            onPointChanged: if (hovered) track()
            onHoveredChanged: {
                dock.over = hovered
                if (hovered) { track(); magnifyFrame.running = true }
            }
        }

        Rectangle {
            id: panel
            Frame { }      // V4.98 Minimal mode
            HoverHandler {
                id: panelHover
                onHoveredChanged: {
                    dock.overPanelItems = hovered
                    if (hovered) { hideTimer.stop(); if (dock.reveal) dock.hovering = true }
                    else if (dock.autoHide && !edit.open && !dockMouse.containsMouse) hideTimer.restart()
                }
            }
            Loader { z: 6; width: parent.width; active: Fest.caps && !panel.bare && !Look.sq && !dock.vert; sourceComponent: SnowCap { r: panel.rr; size: 0.76 } }
            // sits 10 px from its edge; hidden = slid out over that edge
            readonly property real away: dock.grown ? dock.thick + 2 : dock.thick + 14
            // grown out of the edge: it goes on past it, so its spring never shows a gap there
            readonly property real bleed: dock.grown ? 40 : 0
            readonly property real tight: dock.grown ? 0.72 + 0.28 * dock.t1 : 1
            readonly property bool full: dock.style === "full"
            readonly property real m: dock.off - bleed
            x: dock.vert ? (dock.edge === "left" ? m : parent.width - width - m) : (full ? 0 : (parent.width - width) / 2)
            y: dock.vert ? (full ? 0 : (parent.height - height) / 2) : parent.height - height - m
            transform: Translate {
                x: dock.edge === "left" ? -panel.away * (1 - dock.t) : (dock.edge === "right" ? panel.away * (1 - dock.t) : 0)
                y: dock.edge === "bottom" ? panel.away * (1 - dock.t) : 0
            }
            opacity: dock.grown ? 1 : 0.4 + 0.6 * dock.t
            width: dock.vert ? dock.thick + bleed : (full ? parent.width : (list.implicitWidth + 20) * tight)
            height: dock.vert ? (full ? parent.height : (list.implicitHeight + 20) * tight) : dock.thick + bleed
            clip: dock.grown && dock.t < 0.98
            readonly property real rr: Look.sq ? 0 : (full ? 0 : Math.min(dock.thick / 2, 26))
            radius: rr
            topLeftRadius: dock.grown && dock.edge === "left" ? 0 : radius
            topRightRadius: dock.grown && dock.edge === "right" ? 0 : radius
            bottomLeftRadius: dock.grown && dock.edge !== "right" ? 0 : radius
            bottomRightRadius: dock.grown && dock.edge !== "left" ? 0 : radius
            readonly property bool bare: dock.dc.background === false || dock.style === "pills"
            color: bare ? "transparent" : pal.surface
            border.width: bare || full || dock.grown ? 0 : 1
            border.color: pal.line
            Skin { r: parent.rr; k: parent.bare ? 0 : 1; edge: !parent.full && !dock.grown }
            Behavior on radius { NumberAnimation { duration: 240 } }
            // a right click on the dock: its menu (Edit dock, Add apps)
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: function(m) { const p = mapToItem(null, m.x, m.y); edit.menuAt(null, p.x, p.y, dockWin) }
            }

            // V4.94: the dock is a row in the order you set (Edit mode > Dock > Modules): the pin, your apps, the song,
            // the modules and the all-apps button, each on either side of the apps. A part that comes grows in,
            // the others slide aside to make room
            Transition { id: slideT; NumberAnimation { properties: "x,y"; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.05 } }
            Grid {
                id: list
                anchors.centerIn: parent
                scale: panel.tight
                anchors.horizontalCenterOffset: dock.edge === "left" ? panel.bleed / 2 : (dock.edge === "right" ? -panel.bleed / 2 : 0)
                anchors.verticalCenterOffset: dock.edge === "bottom" ? -panel.bleed / 2 : 0
                spacing: dock.gap
                readonly property var restLayout: {
                    let end = 0, appsStart = 0, count = 0
                    for (const part of children) {
                        if (part.kind === undefined || (part.kind === "music" && !dock.showMedia)) continue
                        if (count++) end += dock.gap
                        if (part.kind !== "apps") {
                            end += dock.vert ? part.height : part.width
                            continue
                        }
                        const left = part.index > 0 && dock.style !== "pills"
                        const right = part.index < dock.layout.length - 1 && dock.style !== "pills"
                        const dividers = Number(left) + Number(right)
                        const slots = dock.items.length + dividers
                        appsStart = end + (left ? 1 + dock.gap : 0)
                        end += dock.items.length * dock.cell + dividers + Math.max(0, slots - 1) * dock.gap
                    }
                    return { length: end, appsStart }
                }
                readonly property real restLength: restLayout.length
                onRestLayoutChanged: if (dock.over) magnifyFrame.running = true
                columns: dock.vert ? 1 : 1000
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter
                // (not while the apps grow under the pointer: the row would lag behind it)
                move: dock.hovK > 0.001 ? null : slideT
                // V8.50: a part that comes grows in by itself (below). As the grid's own "add" transition it could be stopped
                // half way by the first layout, and the dock stayed empty after a start
                Timer { id: bornT; interval: 2500; running: true }
                Repeater {
                    model: dock.layout
                    delegate: Loader {
                        id: part
                        required property string modelData
                        required property int index
                        Component.onCompleted: if (!bornT.running) growIn.start()
                        NumberAnimation { id: growIn; target: part; property: "scale"; from: 0.3; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 2 }
                        sourceComponent: modelData === "pin" ? pinC : (modelData === "apps" ? appsC : (modelData === "music" ? musicC
                                         : (modelData === "launcher" ? launcherC : modC)))
                        // a module that has nothing to show (the song while nothing plays) takes no room
                        visible: modelData !== "music" || dock.showMedia
                        property string kind: modelData
                        readonly property real k: modelData === "apps" ? 1 : dock.up(index < dock.layout.indexOf("apps") ? index : dock.items.length + index)
                        opacity: k
                        transform: Translate { x: dock.edge === "left" ? -26 * (1 - part.k) : (dock.edge === "right" ? 26 * (1 - part.k) : 0); y: dock.vert ? 0 : 26 * (1 - part.k) }
                    }
                }
            }

            // ---- the parts
            Component { id: modC
                DockMod { kind: parent ? parent.kind : ""; host: dock; np: pal }
            }
            Component { id: pinC
                Item {
                    width: dock.tile; height: dock.tile
                    DockTile { color: dock.pinned ? pal.primary : (pinM.containsMouse ? pal.cardHi : pal.card) }
                    MIcon { anchors.centerIn: parent; name: "keep"; glyph: String.fromCodePoint(0xF0403); size: 18
                        color: dock.pinned ? pal.inkPrimary : pal.fg; rotation: dock.pinned ? 0 : 45
                        Behavior on rotation { RotationAnimator { duration: 200 } } }
                    MouseArea { id: pinM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dock.pinned = !dock.pinned }
                }

            }
            Component { id: launcherC
                Item {
                    id: appsB
                    width: dock.tile + (dock.taskbar && !dock.vert ? 10 : 0); height: dock.tile
                    DockTile { visible: !dock.taskbar; color: appsM.containsMouse ? pal.cardHi : pal.card }
                    MIcon { visible: !dock.taskbar; anchors.centerIn: parent; name: "apps"; glyph: String.fromCodePoint(0xF003B); size: 18; color: pal.fg }
                    // the taskbar: the shell's own sign on the color of your wallpaper
                    Rectangle { visible: dock.taskbar; anchors.fill: parent; radius: Look.sq ? 0 : (apps.open || appsM.pressed ? 11 : height / 2); color: apps.open || appsM.containsMouse ? pal.primary : pal.container
                        Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 180 } }
                        AtomMark { readonly property color ink: apps.open || appsM.containsMouse ? pal.inkPrimary : pal.inkContainer
                            anchors.centerIn: parent; size: Math.round(dock.tile * 0.74); extras: false; hot: ink; warm: ink; cool: ink; glowColor: ink; running: visible && (apps.open || appsM.containsMouse) && !Look.calm
                            rotation: apps.open ? 90 : 0; Behavior on rotation { NumberAnimation { duration: Look.ms(420); easing.type: Easing.OutBack } } } }
                    MouseArea { id: appsM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        // the dock's own app menu (Settings > Dock > App menu), else the launcher
                        onClicked: { const p = appsB.mapToItem(null, appsB.width / 2, appsB.height / 2); apps.bx = dock.vert ? p.y + (dockWin.screen.height - dockWin.height) / 2 : p.x + (dockWin.screen.width - dockWin.width) / 2; if (dock.dc.appMenu !== false) apps.open = !apps.open; else Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-launch\""]) } }
                }
            }
            Component { id: musicC
                Rectangle {
                    readonly property bool pill: dock.style === "pills"
                    width: mediaG.width + (pill ? 20 : 0)
                    height: mediaG.height + (pill ? 16 : 0)
                    radius: Look.sq ? 0 : (Math.min(width, height) / 2)
                    color: pill ? pal.surface : "transparent"
                    border.width: pill ? 1 : 0; border.color: pal.line
                Grid {
                    id: mediaG
                    anchors.centerIn: parent
                    spacing: 8
                    columns: dock.vert ? 1 : 3
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter
                    RoundImage {
                        width: 38; height: 38; cornerRadius: 12; fallback: ""
                        source: dock.player && dock.player.trackArtUrl ? dock.player.trackArtUrl : ""
                    }
                    Column {
                        visible: dock.dc.nowText !== false && !dock.vert
                        width: 130
                        T { width: parent.width; elide: Text.ElideRight; font.pixelSize: 12; font.bold: true; text: dock.player ? (dock.player.trackTitle || "") : "" }
                        T { width: parent.width; elide: Text.ElideRight; font.pixelSize: 10; color: pal.dim; text: dock.player ? (dock.player.trackArtist || "") : "" }
                    }
                    Rectangle {
                        width: 34; height: 34; radius: Look.sq ? 0 : (17)
                        color: playM.containsMouse ? pal.cardHi : pal.card
                        Behavior on color { ColorAnimation { duration: 140 } }
                        MIcon { anchors.centerIn: parent; size: 16
                            name: dock.player && dock.player.isPlaying ? "pause" : "play_arrow"
                            glyph: String.fromCodePoint(dock.player && dock.player.isPlaying ? 0xF03E4 : 0xF040A) }
                        MouseArea { id: playM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (dock.player) dock.player.togglePlaying() }
                    }
                }
                }

            }
            // the apps: their own row, with a thin line on each side that has something next to it
            Component { id: appsC
                Grid {
                    id: appsRow
                    spacing: dock.gap
                    columns: dock.vert ? 1 : 1000
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter
                    readonly property int at: dock.layout.indexOf("apps")
                    Rectangle { visible: appsRow.at > 0 && dock.style !== "pills"; width: dock.vert ? 30 : 1; height: dock.vert ? 1 : 30; color: pal.track }
                Repeater {
                    model: dock.items
                    delegate: Item {
                        id: app
                        required property var modelData
                        required property int index
                        // magnified: it takes more room along the dock and its icon grows out of the dock's far side
                        readonly property real k0: dock.mag * dock.hovK * (index < dock.mf.length ? dock.mf[index] : 0)
                        property real k: k0
                        readonly property real len: dock.cell * (1 + k)
                        width: dock.vert ? dock.thick - 12 : len
                        height: dock.vert ? len : dock.thick - 12
                        z: k > 0.01 ? 2 : 1
                        readonly property real risen: dock.up(index)
                        opacity: risen
                        transform: Translate { x: dock.edge === "left" ? -26 * (1 - app.risen) : (dock.edge === "right" ? 26 * (1 - app.risen) : 0); y: dock.vert ? 0 : 26 * (1 - app.risen) }
                        readonly property bool running: modelData.running
                        readonly property bool act: modelData.act
                        AppIcon {
                            id: ico
                            readonly property real s: dock.tile * (1 + app.k)
                            x: dock.edge === "left" ? (app.width - dock.tile) / 2 + 2 : (dock.edge === "right" ? (app.width + dock.tile) / 2 - s - 2 : (app.width - s) / 2)
                            y: dock.vert ? (app.height - s) / 2 : (app.height + dock.tile) / 2 - s - 2
                            // Keep the icon texture and its internal animations at the base size.
                            size: dock.tile
                            scale: 1 + app.k
                            transformOrigin: Item.TopLeft
                            name: modelData.eid ? modelData.icon : (modelData.tkey || modelData.key || "")
                            keys: [modelData.key, modelData.eid, modelData.ename, modelData.tkey]
                            look: dock.look
                            shape: dock.shape
                            filledColor: dock.filledColor
                            symbolScale: dock.symbolScale
                            colors: pal
                            hover: appM.containsMouse && dock.mag === 0
                            pressed: appM.pressed
                            active: app.act
                        }
                        // open: a dot, the focused one a longer line
                        Rectangle {
                            visible: app.running
                            radius: Look.sq ? 0 : (2)
                            readonly property bool rest: dock.resting[app.modelData.tkey] === true
                            color: rest ? "transparent" : app.act ? pal.primary : pal.fg
                            border.width: rest ? 1 : 0; border.color: pal.fg
                            opacity: app.act && !rest ? 1 : 0.5
                            width: dock.vert ? 4 : (app.act ? 14 : 5)
                            height: dock.vert ? (app.act ? 14 : 5) : 4
                            x: dock.edge === "left" ? 0 : (dock.edge === "right" ? parent.width - width : (parent.width - width) / 2)
                            y: dock.vert ? (parent.height - height) / 2 : parent.height - height
                            Behavior on width { NumberAnimation { duration: 160 } }
                            Behavior on height { NumberAnimation { duration: 160 } }
                        }
                        MouseArea {
                            id: appM
                            x: Math.min(0, ico.x); y: Math.min(0, ico.y)
                            width: Math.max(app.width, ico.x + ico.s) - x
                            height: Math.max(app.height, ico.y + ico.s) - y
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: function(m) {
                                if (m.button === Qt.RightButton) { const p = mapToItem(null, m.x, m.y); edit.menuAt(modelData, p.x, p.y, dockWin); return }
                                const t = dock.tlOf(modelData), e = t ? null : dock.entryOf(modelData)
                                if (t && dock.taskbar && !Wm.drift) DeskMode.task(t.appId || modelData.key)
                                else if (t) t.activate()
                                else if (e) e.execute()
                                else dock.runKey(modelData.key)
                            }
                        }
                    }
                }

                    Rectangle { visible: appsRow.at >= 0 && appsRow.at < dock.layout.length - 1 && dock.style !== "pills"; width: dock.vert ? 30 : 1; height: dock.vert ? 1 : 30; color: pal.track }
                }
            }
        }

        // the soft corners where it meets the edge of the screen (its "edge" style)
        Ear { id: earA; r: dock.grown && !panel.bare ? 22 * dock.t1 : 0; fill: pal.surface; turn: dock.edge === "left" ? 3 : 2
            x: dock.vert ? (dock.edge === "left" ? 0 : parent.width - r) : panel.x - r; y: dock.vert ? panel.y - r : parent.height - r }
        Ear { id: earB; r: earA.r; fill: pal.surface; turn: dock.edge === "bottom" ? 3 : (dock.edge === "left" ? 0 : 1)
            x: dock.vert ? (dock.edge === "left" ? 0 : parent.width - r) : panel.x + panel.width; y: dock.vert ? panel.y + panel.height : parent.height - r }

        // a soft click on the dock's buttons (Settings > Sfx & sounds)
        SfxTap {}
    }
}
