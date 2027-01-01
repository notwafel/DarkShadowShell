import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// V9.3.1 Christmas: snow that falls on your windows and widgets, gathers there, and is swept off with the mouse (Fest.onWins, Fest.onWids;
// Settings > Appearance > Christmas). A window that you drag away, close or resize loses its snow: it falls down.
// One clear window over everything, which lets every click through except where snow lies: that strip is above the edge of the window, so
// nothing you want to press is under it. rice-snow says where the windows are. Each surface has a height for every few pixels; a flake
// that lands adds to it, and its picture is only drawn again when that changed. All of it rests in full screen and in gaming mode.
PanelWindow {
    id: sp
    property var bar: null
    property var dock: null
    property var wins: ({})                       // the widgets (shell.qml)
    property bool editing: false
    readonly property int step: 6                 // pixels per height
    readonly property bool thick: Fest.snow === "full"
    readonly property real most: thick ? 26 : 15  // how high it gets
    property bool full: false                     // a window covers the whole screen
    property string ws: ""
    property var geo: []                          // the windows: [id, x, y, w, h, layer]
    property var piles: ({})                      // id -> { id, x, y, w, k, r, h: heights, n, on, wid }
    property bool blind: false                    // (niri: there are windows whose place is not known)
    property bool settled: true                   // false while a workspace slides in
    readonly property bool go: visible && !full && !Fest.calm && !editing
    screen: Mon.screen
    visible: (Fest.onWins || Fest.onWids) && !Look.flat && !Fest.calm && !editing && !Look.locked
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "rice-snow"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    onVisibleChanged: if (!visible) { piles = {}; geo = []; reach.set([]); shown.model = 0; for (let i = 0; i < flakes.count; i++) sp.rest(i) }
    Connections {
        target: Fest
        function onOnWinsChanged() { sp.take({ ws: sp.ws, full: sp.full, blind: sp.blind, wins: sp.geo }) }
        function onOnWidsChanged() {
            if (Fest.onWids) return
            for (const k in sp.piles) if (sp.piles[k].wid) delete sp.piles[k]
            for (let i = 0; i < sp.count; i++) if (sp.aim[i] && sp.aim[i].wid) sp.rest(i)
            sp.list()
            reach.look()
        }
    }
    onBlindChanged: { cards(); list() }
    onFullChanged: if (full) reach.set([])
    // from "A lot" to "A little" and back: what lies there fits the new height
    onMostChanged: { for (const k in piles) { const p = piles[k]; for (let i = 0; i < p.n; i++) p.h[i] = Math.min(p.h[i], limit(p, i)) } list() }

    // ---------- where the windows are ----------
    readonly property var room: [bar && bar.on && bar.atBottom ? bar.exclusiveZone : 0, 0, 0]
    Process {
        id: whereP
        running: sp.visible
        command: ["bash", "-c", "exec \"$HOME/.local/bin/rice-snow\" \"$@\"", "_", sp.screen ? sp.screen.name : "", String(sp.dockRoom + sp.room[0]), String(sp.sideL), String(sp.sideR)]
        stdout: SplitParser { onRead: function(l) { let j; try { j = JSON.parse(l) } catch (e) { return } sp.take(j) } }
        onRunningChanged: if (!running) sp.take({ ws: sp.ws, full: false, wins: [] })
    }
    readonly property real dockRoom: dock && dock.on && dock.reserve && dock.edge === "bottom" ? dock.thick + 10 : 0
    readonly property real sideL: bar && bar.ghostOnly && bar.bc.position === "left" ? sideW : 0
    readonly property real sideR: bar && bar.ghostOnly && bar.bc.position === "right" ? sideW : 0
    readonly property real sideW: bar ? (bar.bc.height ? bar.bc.height + 4 : 42) + (["flow", "notch", "flat"].indexOf(bar.bc.style) >= 0 ? 0 : 16) : 0
    function take(j) {
        const turned = ws !== "" && j.ws !== ws
        full = j.full === true; blind = j.blind === true
        if (turned) {
            // another workspace: its windows slide in, the snow is there again when they stand
            settled = false; settleT.restart()
            for (const k in piles) if (!piles[k].wid && piles[k].on) piles[k].on = false
        }
        ws = j.ws
        const had = {}
        for (const g of geo) had[g[0]] = g
        const now = {}
        for (const g of j.wins) {
            if (!Fest.onWins) continue
            now[g[0]] = true
            const p = piles[g[0]]
            if (p) {
                if (Math.abs(p.x - g[1]) > 3 || Math.abs(p.y - g[2]) > 3 || Math.abs(p.w - g[3]) > 3) { shed(p, turned); place(p, g[1], g[2], g[3], g[5]) }
                p.k = g[5]; p.on = true
            } else { const q = { id: g[0], wid: false, r: 10, on: true }; place(q, g[1], g[2], g[3], g[5]); piles[g[0]] = q }
        }
        for (const k in piles) {
            const p = piles[k]
            if (p.wid || now[k]) continue
            // gone while its workspace stayed: closed (or moved away), and what lay on it falls
            if (!turned && had[k]) { shed(p, !Fest.onWins); delete piles[k] } else p.on = false
        }
        geo = j.wins
        for (const k in piles) piles[k].dirty = true
        list()
    }
    Timer { id: settleT; interval: 430; onTriggered: { sp.settled = true; sp.list() } }
    function place(p, x, y, w, k) {
        p.x = x; p.y = y; p.w = w; p.k = k; p.n = Math.max(2, Math.floor(w / step)); p.h = new Array(p.n).fill(0); p.dirty = true; p.sum = 0; p.wait = Date.now() + 700
    }

    // ---------- the widgets ----------
    // cards only: a clock or words on the wallpaper have no edge that snow could lie on
    readonly property bool desk: Fest.onWids && Desk.shown && Desk.t >= Desk.total - 1
    onDeskChanged: { cards(); list() }
    Timer { interval: 1200; repeat: true; running: sp.go && sp.desk; onTriggered: { sp.cards(); sp.list() } }
    function cards() {
        const now = {}
        if (desk && !blind) for (const k in wins) {
            const w = wins[k]
            if (!w || w.screen !== sp.screen || w.passive || !w.visible || ["clock", "words", "visualizer", "date"].indexOf(k) >= 0 || !w.blurCards) continue
            for (let i = 0; i < w.blurCards.length && i < 4; i++) {
                const c = w.blurCards[i]
                if (!c || !c.visible || c.color.a < 0.05 || c.width < 90 || c.blurRadius !== undefined && k !== "datepill") continue
                const a = c.mapToItem(null, 0, 0), b = c.mapToItem(null, c.width, c.height)
                const id = "w:" + k + i, x = Math.round(w.mx + a.x), y = Math.round(w.my + a.y), wd = Math.round(b.x - a.x)
                now[id] = true
                const p = piles[id]
                if (!p) { const q = { id: id, wid: true, on: true }; place(q, x, y, wd, -1); q.r = c.radius; piles[id] = q }
                else { if (Math.abs(p.x - x) > 2 || Math.abs(p.y - y) > 2 || Math.abs(p.w - wd) > 2) { shed(p, false); place(p, x, y, wd, -1) } p.r = c.radius; p.on = true }
            }
        }
        for (const k in piles) if (piles[k].wid && !now[k]) piles[k].on = false
    }

    // ---------- what is drawn ----------
    property var seen: []                         // the piles that are on the screen now
    function list() {
        seen = Object.keys(piles).map(k => piles[k]).filter(p => p.on && (p.wid ? desk && !blind : Fest.onWins && settled))
        if (shown.model !== seen.length) shown.model = seen.length
        for (let i = 0; i < shown.count; i++) { const it = shown.itemAt(i); if (it) it.fit(seen[i]) }
        reachT.restart()
    }
    Repeater {
        id: shown
        model: 0
        delegate: Canvas {
            id: cv
            required property int index
            property var p: null
            readonly property int pad: 12
            opacity: sp.full ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 220 } }
            function fit(q) { const changed = p !== q; p = q; if (!q) return; x = q.x - pad; y = q.y - sp.most - 8; width = q.w + 2 * pad; height = sp.most + 8 + 14; if (changed || q.dirty) { q.dirty = false; requestPaint() } }
            Component.onCompleted: fit(sp.seen[index])
            onPaint: {
                const c = getContext("2d"); c.reset()
                if (!p) return
                const s = sp.step, base = sp.most + 8, h = p.h, n = p.n, x0 = pad + (p.w - n * s) / 2
                const g = c.createLinearGradient(0, base - sp.most, 0, base + 8)
                g.addColorStop(0, "#ffffff"); g.addColorStop(0.62, "#f4f8ff"); g.addColorStop(1, "#c2d6f1")
                c.fillStyle = g
                // every heap on its own: along its top, and back along the soft drops that hang over the edge
                let i = 0
                while (i < n) {
                    if (h[i] < 0.7) { i++; continue }
                    let e = i; while (e + 1 < n && h[e + 1] >= 0.7) e++
                    const X = j => x0 + (j + 0.5) * s, a = X(i) - s * 0.9, b = X(e) + s * 0.9
                    c.beginPath(); c.moveTo(a, base + 1)
                    let px = a, py = base + 1
                    for (let j = i; j <= e; j++) { const qx = X(j), qy = base - h[j]; c.quadraticCurveTo(px, py, (px + qx) / 2, (py + qy) / 2); px = qx; py = qy }
                    c.quadraticCurveTo(px, py, b, base + 1)
                    const drip = j => { const k = Math.max(0, Math.min(1, (h[Math.max(i, Math.min(e, j))] - 2) / 9)); return 1.5 + k * (2.4 + 3.4 * Math.abs(Math.sin(j * 0.61 + p.x * 0.013)) * Math.abs(Math.sin(j * 0.23 + 1.3))) }
                    px = b; py = base + 1
                    for (let j = e; j >= i; j--) { const qx = X(j), qy = base + drip(j); c.quadraticCurveTo(px, py, (px + qx) / 2, (py + qy) / 2); px = qx; py = qy }
                    c.quadraticCurveTo(px, py, a, base + 1); c.closePath(); c.fill()
                    i = e + 1
                }
                // windows that lie over it hide it
                for (const w of sp.geo) if (w[5] > p.k) { const wx = w[1] - x, wy = w[2] - y; if (wx < width && wx + w[3] > 0 && wy < height && wy + w[4] > 0) c.clearRect(wx, wy, w[3], w[4]) }
            }
        }
    }

    // ---------- the flakes ----------
    // state in plain lists (x, y, speed, kind); the dots on the screen only follow
    // V9.3.3: "A lot" is a lot: more flakes that fall faster and lay more, so an edge is white in seconds
    readonly property int count: thick ? 280 : 110
    property var fx: new Array(count).fill(0)
    property var fy: new Array(count).fill(-1)
    property var fvx: new Array(count).fill(0)
    property var fvy: new Array(count).fill(0)
    property var kind: new Array(count).fill(0)     // 0: rests, 1: falls and lands, 2: falls off, down to the ground
    Repeater {
        id: flakes
        model: sp.count
        delegate: Rectangle { required property int index; readonly property real d: 2.6 + (index * 7 % 11) * 0.34; width: d; height: d; radius: d / 2; color: "white"; antialiasing: true; visible: false }
    }
    function rest(i) { kind[i] = 0; aim[i] = null; const it = flakes.itemAt(i); if (it) it.visible = false }
    property int slot: 0
    property var aim: new Array(count).fill(null)
    function start(k, x, y, vx, vy, to) {
        for (let q = 0; q < count; q++) {
            slot = (slot + 1) % count
            // what is swept off or falls down takes the place of a flake that is still on its way
            if (kind[slot] === 0 || k === 2 && q > 40 && kind[slot] === 1) { const i = slot; const it = flakes.itemAt(i); if (!it) continue; kind[i] = k; aim[i] = to || null; fx[i] = x; fy[i] = y; fvx[i] = vx; fvy[i] = vy; it.x = x; it.y = y; it.opacity = 0.95; it.scale = k === 2 ? 1 + Math.random() * 1.5 : 1; it.visible = !(to && to.wid); if (hidden(x, y, to)) it.opacity = 0; return }
        }
    }
    // all of it lets go and falls
    function shed(p, quiet) {
        let v = 0
        for (let i = 0; i < p.n; i++) v += p.h[i]
        if (!p.wid && v > 3 && !quiet && p.on && go) {
            const many = Math.min(thick ? 110 : 60, Math.ceil(v / 7))
            for (let q = 0; q < many; q++) {
                const i = Math.floor((q + Math.random()) / many * p.n)
                if (p.h[Math.min(p.n - 1, i)] > 0.7) start(2, p.x + (i + 0.5) * step, p.y - p.h[Math.min(p.n - 1, i)] * Math.random(), (Math.random() - 0.5) * 50, -20 + Math.random() * 60)
            }
        }
        for (let i = 0; i < p.n; i++) p.h[i] = 0
        p.sum = 0; p.dirty = true
    }
    // how high it may lie there: less toward the round corners of the window
    function limit(p, i) {
        const d = Math.min(i, p.n - 1 - i) * step - (p.r || 0) * 0.45
        return d <= 0 ? 0 : most * Math.min(1, Math.sqrt(d / 60)) * (0.82 + 0.18 * Math.sin(i * 0.37 + p.w))
    }
    // is another window over this place of its edge
    function under(p, x) { for (const w of geo) if (w[5] > p.k && x > w[1] - 2 && x < w[1] + w[3] + 2 && p.y > w[2] - 4 && p.y < w[2] + w[4]) return true; return false }
    // one of the edges, a wide one more often
    function pick() { let all = 0; for (const p of seen) all += p.w; let r = Math.random() * all; for (const p of seen) { r -= p.w; if (r <= 0) return p } return seen[0] || null }
    function land(x, y0, y1, to) {
        let best = null
        for (const p of to ? [to] : seen) {
            if (!p.on || (p.wid && (!desk || blind))) continue
            if (x < p.x || x >= p.x + p.w || Date.now() < p.wait) continue
            const i = Math.min(p.n - 1, Math.floor((x - p.x) / step)), lie = p.y - p.h[i]
            if (y1 >= lie && y0 <= p.y + 5 && (!best || lie < best[2]) && !under(p, x)) best = [p, i, lie]
        }
        return best
    }
    function pile(p, i) {
        const add = thick ? 2.4 : 1.15
        for (let d = -3; d <= 3; d++) { const j = i + d; if (j < 0 || j >= p.n) continue; const m = limit(p, j); if (p.h[j] < m) p.h[j] = Math.min(m, p.h[j] + add * Math.exp(-d * d / 3.2)) }
        // no steep walls: it slides a little to both sides
        for (let j = Math.max(1, i - 5); j <= Math.min(p.n - 2, i + 5); j++) { const a = (p.h[j - 1] + p.h[j + 1]) / 2; if (p.h[j] - a > 2.2) { const m = (p.h[j] - a) * 0.4; p.h[j] -= m; p.h[j - 1] += m / 2; p.h[j + 1] += m / 2 } }
        p.dirty = true
    }
    property real due: 0
    property real last: 0
    property int tick: 0
    Timer {
        interval: Fest.beat; repeat: true; running: sp.go && (sp.seen.length > 0 || sp.busy > 0)
        onTriggered: sp.move()
    }
    property int busy: 0
    function move() {
        const t = Date.now(), dt = Math.min(0.08, last > 0 ? (t - last) / 1000 : 0.033); last = t; tick++
        if (seen.length > 0) {
            due += dt * (thick ? 100 : 16)
            while (due >= 1) {
                due -= 1
                // most of them are meant for one edge and pass in front of whatever lies behind it (a window that floats over another gets
                // its snow too); the others just fall
                const p = !Fest.onWins || blind || Math.random() < 0.72 ? pick() : null
                const y = (bar && bar.on && !bar.atBottom ? bar.barH + bar.gap : 0) - 4, x = p ? p.x + Math.random() * p.w : Math.random() * width
                if (p && under(p, x) || !p && blind) continue
                // (not over windows nobody knows the place of: there it begins just above the edge)
                start(1, x, p && (blind || p.wid) ? Math.max(y, p.y - most - 40) : y, 0, thick ? 150 + Math.random() * 150 : 70 + Math.random() * 70, p)
            }
        }
        let alive = 0
        for (let i = 0; i < count; i++) {
            const k = kind[i]
            if (k === 0) continue
            alive++
            const y0 = fy[i]
            if (k === 2) { fvy[i] += 620 * dt; fvx[i] *= 0.985; fx[i] += fvx[i] * dt } else fx[i] += Math.sin(t / 700 + i) * 14 * dt
            fy[i] += fvy[i] * dt
            if (fy[i] > height + 8 || fx[i] < -10 || fx[i] > width + 10) { rest(i); continue }
            if (k === 1) {
                const l = land(fx[i], y0, fy[i], aim[i])
                if (l) { pile(l[0], l[1]); rest(i); continue }
            }
            if (aim[i] && aim[i].wid) continue
            const it = flakes.itemAt(i); if (!it) continue; it.x = fx[i]; it.y = fy[i]
            if (hidden(fx[i], fy[i], aim[i])) it.opacity = 0
            else if (k === 2) it.opacity = Math.max(0, Math.min(0.95, (height - fy[i]) / 160))
            else it.opacity = 0.9
        }
        busy = alive
        // Keep flakes moving while the menu animates, and defer rebuilding the piles.
        if (Look.calm) return
        // a picture that changed is drawn again, a few times a second
        if (tick % 4 === 0) for (let i = 0; i < shown.count; i++) { const it = shown.itemAt(i); if (it && it.p && it.p.dirty) { it.p.dirty = false; it.requestPaint() } }
        if (tick % 14 === 0) reach.look()
    }
    // falling flakes go behind the windows, but for the one they are meant for
    function hidden(x, y, to) { for (const w of geo) if ((!to || w[5] >= to.k) && x > w[1] && x < w[1] + w[3] && y > w[2] + 2 && y < w[2] + w[4]) return true; return false }

    // ---------- the mouse ----------
    // only where snow lies does this window get the pointer; everywhere else it goes through
    mask: Region { id: reach
        property string sig: ""
        function set(l) {
            const s = l.join(";"); if (s === sig) return
            sig = s
            for (let i = 0; i < pool.count; i++) { const r = pool.objectAt(i), a = l[i]; r.x = a ? a[0] : 0; r.y = a ? a[1] : 0; r.width = a ? a[2] : 0; r.height = a ? a[3] : 0 }
        }
        function look() {
            const l = []
            if (!sp.full) for (const p of sp.seen) {
                let i = 0
                while (i < p.n && l.length < 24) {
                    if (p.h[i] < 1.6) { i++; continue }
                    let e = i, gap = 0, top = 0
                    for (let j = i; j < p.n && gap < 5; j++) { if (p.h[j] >= 1.6) { e = j; gap = 0; top = Math.max(top, p.h[j]) } else gap++ }
                    // rounded: a strip that changes with every flake would be told to the compositor all the time
                    const a = Math.floor(i / 4) * 4, b = Math.ceil((e + 1) / 4) * 4, hh = Math.ceil(top / 5) * 5 + 3
                    l.push([Math.round(p.x + a * sp.step), Math.round(p.y - hh), (b - a) * sp.step, hh + 1])
                    i = e + 1
                }
            }
            set(l)
        }
    }
    Instantiator { id: pool; model: 24; delegate: Region { }
        onObjectAdded: function(i, o) { const l = []; for (let k = 0; k < count; k++) if (objectAt(k)) l.push(objectAt(k)); reach.regions = l } }
    Timer { id: reachT; interval: 60; onTriggered: reach.look() }
    MouseArea {
        anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton
        property real lx: -1
        property real lt: 0
        onPositionChanged: function(m) {
            const t = Date.now(), from = t - lt < 220 && lx >= 0 && Math.abs(m.x - lx) < 700 ? lx : m.x
            sp.sweep(from, m.x, m.y, Math.max(8, t - lt)); lx = m.x; lt = t
        }
    }
    function sweep(a, b, y, ms) {
        const dir = b === a ? 0 : (b > a ? 1 : -1), quick = Math.min(1, Math.abs(b - a) / ms / 1.6)
        const lo = Math.min(a, b) - 13, hi = Math.max(a, b) + 13
        for (const p of seen) {
            if (Math.abs(y - (p.y - 6)) > most + 12 || hi < p.x || lo > p.x + p.w) continue
            let off = 0
            for (let i = Math.max(0, Math.floor((lo - p.x) / step)); i <= Math.min(p.n - 1, Math.floor((hi - p.x) / step)); i++) {
                if (p.h[i] < 0.6) continue
                off += p.h[i]
                if (Math.random() < 0.55) start(2, p.x + (i + 0.5) * step, p.y - p.h[i] * Math.random(), dir * (40 + 230 * quick * Math.random()) + (Math.random() - 0.5) * 40, -30 - 150 * quick * Math.random())
                p.h[i] = 0
            }
            if (off > 0) { p.dirty = true; reachT.restart() }
        }
    }
}
