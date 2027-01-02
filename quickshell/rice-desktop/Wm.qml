pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

// The window manager the shell runs in: Hyprland, niri, MangoWM, sway or DriftWM. The bar, the island and the game bar ask this for the
// workspaces and the focused window, so they work the same on all of them.
// Hyprland: Quickshell's own Hyprland module. niri: `niri msg --json event-stream` (the workspaces of each monitor,
// the windows, the focused one), kept up to date as niri sends changes. MangoWM (V9.7.1): `mmsg watch`; its tags are the
// workspaces here, put into the same shape as niri's. sway and DriftWM (V10): `rice-sway watch` and `rice-drift watch` say
// it in that shape already. `told`: one of these four, which tell the shell themselves
Singleton {
    id: wm
    readonly property bool niri: !!Quickshell.env("NIRI_SOCKET")
    readonly property bool mango: !niri && !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") && !!Quickshell.env("MANGO_INSTANCE_SIGNATURE")
    readonly property bool drift: !niri && !mango && String(Quickshell.env("XDG_CURRENT_DESKTOP") || "").toLowerCase().indexOf("driftwm") >= 0
    readonly property bool sway: !niri && !mango && !drift && !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") && !!Quickshell.env("SWAYSOCK")
    readonly property bool told: niri || mango || sway || drift
    // sway with effects (SwayFX) blurs, and plain sway does not: then the shell makes its own glass or stays solid
    property bool fx: false
    readonly property bool plain: sway && !fx
    readonly property bool hypr: !told
    // the window you are in covers this whole screen (the bar too). One that is full screen on another screen, a film beside your
    // work, does not count: with it the cards of this bar opened at the side, and its notifications took another way
    function fullOn(screen) {
        const t = ToplevelManager.activeToplevel
        if (!t || !t.fullscreen) return false
        const on = t.screens
        return !screen || !on || on.length === 0 || Array.prototype.some.call(on, function(s) { return !!s && s.name === screen.name })
    }
    readonly property string name: niri ? "niri" : mango ? "MangoWM" : drift ? "DriftWM" : sway ? (fx ? "SwayFX" : "sway") : "Hyprland"

    // ---------- niri: what the event stream says ----------
    property var nWs: []                 // [{id, idx, name, output, is_active, is_focused, active_window_id}]
    property var nWin: ({})              // id -> {id, title, app_id, workspace_id, is_focused, is_floating}
    property var occupiedMap: {          // workspace id -> has a window (one pass, not one scan per workspace)
        const s = {}
        for (const k in nWin) { s[nWin[k].workspace_id] = true; for (const a of nWin[k].also || []) s[a] = true }
        return s
    }
    property var nFocusWin: null         // id of the focused window
    property bool overview: false
    property int tick: 0                 // changes whenever something changed (bindings follow it)
    property int titleTick: 0            // the focused window's title changed

    Process {
        id: stream
        running: wm.niri
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: function(line) {
                let ev
                try { ev = JSON.parse(line) } catch (e) { return }
                wm.handle(ev)
            }
        }
        // niri restarted or the stream stopped: start it again
        onExited: restart.restart()
    }
    Timer { id: restart; interval: 1500; onTriggered: if (wm.niri) stream.running = true }

    // ---------- MangoWM ----------
    Process {
        id: mScreens
        running: wm.mango
        command: ["mmsg", "watch", "all-monitors"]
        stdout: SplitParser { onRead: function(line) { let j; try { j = JSON.parse(line) } catch (e) { return } if (j.monitors) wm.mangoScreens(j.monitors) } }
        onExited: mAgain.restart()
    }
    Process {
        id: mWindows
        running: wm.mango
        command: ["mmsg", "watch", "all-clients"]
        stdout: SplitParser { onRead: function(line) { let j; try { j = JSON.parse(line) } catch (e) { return } if (j.clients) wm.mangoWindows(j.clients) } }
        onExited: mAgain.restart()
    }
    Timer { id: mAgain; interval: 1500; onTriggered: if (wm.mango) { mScreens.running = true; mWindows.running = true } }
    property string mSaid: ""            // the workspaces as they were said last
    property string mWas: ""             // the windows, without what changes all the time (titles, places)
    // the windows in the order you used them, the newest first (Alt + Tab: MangoWM does not say when)
    property var recent: []
    function used(id) { if (id !== null && recent[0] !== id) recent = [id].concat(recent.filter(x => x !== id)).slice(0, 60) }
    // ---------- sway, DriftWM ----------
    Process {
        id: told2
        running: wm.sway || wm.drift
        command: [Quickshell.env("HOME") + "/.local/bin/" + (wm.drift ? "rice-drift" : "rice-sway"), "watch"]
        stdout: SplitParser { onRead: function(line) { let j; try { j = JSON.parse(line) } catch (e) { return } wm.heard(j) } }
        onExited: again2.restart()
    }
    Timer { id: again2; interval: 1500; onTriggered: if (wm.sway || wm.drift) told2.running = true }
    property string wsWas: ""
    // sway: where the windows are that you see (UnderGlass.qml)
    property var boxes: []
    property string boxWas: ""
    function heard(j) {
        if (plain) {
            const l = j.win.filter(w => w.visible && !w.minimized && !w.fullscreen && w.w > 4).map(w => ({ o: w.output, x: w.x, y: w.y, w: w.w, h: w.h })), t = JSON.stringify(l)
            if (t !== boxWas) { boxWas = t; boxes = l }
        } else if (boxes.length) { boxes = []; boxWas = "" }
        if (j.fx !== undefined) fx = j.fx === true
        const s = JSON.stringify(j.ws)
        if (s !== wsWas) { wsWas = s; turned(j.ws); nWs = j.ws; gotWs = true; bump() }
        if (overview !== (j.over === true)) { overview = j.over === true; bump() }
        const m = {}
        let f = null
        for (const w of j.win) if (!w.minimized) { m[w.id] = w; if (w.is_focused) f = w.id }
        const k = JSON.stringify(j.win.map(w => [w.id, w.workspace_id, w.is_floating, w.fullscreen, w.minimized, w.is_focused]))
        if (f !== null && recent[0] !== f) { used(f); keep.restart() }
        if (k === mWas) {
            const n = f !== null ? m[f] : null, o = f !== null ? nWin[f] : null
            if (n && o && (n.title !== o.title || n.app_id !== o.app_id)) { o.title = n.title; o.app_id = n.app_id; titleTick++ }
            return
        }
        mWas = k
        nWin = m
        nFocusWin = f
        gotWin = true
        bump()
    }
    // (rice-taskview reads which window was used last)
    Timer { id: keep; interval: 250; onTriggered: recentFile.setText(JSON.stringify(wm.recent)) }
    FileView { id: recentFile; path: wm.sway || wm.drift ? Quickshell.env("HOME") + "/.cache/rice/recent.json" : ""; preload: false; printErrors: false }

    function mangoScreens(l) {
        const o = [], k = l.map(m => [m.name, m.active, m.active_tags, (m.tags || []).map(t => t.is_urgent)])
        const s = JSON.stringify(k)
        if (s === mSaid) return
        mSaid = s
        let over = false
        for (const m of l) {
            const act = m.active_tags || []
            if (m.active && act.length === 1 && act[0] === 0) over = true
            for (const t of m.tags || [])
                o.push({ id: m.name + ":" + t.index, idx: t.index, name: "", output: m.name, is_active: act.indexOf(t.index) >= 0,
                         is_focused: m.active === true && act.indexOf(t.index) >= 0, is_urgent: t.is_urgent === true })
        }
        overview = over
        // its overview is no workspace: the one you came from stays marked
        if (over && nWs.length > 0) { bump(); return }
        turned(o)
        nWs = o
        gotWs = true
        bump()
    }
    function mangoWindows(l) {
        const m = {}
        let f = null
        for (const c of l) {
            if (c.is_minimized || c.is_swallowedby) continue
            const t = (c.tags || []).filter(x => x > 0)
            m[c.id] = { id: c.id, title: c.title, app_id: c.appid, workspace_id: c.monitor + ":" + (t[0] || 0), also: t.slice(1).map(x => c.monitor + ":" + x),
                        is_focused: c.is_focused, is_floating: c.is_floating && !c.is_fullscreen }
            if (c.is_focused) f = c.id
        }
        const s = JSON.stringify(l.map(c => [c.id, c.monitor, c.tags, c.is_floating, c.is_fullscreen, c.is_minimized, c.is_focused]))
        used(f)
        if (s === mWas) {
            // only a title or a place: nobody else has to wake up
            const n = f !== null ? m[f] : null, o = f !== null ? nWin[f] : null
            if (n && o && (n.title !== o.title || n.app_id !== o.app_id)) { o.title = n.title; o.app_id = n.app_id; titleTick++ }
            return
        }
        mWas = s
        nWin = m
        nFocusWin = f
        gotWin = true
        bump()
    }

    function handle(ev) {
        if (ev.WorkspacesChanged) {
            // (the one where minimized windows wait is no workspace of yours: rice-win)
            const l = ev.WorkspacesChanged.workspaces.filter(w => w.name !== "minimized")
            turned(l)
            nWs = l
            gotWs = true
        } else if (ev.WorkspaceActivated) {
            const id = ev.WorkspaceActivated.id, foc = ev.WorkspaceActivated.focused
            const t = nWs.find(w => w.id === id)
            if (!t) return
            if (!t.is_active) turnAt = Date.now()
            nWs = nWs.map(w => {
                const c = Object.assign({}, w)
                if (w.output === t.output) c.is_active = w.id === id
                if (foc) c.is_focused = w.id === id
                return c
            })
        } else if (ev.WorkspaceActiveWindowChanged) {
            const e = ev.WorkspaceActiveWindowChanged
            nWs = nWs.map(w => w.id === e.workspace_id ? Object.assign({}, w, { active_window_id: e.active_window_id }) : w)
        } else if (ev.WindowsChanged) {
            const m = {}
            let f = null
            for (const w of ev.WindowsChanged.windows) { m[w.id] = w; if (w.is_focused) f = w.id }
            nWin = m
            nFocusWin = f
            gotWin = true
        } else if (ev.WindowOpenedOrChanged) {
            const w = ev.WindowOpenedOrChanged.window
            const old = nWin[w.id]
            // only the title changed (terminals and browsers do that all the time): no need to wake the whole bar
            if (old && old.workspace_id === w.workspace_id && old.is_focused === w.is_focused && old.is_floating === w.is_floating) {
                old.title = w.title; old.app_id = w.app_id
                if (w.is_focused) titleTick++
                return
            }
            const m = Object.assign({}, nWin)
            if (w.is_focused) for (const k in m) if (m[k].is_focused) m[k] = Object.assign({}, m[k], { is_focused: false })
            m[w.id] = w
            nWin = m
            if (w.is_focused) nFocusWin = w.id
        } else if (ev.WindowClosed) {
            const m = Object.assign({}, nWin)
            delete m[ev.WindowClosed.id]
            nWin = m
            if (nFocusWin === ev.WindowClosed.id) nFocusWin = null
        } else if (ev.WindowFocusChanged) {
            nFocusWin = ev.WindowFocusChanged.id
        } else if (ev.OverviewOpenedOrClosed) {
            overview = ev.OverviewOpenedOrClosed.is_open
        } else return
        // niri sends a few events for one switch (the workspace, its window, the focus): the bar and the island
        // look at them once, after the last one, instead of three times in a row
        if (!pending) { pending = true; Qt.callLater(wm.bump) }
    }
    // V9.2.9: tiled windows on the workspace that monitor shows (floating ones do not count, as on Hyprland), known as soon as
    // niri says it. known: both lists are here. turnAt: when a monitor last went to another workspace
    readonly property bool known: gotWs && gotWin
    property bool gotWs: false
    property bool gotWin: false
    property real turnAt: 0
    function busyOn(out, includeFloating) {
        const o = out || focusedOutput
        const a = nWs.find(w => w.is_active && (w.output === o || o === ""))
        if (!a) return false
        for (const k in nWin) if ((nWin[k].workspace_id === a.id || (nWin[k].also || []).indexOf(a.id) >= 0) && (includeFloating || !nWin[k].is_floating)) return true
        return false
    }
    // V9.5.0: are there windows on the workspace that this screen shows? (for a screen that is not the widgets')
    function taken(out) {
        if (told) return busyOn(out)
        const m = Hyprland.monitors.values.find(function(x) { return x.name === out })
        const ws = m ? m.activeWorkspace : null
        return !!(ws && ws.toplevels && ws.toplevels.values && ws.toplevels.values.length > 0)
    }
    function turned(next) {
        for (const w of next) if (w.is_active) { const old = nWs.find(x => x.id === w.id); if (!old || !old.is_active) { turnAt = Date.now(); return } }
    }
    property bool pending: false
    function bump() { pending = false; tick++ }

    // the monitor the user works on (niri: the one with the focused workspace)
    readonly property string focusedOutput: {
        tick
        const f = nWs.find(w => w.is_focused)
        return f ? (f.output || "") : ""
    }
    function wsOn(out) {
        const o = out || focusedOutput
        return nWs.filter(w => w.output === o).sort((a, b) => a.idx - b.idx)
    }

    // ---------- what the shell asks (the same on both) ----------
    // the number of the active workspace (niri: its place on the focused monitor, 1 = the top one; MangoWM: the tag)
    readonly property int focusedId: {
        if (told) {
            tick
            const f = nWs.find(w => w.is_focused) || nWs.find(w => w.is_active && w.output === focusedOutput)
            return f ? f.idx : 1
        }
        return Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    }
    function activeId(output) {
        if (!output) return focusedId
        if (told) {
            const workspace = nWs.find(w => w.is_active && w.output === output)
            return workspace ? workspace.idx : focusedId
        }
        const monitor = Hyprland.monitors.values.find(m => m.name === output)
        return monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : focusedId
    }
    // a workspace with windows on it
    function occupied(n, output) {
        if (told) {
            const w = wm.nWs.find(x => x.idx === n && (sway || x.output === (output || wm.focusedOutput)))
            return !!(w && wm.occupiedMap[w.id])
        }
        const l = Hyprland.workspaces.values
        for (let i = 0; i < l.length; i++) if (l[i].id === n && l[i].toplevels && l[i].toplevels.values.length > 0) return true
        return false
    }
    // the highest workspace number in use (at least `min`)
    function maxWs(min, output) {
        let m = min || 1
        if (told) {
            // niri always keeps one empty workspace at the end: it is not counted
            const l = sway ? nWs : wsOn(output || "")          // (sway: the numbers go over all screens, as on Hyprland)
            for (const w of l) if ((wm.occupiedMap[w.id] || w.is_active) && w.idx > m) m = w.idx
            return Math.min(m, 20)
        }
        const l = Hyprland.workspaces.values
        for (let i = 0; i < l.length; i++) if (l[i].id > m && l[i].id <= 20) m = l[i].id
        return m
    }
    // the focused window: its title and app
    readonly property var focusedWindow: {
        tick; titleTick
        if (told) {
            const w = nFocusWin !== null ? nWin[nFocusWin] : null
            return w ? { title: w.title || "", appId: w.app_id || "", floating: w.is_floating === true } : null
        }
        const t = Hyprland.activeToplevel
        return t ? { title: t.title || "", appId: t.lastIpcObject ? (t.lastIpcObject.class || "") : "", floating: false } : null
    }
    readonly property string activeTitle: focusedWindow ? focusedWindow.title : ""
    readonly property string activeApp: focusedWindow ? focusedWindow.appId : ""

    // go to a workspace: a number, or "e+1" / "e-1" for the next / previous one
    // Next / previous: at most one step every 0.22 s. A fast wheel (or a high-resolution one) sent a step for every
    // event, and on a slow computer the steps queued up and played out after you stopped: the workspaces flickered.
    property real lastGo: 0
    function goWs(n) {
        const s = String(n)
        if (s.indexOf("e") === 0) {
            const now = Date.now()
            if (now - lastGo < 220) return
            lastGo = now
        }
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/ws-go\" \"$1\"", "_", s])
    }
}
