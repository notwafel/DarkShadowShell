import Quickshell
import QtQuick
import "Looks.js" as Looks

// V9.1.7: Edit mode > Lock screen: the widgets on it. The editor asks this in place of the desktop (shell.qml), so frames, magnets,
// styles and the panel work the same; what you change goes to rice-lock (lock.json), not to the desktop.
QtObject {
    id: ld
    property var desk: null                     // shell.qml: the kinds of widgets and their families
    readonly property real sw: desk ? desk.sw : 1920
    readonly property real sh: desk ? desk.sh : 1080
    property var cfg: ({ clock: {}, widgets: {} })
    property var wins: ({})
    property bool ready: false
    signal touched()                            // something was changed and saved
    // what the panel asks a desktop for (the lock screen has no dock)
    readonly property var dockRef: null
    readonly property var iconCfg: ({})
    property string editSec: ""
    // (no terminal, no switches, no apps: nothing that runs or changes something stands on a locked screen)
    readonly property var allWidgets: desk ? desk.allWidgets.filter(function(w) { return w.id !== "clock" && !w.term && (!w.acts || w.own === true) }) : []
    readonly property var catalog: desk ? desk.catalog.filter(function(w) { return w.id !== "clock" && !w.term && (!w.acts || w.own === true) }) : []
    readonly property var families: desk ? desk.families : ({})
    function famOf(id) { return desk.famOf(id) }
    function infoOf(id) { return desk.infoOf(id) }
    function reg(id, w) { const n = Object.assign({}, wins); n[id] = w; wins = n }
    function unreg(id) { if (!wins[id]) return; const n = Object.assign({}, wins); delete n[id]; wins = n }
    function wc(id) { return cfg.widgets[id] || ({}) }
    function on(id) { return wc(id).enabled === true }
    function memberOn(k) { const l = families[k] || []; for (let i = 0; i < l.length; i++) if (on(l[i][1])) return l[i][1]; return "" }
    function enabledOf(id) { return families[id] ? memberOn(id) !== "" : on(id) }
    function styleOf(id) {
        const f = famOf(id)
        if (f !== "") {
            const mid = families[id] ? memberOn(id) : id
            return desk.famStyle(f, mid, wc(mid).style)
        }
        return wc(id).style || ({ visualizer: "rounded", date: "flower", words: "left", count: "auto", photo: "auto" })[id] || desk.firstStyle(id)
    }
    function optOf(id, key, dflt) { return wc(id)[key] ? wc(id)[key] : dflt }

    // ---------- from and to rice-lock ----------
    // base: the screen they were placed on; on another one they keep their place in it
    function load(j) {
        const w = {}, b = j.wbase || [0, 0], kx = b[0] > 0 ? sw / b[0] : 1, ky = b[1] > 0 ? sh / b[1] : 1
        for (const k in (j.widgets || {})) {
            const o = Object.assign({}, j.widgets[k])
            if (o.x !== undefined) o.x = Math.round(o.x * kx)
            if (o.y !== undefined) o.y = Math.round(o.y * ky)
            w[k] = o
        }
        cfg = { clock: {}, widgets: w }; ready = true
    }
    function text() { return JSON.stringify({ base: [Math.round(sw), Math.round(sh)], widgets: cfg.widgets }) }
    property Timer saveT: Timer { interval: 220; onTriggered: ld.send() }
    function send() { saveT.stop(); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-lock", "widgets", text()]); touched() }
    function flush() { if (saveT.running) send() }
    function put(c) { cfg = c; if (ready) saveT.restart() }
    function patch(id, o) { const c = JSON.parse(JSON.stringify(cfg)); c.widgets[id] = Object.assign(c.widgets[id] || {}, o); put(c) }

    // ---------- what the editor does ----------
    function saveGeom(id) {
        const w = wins[id]
        if (!w) return
        patch(id, w.free ? { x: Math.round(w.px), y: Math.round(w.py), w: Math.round(w.fw), h: Math.round(w.fh) }
                         : { x: Math.round(w.px), y: Math.round(w.py), scale: Math.round(w.sc * 1000) / 1000 })
    }
    function wset(id, key, val) {
        const o = {}
        o[key] = val === "on" ? true : val === "off" ? false : (key === "opacity" || key === "bg" ? Number(val) : val)
        patch(id, o)
    }
    // (what a widget of your own is made of belongs to the widget: the desktop has it)
    function setOpt(id, key, v) { if (key === "make") desk.setOpt(id, key, v); const o = {}; o[key] = v; patch(id, o) }
    function setStyle(id, v) {
        const f = famOf(id)
        if (f === "") { patch(id, { style: v }); return id }
        const to = families[f].filter(function(x) { return x[0] === v })[0]
        if (!to) return id
        const cur = families[id] ? memberOn(id) : id
        if (to[1] !== cur) {
            const c = JSON.parse(JSON.stringify(cfg)), was = cur !== "" ? wins[cur] : null
            if (cur !== "") c.widgets[cur].enabled = false
            c.widgets[to[1]] = Object.assign(c.widgets[to[1]] || {}, { enabled: true }, was ? { x: Math.round(was.px), y: Math.round(was.py) } : {})
            put(c)
        }
        if (desk.many(f, to[1])) patch(to[1], { style: v })
        return to[1]
    }
    // one that is new stands where it does on the desktop, else in the middle
    function addWidget(id, raw) {
        if (!raw && families[id]) { if (memberOn(id) === "") addWidget(desk.memberOn(id) || families[id][0][1], true); return }
        const o = { enabled: true }, had = wc(id), d = desk.wc(id), dw = desk.wins[id]
        if (had.x === undefined && desk.on(id)) {
            for (const k of ["x", "y", "scale", "w", "h", "style", "color", "bg", "opacity", "flip", "edge", "bars", "shape", "gap", "gain", "mirror", "turn"]) if (d[k] !== undefined) o[k] = d[k]
            if (o.x === undefined && dw) { o.x = Math.round(dw.px); o.y = Math.round(dw.py) }
        }
        for (const k of ["make", "photo", "cities", "day", "title"]) if (d[k] !== undefined && had[k] === undefined) o[k] = d[k]
        patch(id, o)
    }
    function removeWidget(id) {
        const c = JSON.parse(JSON.stringify(cfg))
        for (const m of (families[id] ? families[id].map(function(x) { return x[1] }) : [id])) if (c.widgets[m]) c.widgets[m].enabled = false
        put(c)
    }
    function resetWidget(id) { const c = JSON.parse(JSON.stringify(cfg)); c.widgets[id] = { enabled: true }; put(c) }
    // the same widgets as on the desktop, in the same places
    function fromDesk() {
        const c = { clock: {}, widgets: {} }
        for (const w of allWidgets) {
            if (!desk.on(w.id)) continue
            const o = Object.assign({}, desk.wc(w.id)), dw = desk.wins[w.id]
            if (o.x === undefined && dw) { o.x = Math.round(dw.px); o.y = Math.round(dw.py) }
            c.widgets[w.id] = o
        }
        put(c)
    }
    // undo and redo (EditorWindow.qml)
    function ds(a) { }
}
