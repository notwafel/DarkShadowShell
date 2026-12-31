// V9.2.1: every window keeps a sheet for small pictures as big as the screen (32 MB on a 4K one), nearly empty: 2 MB do
//@ pragma Env QSG_ATLAS_WIDTH=1024
//@ pragma Env QSG_ATLAS_HEIGHT=512
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.UPower
import QtQuick
import "Looks.js" as Looks

ShellRoot {
    id: root
    property var cfg: ({ widgets: {}, clock: {}, dock: {}, lock: {} })
    property string cfgText: ""
    property string wallpaper: ""
    property bool locked: false
    readonly property string home: Quickshell.env("HOME")
    // the screen the shell lives on (Settings > System > Screen > Main screen)
    // the widgets' screen (Settings > Monitors > Widgets on: the main one unless you chose another)
    readonly property var scr: Mon.widgetScreen
    property var editOutput: null
    readonly property var editScreen: editOutput && Mon.has(editOutput) ? editOutput : scr
    function widgetScreen(id) {
        const name = (id === "clock" ? (cfg.clock || {}) : wc(id)).output
        return (name ? Quickshell.screens.find(screen => screen.name === name) : null) || scr
    }
    function editingWidget(id) { return editing && widgetScreen(id) === editScreen }
    readonly property int sw: scr ? scr.width : 1920
    readonly property int sh: scr ? scr.height : 1080
    readonly property string placement: cfg.clock && cfg.clock.placement ? cfg.clock.placement : "draggable"

    function wc(id) { return cfg.widgets && cfg.widgets[id] ? cfg.widgets[id] : ({}) }
    function on(id) { return wc(id).enabled === true }
    function savePos(id, x, y) {
        Quickshell.execDetached([home + "/.local/bin/desktop-set", "pos", id, String(x), String(y)])
    }

    // ---------------- widget editor ----------------
    readonly property bool editing: cfg.editing === true
    // every widget there is (one frame each in Edit mode); free = free width and height instead of scaling
    readonly property var ownWidgets: [
        { id: "visualizer", name: "Visualizer", icon: "\udb85\udc7d", free: true,
          styles: [["rounded", "Rounded"], ["bars", "Bars"], ["pills", "Pills"], ["blocks", "Blocks"], ["peaks", "Peaks"], ["echo", "Echo"], ["liquid", "Liquid"], ["hills", "Hills"], ["stems", "Stems"], ["steps", "Steps"]],
          optKey: "color", opts: [["accent", "Theme color"], ["gradient", "Gradient"], ["rainbow", "Rainbow"], ["mono", "White / black"]], optDefault: "accent" },
        { id: "clock", name: "Clock", icon: "\uf017", styles: [["pen", "Line"], ["bubble", "Bubble"], ["glass", "Glass"], ["fine", "Hair"], ["rail", "Rail"], ["beads", "Beads"], ["expressive", "Expressive"], ["stacked", "Stacked"], ["shape", "Shape"], ["analog", "Analog"]],
          optKey: "font", opts: [["default", "Font: Default"], ["bebas", "Bebas Neue"], ["orbitron", "Orbitron"], ["outfit", "Outfit"],
                                 ["grotesk", "Space Grotesk"], ["unbounded", "Unbounded"], ["shoulders", "Big Shoulders"]], optDefault: "default" },
        { id: "media", name: "Music", icon: "\uf001", card: true },
        { id: "resources", name: "CPU & RAM", icon: "\uf2db", card: true },
        { id: "battery", name: "Battery", icon: "\uf240", card: true },
        { id: "focus", name: "Focus", icon: "\uf017", card: true },
        { id: "sky", name: "Weather", icon: "\uf0c2", card: true },
        { id: "player", name: "Player", icon: "\uf144", card: true },
        { id: "storage", name: "Storage", icon: "\uf0a0", card: true },
        { id: "trio", name: "CPU · GPU · RAM", icon: "\uf2db", card: true },
        { id: "forecast", name: "Forecast", icon: "\uf0c2", card: true },
        { id: "music", name: "Music card", icon: "\uf001", card: true },
        { id: "datepill", name: "Date & time", icon: "\uf017", card: true },
        { id: "week", name: "Week", icon: "\uf073", card: true },
        { id: "month", name: "Month", icon: "\uf073", card: true },
        { id: "count", name: "Countdown", icon: "\uf252", card: true, styles: [["auto", "Your shape"], ["flower", "Flower"], ["cookie", "Cookie"], ["clover", "Clover"], ["sun", "Sun"], ["square", "Square"], ["circle", "Circle"], ["heart", "Heart"], ["softburst", "Burst"], ["gem", "Gem"], ["puffy", "Puffy"], ["arch", "Arch"], ["verysunny", "Big sun"], ["pixelcircle", "Pixels"]] },
        { id: "photo", name: "Photo", icon: "\uf03e", card: true, styles: [["auto", "Your shape"], ["whole", "Whole picture"], ["flower", "Flower"], ["cookie", "Cookie"], ["clover", "Clover"], ["sun", "Sun"], ["square", "Square"], ["circle", "Circle"], ["heart", "Heart"], ["softburst", "Burst"], ["gem", "Gem"], ["puffy", "Puffy"], ["arch", "Arch"], ["verysunny", "Big sun"], ["pixelcircle", "Pixels"]] },
        { id: "world", name: "World clock", icon: "\uf0ac", card: true },
        { id: "net", name: "Internet", icon: "\uf1eb", card: true },
        { id: "words", name: "Big words", icon: "\uf001", styles: [["left", "Left"], ["middle", "Middle"]] },
        { id: "solar", name: "Solar system", icon: "\uf185", card: true },
        { id: "cradle", name: "Newton's cradle", icon: "\uf0ec", card: true },
        { id: "term", name: "Terminal", icon: "\uf120", card: true, free: true, term: true },
        { id: "term2", name: "Terminal 2", icon: "\uf120", card: true, free: true, term: true },
        { id: "term3", name: "Terminal 3", icon: "\uf120", card: true, free: true, term: true },
        { id: "date", name: "Date", icon: "\uf073", card: true,
          styles: [["flower", "Flower"], ["cookie", "Cookie"], ["clover", "Clover"], ["sun", "Sun"], ["square", "Square"], ["circle", "Circle"], ["heart", "Heart"], ["softburst", "Burst"], ["gem", "Gem"], ["puffy", "Puffy"], ["arch", "Arch"], ["verysunny", "Big sun"], ["pixelcircle", "Pixels"]] }
    ]
    // V10: with the looks that came then, and the new widgets (Looks.js). acts: it runs or changes something (not on the lock screen)
    readonly property var allWidgets: ownWidgets.map(function(w) {
        const m = Looks.more(w.id)
        return m.length ? Object.assign({}, w, { styles: (w.styles || [["card", w.id === "week" ? "Pills" : "Card"]]).concat(m) }) : w
    }).concat(Looks.NEW.map(function(w) { return { id: w.id, name: w.name, icon: w.icon, card: true, styles: w.looks, acts: ["dials", "switches", "apps"].indexOf(w.id) >= 0 } }))
    // V4.93: widgets that were nearly the same are one widget with styles now (its style is which of them shows):
    // [style, widget, name]. A widget of a family that was on stays on; changing the style swaps it in place.
    readonly property var families: ({
        media: [["card", "media", "Card"], ["big", "music", "Big card"], ["player", "player", "Player"]].concat(famMore("media", "media")),
        weather: [["sky", "sky", "Now"], ["forecast", "forecast", "Forecast"]].concat(famMore("sky", "sky")),
        resources: [["bars", "resources", "Bars"], ["rings", "trio", "Rings"]].concat(famMore("resources", "resources")),
        date: [["flower", "date", "Flower"], ["cookie", "date", "Cookie"], ["clover", "date", "Clover"], ["sun", "date", "Sun"], ["square", "date", "Square"],
               ["circle", "date", "Circle"], ["heart", "date", "Heart"], ["softburst", "date", "Burst"], ["gem", "date", "Gem"], ["puffy", "date", "Puffy"], ["arch", "date", "Arch"], ["verysunny", "date", "Big sun"], ["pixelcircle", "date", "Pixels"], ["pill", "datepill", "Pill"]].concat(famMore("date", "date"))
    })
    function famMore(id, wid) { return Looks.more(id).map(function(l) { return [l[0], wid, l[1]] }) }
    // a widget of a family that has several looks of its own: which one it is in
    function many(f, wid) { return families[f].filter(function(x) { return x[1] === wid }).length > 1 }
    function famStyle(f, wid, sty) { const l = families[f].filter(function(x) { return x[1] === wid }); if (!l.length) return families[f][0][0]; return (l.filter(function(x) { return x[0] === sty })[0] || l[0])[0] }
    function firstStyle(id) { const n = Looks.first(id); if (n !== "") return n; const w = rawInfo(id); return w && w.styles && Looks.more(id).length ? w.styles[0][0] : "" }
    // drawn by WidgetLook.qml (one of the looks of V10, or a new widget), else by a widget of its own below
    function fresh(id) { return id !== "clock" && Looks.has(id, wc(id).style || "") }
    function plain(id) { return on(id) && !fresh(id) }
    function famOf(id) { for (const k in families) for (let i = 0; i < families[k].length; i++) if (families[k][i][1] === id || k === id) return k; return "" }
    function rawInfo(id) { for (let i = 0; i < allWidgets.length; i++) if (allWidgets[i].id === id) return allWidgets[i]; return null }
    function famEntry(k, name, icon) { return { id: k, name: name, icon: icon, card: true, styles: families[k].map(function(f) { return [f[0], f[2]] }) } }
    // what the editor's list offers (a family is one entry)
    readonly property var catalog: [rawInfo("visualizer"), rawInfo("clock"), famEntry("media", "Music", "\uf001"),
        famEntry("weather", "Weather", "\uf0c2"), famEntry("date", "Date", "\uf073"), famEntry("resources", "System", "\uf2db"),
        rawInfo("week"), rawInfo("month"), rawInfo("count"), rawInfo("photo"), rawInfo("world"), rawInfo("net"), rawInfo("words"), rawInfo("solar"), rawInfo("cradle"),
        rawInfo("storage"), rawInfo("battery"), rawInfo("focus")].concat(Looks.NEW.map(function(w) { return root.rawInfo(w.id) })).concat([rawInfo("term")])
        .concat(on("term") || on("term2") ? [rawInfo("term2")] : []).concat(on("term2") || on("term3") ? [rawInfo("term3")] : [])     // (one more when you have one)
    // what a widget is in the editor (a member of a family: the family, with its styles)
    function infoOf(id) { const f = famOf(id); if (f !== "") return catalog.filter(function(c) { return c.id === f })[0]; return rawInfo(id) }
    // the widget of a family that is on ("" when none)
    function memberOn(k) { const l = families[k] || []; for (let i = 0; i < l.length; i++) if (on(l[i][1])) return l[i][1]; return "" }
    property var wins: ({})
    function reg(id, w) { const n = Object.assign({}, wins); n[id] = w; wins = n }
    function unreg(id, w) { if (!wins[id] || (w && wins[id] !== w)) return; const n = Object.assign({}, wins); delete n[id]; wins = n }
    function ds(args) { Quickshell.execDetached([home + "/.local/bin/desktop-set"].concat(args.map(function(a) { return String(a) }))) }
    function enabledOf(id) {
        const target = families[id] ? memberOn(id) : id
        const enabled = target === "clock" ? cfg.clock && cfg.clock.enabled === true : target !== "" && on(target)
        return !!enabled && (!editing || widgetScreen(target) === editScreen)
    }
    function styleOf(id) {
        const f = famOf(id)
        if (f !== "") {
            const mid = families[id] ? memberOn(id) : id
            return famStyle(f, mid, (wins[mid] && wins[mid].sty) || wc(mid).style)
        }
        const w = wins[id]
        // (a style of before V9.4.0 is drawn as Rounded: VizWidget.qml)
        if (id === "visualizer") { const v = (w && w.sty) || wc(id).style; return rawInfo(id).styles.some(function(s) { return s[0] === v }) ? v : "rounded" }
        if (w && w.sty) return w.sty
        if (id !== "clock" && wc(id).style) return wc(id).style
        return id === "clock" ? (cfg.clock && cfg.clock.style ? cfg.clock.style : "expressive") : (id === "visualizer" ? "rounded" : (id === "date" ? "flower" : (id === "words" ? "left" : (id === "count" || id === "photo" ? "auto" : firstStyle(id)))))
    }
    // the second choice of a widget (visualizer color, clock font)
    function optOf(id, key, dflt) {
        const w = wins[id]
        if (id === "clock") return cfg.clock && cfg.clock[key] ? cfg.clock[key] : dflt
        if (w && key === "color" && w.vcolor) return w.vcolor
        return wc(id)[key] ? wc(id)[key] : dflt
    }
    // the shape a widget has: its style, "" = your shape
    function shapeFor(id, sty) { const s = sty !== "" ? sty : (wc(id).style || ""); return s === "auto" ? "" : s }
    function setOpt(id, key, v) {
        const w = wins[id]
        if (w && key === "color") w.vcolor = v
        patch(id, (function() { const o = {}; o[key] = v; return o })())
        wset(id, key, v)
    }
    // optimistic local change, the file follows a moment later
    function patch(id, obj) {
        const c = JSON.parse(JSON.stringify(cfg))
        if (id === "clock") c.clock = Object.assign(c.clock || {}, obj)
        else { c.widgets = c.widgets || {}; c.widgets[id] = Object.assign(c.widgets[id] || {}, obj) }
        cfg = c
    }
    function saveGeom(id) {
        const w = wins[id]
        if (!w) return
        const free = w.free
        patch(id, free ? { x: Math.round(w.px), y: Math.round(w.py), w: Math.round(w.fw), h: Math.round(w.fh) }
                       : { x: Math.round(w.px), y: Math.round(w.py), scale: Math.round(w.sc * 1000) / 1000 })
        ds(["geom", id, Math.round(w.px), Math.round(w.py), free ? "-" : (Math.round(w.sc * 1000) / 1000), free ? Math.round(w.fw) : "-", free ? Math.round(w.fh) : "-"])
    }
    function wset(id, key, val) { ds(["wset", id, key, val]) }
    function setStyle(id, v) {
        // a family: the widget of that style takes the place of the one that was there; its id comes back
        const f = famOf(id)
        if (f !== "") {
            const to = families[f].filter(function(x) { return x[0] === v })[0]
            if (!to) return id
            const cur = families[id] ? memberOn(id) : id
            if (to[1] !== cur && cur !== "") {
                const cw = wins[cur], g = wc(cur)
                const x = cw ? Math.round(cw.px) : g.x, y = cw ? Math.round(cw.py) : g.y
                removeWidget(cur, true)
                patch(to[1], { enabled: true, output: g.output, x: x, y: y })
                const args = ["widget", to[1], "on", g.output || ""]
                if (x !== undefined && y !== undefined) args.push(x, y)
                ds(args)
            } else if (cur === "") addWidget(to[1], true)
            if (many(f, to[1])) { const dw = wins[to[1]]; if (dw) dw.sty = v; patch(to[1], { style: v }); wset(to[1], "style", v) }
            return to[1]
        }
        const w = wins[id]
        if (w) w.sty = v
        if (id === "clock") { patch("clock", { style: v }); ds(["clock", "style", v]) }
        else { patch(id, { style: v }); wset(id, "style", v) }
        return id
    }
    // raw: that very widget (a family's key is also the id of one of its widgets: "media", "resources",
    // "date"; without raw that one called itself without end and no widget of those families could be added)
    function addWidget(id, raw) {
        if (!raw && families[id]) { addWidget(memberOn(id) || families[id][0][1], true); return }
        const target = editScreen
        const w = wins[id]
        const old = id === "clock" ? cfg.clock || {} : wc(id)
        const geo = { enabled: true, output: target ? target.name : "" }
        if (w && target && id !== "visualizer" && (widgetScreen(id) !== target || old.x === undefined)) {
            geo.x = Math.max(0, Math.round((target.width - w.dispW) / 2))
            geo.y = Math.max(0, Math.round((target.height - w.dispH) / 2))
        }
        patch(id, geo)
        const args = ["widget", id, "on", geo.output]
        if (geo.x !== undefined) args.push(geo.x, geo.y)
        ds(args)
    }
    function removeWidget(id, raw) {
        if (!raw && families[id]) { families[id].forEach(function(m) { if (on(m[1])) removeWidget(m[1], true) }); return }
        if (id === "clock") { patch("clock", { enabled: false }); ds(["clock", "enabled", "off"]) }
        else { patch(id, { enabled: false }); ds(["widget", id, "off"]) }
    }
    function resetWidget(id) {
        const w = wins[id]
        ds(["reset-widget", id])
        if (w) { w.sc = 1; w.op = 1; w.bgv = 1; w.flp = false; w.px = w.defX; w.py = w.defY; w.fw = w.defW; w.fh = w.defH }
    }
    function resetAll() { ds(["reset-pos"]) }
    function finishEditing() { const c = JSON.parse(JSON.stringify(cfg)); c.editing = false; cfg = c; editSec = ""; editOutput = null; ds(["edit", "off"]) }
    // V4.89: Edit mode on one of its tabs (the dock's menu: Edit dock, Add apps, Icons): "dock", "dock-add", "icons"
    property string editSec: ""
    function startEditing(sec, output) {
        editOutput = output || null
        editSec = ""; editSec = sec || ""
        if (!editing) { const c = JSON.parse(JSON.stringify(cfg)); c.editing = true; cfg = c; ds(["edit", "on"]) }
    }
    // desktop-set edit on TAB (Settings > Interface: Dock, Icons): the same, from outside
    readonly property string editTab: cfg.editTab || ""
    onEditingChanged: if (editing && editTab !== "") { editSec = ""; editSec = editTab }
    onEditTabChanged: if (editing && editTab !== "") { editSec = ""; editSec = editTab }
    readonly property var dockRef: dockObj
    Binding { target: Look; property: "pins"; value: root.cfg.dock && Array.isArray(root.cfg.dock.apps) ? root.cfg.dock.apps : [] }
    Binding { target: Look; property: "iconLook"; value: dockObj ? dockObj.look : "original" }
    Binding { target: Look; property: "iconShape"; value: dockObj ? dockObj.shape : "" }
    // how app icons look (Edit mode > Icons): the icon pack goes to Icons, the rest to the dock
    readonly property var iconCfg: cfg.icons ? cfg.icons : ({})
    Binding { target: Icons; property: "theme"; value: root.iconCfg.theme || "" }

    // V4.96: desktop.json, the flat flag and the theme color are read inside the shell (inotify, plus a slow
    // re-read); before, a bash, a cat and a sed were started every 10 seconds and on every change
    function applyCfg(t) {
        if (t.trim().length === 0 || t === root.cfgText) return
        try {
            const j = JSON.parse(t)
            root.cfgText = t
            root.cfg = j
            Look.blur = j.widgetBlur !== false
            Look.widgetAlpha = j.widgetOpacity !== undefined ? Math.max(0.2, Math.min(1, Number(j.widgetOpacity))) : 1
            // one widget style now: Google (Material You cards in your theme color)
            Look.theme = "google"
            Look.fps = j.fps === 0 ? 0 : Math.max(60, Math.min(90, Number(j.fps) || 60))
            Look.adapt = j.widgetAdapt !== false
        } catch (e) { }
    }
    // a flag file there or not (rice-effects writes them): no program needed to look
    FileView { id: flatF; path: root.home + "/.cache/rice/flat"; printErrors: false; watchChanges: true
        onFileChanged: reload(); onLoaded: root.flatFile = true; onLoadFailed: root.flatFile = false }
    // no blur and no transparency: gaming mode (the flag file), or Minimal mode with solid windows
    property bool flatFile: false
    property bool minSolid: false
    Binding { target: Look; property: "flat"; value: root.flatFile || root.minSolid }
    // Christmas (Fest.qml): lighter on battery, quiet in gaming mode; once an hour: is the season over? (rice-season)
    Binding { target: Fest; property: "battery"; value: Look.eco }
    Binding { target: Fest; property: "quiet"; value: Look.flat }
    Timer { interval: 3600000; repeat: true; triggeredOnStart: true; running: Fest.on; onTriggered: Quickshell.execDetached([root.home + "/.local/bin/rice-season", "check"]) }
    // V4.92: the theme color is taken the moment the new wallpaper's colors are written (it was read every 10 s with
    // the rest, so the colors came long after the wallpaper); it flows in (Look.qml)
    function setAccent(ac) {
        if (!/^#[0-9a-fA-F]{6}$/.test(ac)) return
        const want = ac.toLowerCase()
        if (Look.accent.toString() !== want) Look.accent = want
        Look.accentReady = true
    }
    Trigger { path: root.home + "/.config/rice/colors.css"; every: 2000
        onContent: function(t) { const r = /@define-color accent *(#[0-9a-fA-F]{6})/.exec(t); if (r) root.setAccent(r[1]) } }
    // desktop.json is read as soon as it changes (no more starting a program 5 times a second to look at it);
    // the flat flag and the accent color every 3 seconds
    // V4.98 Minimal mode (rice-minimal): square corners and plain frames
    Trigger { path: root.home + "/.config/rice/hypr.json"; every: 3000; onContent: function(t) { Look.moveLike(t) } }
    // V9.1.5: lighter while the laptop runs on its battery (rice-performance eco; on unless you turned it off)
    property bool ecoOn: true
    Trigger { path: root.home + "/.config/rice/performance.json"; every: 5000; onContent: function(t) { try { root.ecoOn = JSON.parse(t).eco !== false } catch (e) { root.ecoOn = true } } }
    readonly property bool eco: Ease.calm || ecoOn && UPower.onBattery && !!UPower.displayDevice && UPower.displayDevice.isLaptopBattery
    onEcoChanged: ecoT.restart()
    Connections { target: Ease; function onCalmChanged() { ecoT.restart() } }
    // (a moment later: a loose plug does not make everything change back and forth. At the start it also puts back what a
    // shell that was stopped on battery left behind)
    Timer { id: ecoT; interval: 2500; running: true; onTriggered: { Look.eco = root.eco; Quickshell.execDetached([root.home + "/.local/bin/rice-performance", "live", Ease.calm ? "calm" : root.eco ? "on" : "off"]) } }
    // V9.2.3: the battery runs low (Settings > Care; rice-battery warn): said once at your number, once more near empty, and again only
    // after the charger was in. Critical ones stay until you read them
    property var bw: ({ on: true, at: 20, saver: false })
    Trigger { path: root.home + "/.config/rice/battery.json"; every: 6000; onContent: function(t) { try { root.bw = Object.assign({ on: true, at: 20, saver: false }, JSON.parse(t)) } catch (e) { } } }
    readonly property var bdev: UPower.displayDevice
    readonly property bool draining: UPower.onBattery && !!bdev && bdev.ready && bdev.isLaptopBattery
    readonly property int bpct: bdev && bdev.ready ? Math.round(bdev.percentage * (bdev.percentage <= 1 ? 100 : 1)) : 100
    property int told: 0                       // 0 nothing yet, 1 low, 2 nearly empty
    onDrainingChanged: if (!draining) told = 0; else lowT.restart()
    onBpctChanged: lowT.restart()
    Timer { id: lowT; interval: 3000; onTriggered: root.low() }
    function low() {
        if (!draining || !bw.on) return
        const end = Math.max(5, Math.min(8, bw.at - 5)), now = bpct <= end ? 2 : bpct <= bw.at ? 1 : 0
        if (now <= told) return
        told = now
        const left = bdev.timeToEmpty > 60 ? "  \u00b7  " + Tr.t("about %1 min left").replace("%1", Math.round(bdev.timeToEmpty / 60)) : ""
        Quickshell.execDetached(["notify-send", "-a", Tr.t("Battery"), "-i", now === 2 ? "battery-empty" : "battery-low", "-u", now === 2 ? "critical" : "normal",
            now === 2 ? Tr.t("Battery nearly empty: %1%").replace("%1", bpct) : Tr.t("Battery low: %1%").replace("%1", bpct), Tr.t("Plug in the charger") + left])
        if (bw.saver) Quickshell.execDetached([home + "/.local/bin/rice-services", "profile", "power-saver"])
    }
    // apps that were updated get their new entry, with the icon you gave them (rice-entries)
    Timer { interval: 25000; running: true; onTriggered: Quickshell.execDetached([root.home + "/.local/bin/rice-entries", "sync"]) }
    // V9.2.2: dark or light (rice-tone). "auto": the shell looks at the clock and says when it is time
    property var tone: ({ mode: "dark", light: false, from: "07:00", to: "19:00" })
    Trigger { path: root.home + "/.config/rice/tone.json"; every: 4000
        onContent: function(t) { try { const j = JSON.parse(t); root.tone = j; Look.light = j.light === true } catch (e) { } } }
    function mins(s) { const p = String(s || "").split(":"); return Number(p[0]) * 60 + Number(p[1]) }
    Timer {
        interval: 20000; repeat: true; triggeredOnStart: true; running: root.tone.mode === "auto"
        onTriggered: {
            const d = new Date(), n = d.getHours() * 60 + d.getMinutes(), a = root.mins(root.tone.from), b = root.mins(root.tone.to)
            if ((a <= b ? n >= a && n < b : n >= a || n < b) !== (root.tone.light === true)) Quickshell.execDetached([root.home + "/.local/bin/rice-tone", "tick"])
        }
    }
    Trigger { path: root.home + "/.config/rice/minimal.json"; every: 3000
        onContent: function(t) {
            let j = {}
            try { j = JSON.parse(t) } catch (e) { j = {} }
            Look.sq = j.on === true
            Look.frame = j.frame === "single" || j.frame === "thin" ? j.frame : "double"
            root.minSolid = j.on === true && j.solid === true && (j.v || 1) >= 2
        } }
    Trigger { path: root.home + "/.config/rice/desktop.json"; every: 1500
        onContent: function(t) { root.applyCfg(t) } }
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: { flatF.reload() }
    }

    // wavy progress (the theme keeps it in settings-app.json)
    Trigger {
        path: root.home + "/.config/rice/settings-app.json"
        every: 4000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.wavy = j.wavy !== false
            // the language from Settings > System > Languages
            Tr.lang = (typeof j.lang === "string" && /^[a-zA-Z-]{2,6}$/.test(j.lang)) ? j.lang : "en"
            if (typeof j.accentShape === "string" && j.accentShape !== "") Look.shape = j.accentShape
            Look.waveThick = j.progressThick !== undefined ? Math.max(2, Math.min(8, Number(j.progressThick))) : 4
        }
    }
    // V8.20: how see-through the menus and panels are (rice-glass)
    Trigger {
        path: root.home + "/.config/rice/glass.json"
        every: 6000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.glass = j.alpha !== undefined ? Math.max(0.3, Math.min(1, Number(j.alpha))) : 0.76
            Look.glassBlur = j.blur !== false
        }
    }
    // shell shadows (rice-shadows)
    Trigger {
        path: root.home + "/.config/rice/shadows.json"
        every: 4000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.shadowsAll = j.enabled !== false
            Look.shadowBar = j.bar !== false
            Look.shadowPanels = j.panels !== false
            Look.shadowWidgets = j.widgets !== false
            Look.shadowNotif = j.notifications !== false
            Look.shadowSize = j.size !== undefined ? j.size : 18
            Look.shadowStrength = (j.strength !== undefined ? j.strength : 45) / 100
        }
    }

    // the wallpaper comes from the file the wallpaper tools write (inotify: instantly, no process); the awww
    // query is only a safety net for a wallpaper set by something other than this shell
    Trigger { path: root.home + "/.cache/hyprquickpaper-current"; every: 30000
        onContent: function(t) { const w = t.trim(); if (w !== "" && w !== root.wallpaper) root.wallpaper = w } }
    Process {
        id: wpProc
        command: ["bash", "-c", "w=$(awww query 2>/dev/null | grep -o 'image: .*' | sort -u | sed 's/^image: //'); [ \"$(echo \"$w\" | wc -l)\" -gt 1 ] && w=; [ -z \"$w\" ] && w=$(cat \"$HOME/.cache/hyprquickpaper-current\" 2>/dev/null); echo \"$w\""]
        stdout: StdioCollector { onStreamFinished: root.wallpaper = text.trim() }
    }
    Timer {
        interval: 180000     // V4.96: 3 minutes (the file above tells at once; this is only for other wallpaper tools)
        running: Look.adapt || Wm.told || !!(root.placement !== "draggable" && root.cfg.clock && root.cfg.clock.enabled === true)
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!wpProc.running) wpProc.running = true }
    }

    Process {
        id: lockProc
        command: ["bash", "-c", "{ pgrep -x hyprlock >/dev/null || [ -e \"$HOME/.cache/rice/lock-active\" ]; } && echo 1 || echo 0"]
        stdout: StdioCollector { onStreamFinished: root.locked = text.trim() === "1" }
    }
    Timer {
        interval: 2000
        running: !!(root.cfg.clock && root.cfg.clock.onlyLocked === true)
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!lockProc.running) lockProc.running = true }
    }

    // ---- Hyprland supplies window geometry, so only the covered pieces of widgets disappear.
    // (asked: not known yet, right after the start: they wait for the answer instead of showing up over your windows)
    // (niri and MangoWM tell it to Wm.qml directly, so the widgets are there in the moment the workspace starts to slide in)
    property bool busyH: false
    property var dockRects: []
    property bool dockGeometryReady: false
    readonly property string dockOutput: Mon.screen ? Mon.screen.name : ""
    readonly property string widgetOutput: scr ? scr.name : ""
    function restartCoverage() { if (busyProc && busyProc.running) busyProc.running = false }
    onDockOutputChanged: restartCoverage()
    onWidgetOutputChanged: restartCoverage()
    readonly property bool trackGeometry: !Wm.told && (Object.keys(wins).length > 0
        || (dockObj.on && dockObj.smartHide) || (Fest.snow !== "" && !Fest.calm))
    onTrackGeometryChanged: restartCoverage()

    property bool askedH: false
    readonly property bool busy: Wm.told ? Wm.busyOn(root.scr ? root.scr.name : "") : busyH
    readonly property bool asked: askedH || (Wm.told && Wm.known)
    Timer { interval: 1500; running: !root.asked; onTriggered: root.askedH = true }
    Binding { target: Desk; property: "shown"; value: root.asked && (Wm.hypr || !root.busy || root.editing || root.locked) && !(Wm.mango && Wm.overview && !root.locked) }
    Binding { target: Desk; property: "edge"; value: mainBar.bc.position || "top" }
    Binding { target: Look; property: "blursAll"; value: Wm.mango && Look.glassBlur && !Look.flat }
    Binding { target: Look; property: "wallPath"; value: { const p = (Mon.widgetScreen ? Walls.of(Mon.widgetScreen.name) : "") || root.wallpaper; return Wm.mango && /\.(png|jpe?g|webp|gif|bmp)$/i.test(p) ? p : "" } }
    readonly property bool covered: (!Desk.awake || root.editing || (Wm.hypr && root.busy)) && !root.locked
    Binding { target: Look; property: "covered"; value: root.covered }
    // V9.8.1: the bar and the island keep running while the lock screen is up, but nothing behind it is seen
    Binding { target: Look; property: "locked"; value: root.locked }
    // the video wallpaper stops while a window covers the desktop and while the lock screen is up: mpvpaper's
    // pause only listens to fullscreen windows, so a maximized one kept it playing behind the glass
    // (Wm.told: the compositor's own fullscreen pause is enough there)
    // (the handler is named for the property of the shell: a Binding on Look.covered fires no onCoveredChanged here)
    onCoveredChanged: { if (Wm.told || Wm.mango || covered === vidPaused) return; vidPaused = covered; vidT.restart() }
    property bool vidPaused: false
    Timer { id: vidT; interval: 250; onTriggered: Quickshell.execDetached(["bash", "-c", "p=\"$HOME/.local/bin/rice-walls\"; [ -x \"$p\" ] && \"$p\" pause " + (root.vidPaused ? "on" : "off") + " >/dev/null 2>&1"]) }
    Process {
        id: busyProc
        command: [root.home + "/.local/bin/rice-watch", root.widgetOutput].concat(Wm.told ? ["--no-coverage"]
            : root.trackGeometry ? ["--rects", "--all-outputs", "--dock", root.dockOutput] : [])
        // always on: everything the shell listens for in the background, in one process (rice-watch)
        // (it only listens to the window manager's events): hiding and the widgets' motion use it
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    const state = JSON.parse(line)
                    root.busyH = state === 1 || state.busy === true
                    Desk.updateRects(state.outputs || ({}))
                    const rects = state.dockRects || state.rects || []
                    if (JSON.stringify(root.dockRects) !== JSON.stringify(rects)) root.dockRects = rects
                    root.dockGeometryReady = true
                    if (!Wm.told) root.askedH = true
                } catch (e) { }
            }
        }
        onRunningChanged: if (!running) { root.busyH = false; root.dockRects = []; root.dockGeometryReady = false; Desk.updateRects({}); watchT.restart() }
    }
    Timer { id: watchT; interval: 3000; onTriggered: busyProc.running = true }

    // ---- the desktop menu (right-click the desktop). Made before the widgets, so they stay on top of its catcher
    DeskMenu { editing: root.editing; onEditRequested: output => root.startEditing("", output); wallpaper: (Mon.widgetScreen ? Walls.of(Mon.widgetScreen.name) : "") || root.wallpaper; holes: Object.keys(root.wins).map(function(k) { return root.wins[k] }).filter(function(w) { return w && w.passive !== true }) }

    // a screen that is plugged in gets its wallpaper back
    Connections { target: Quickshell; function onScreensChanged() { if (Quickshell.screens.length > 1) plugT.restart() } }
    Timer { id: plugT; interval: 2500; onTriggered: Quickshell.execDetached([root.home + "/.local/bin/rice-walls", "screens", "fix"]) }

    // ---- clock
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: !!(root.cfg.clock && root.cfg.clock.enabled === true && (root.cfg.clock.onlyLocked !== true || root.locked || root.editing))
        WidgetWindow {
            id: clockWin
            wid: "clock"
            wc: root.placement === "draggable" ? (root.cfg.clock ? root.cfg.clock : ({})) : ({})
            draggable: root.placement === "draggable"
            editing: root.editingWidget(wid)
            fixed: clk.masked
            active: !!(root.cfg.clock && root.cfg.clock.enabled === true && (root.cfg.clock.onlyLocked !== true || root.locked || root.editing))
            screen: root.widgetScreen(wid)
            cw: clk.natW
            ch: clk.natH
            // never moved: in the middle, a little above the center of the screen
            defX: clk.spot ? Math.round(clk.spot.x * bw - cw / 2) : root.placement === "draggable" || clk.fx < 0 ? Math.round((bw - cw) / 2) : Math.round(Math.max(30, Math.min(bw - cw - 30, clk.fx * bw - cw / 2)))
            defY: clk.spot ? Math.round(clk.spot.y * bh - ch / 2) : root.placement === "draggable" || clk.fy < 0 ? Math.round(bh * 0.23) : Math.round(Math.max(60, Math.min(bh - ch - 30, clk.fy * bh - ch / 2)))
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg("clock", clockWin)
            Component.onDestruction: root.unreg(wid, clockWin)
            ClockWidget {
                id: clk
                anchors.fill: parent
                clockStyle: clockWin.sty !== "" ? clockWin.sty : (root.cfg.clock && root.cfg.clock.style ? root.cfg.clock.style : "expressive")
                mode: root.placement
                wallpaper: root.wallpaper
                bw: clockWin.bw
                bh: clockWin.bh
                pal: clockWin.pal
                fontKey: root.cfg.clock && root.cfg.clock.font ? root.cfg.clock.font : "default"
                readonly property var kc: root.cfg.clock || ({})
                stack: kc.stack === true; tall: kc.tall !== undefined ? kc.tall : 2; lift: kc.lift !== undefined ? kc.lift : 1; tint: kc.tint || "accent"; behind: kc.depth !== false
                ox: clockWin.px; oy: clockWin.py; osc: clockWin.sc; gone: clockWin.gone
            }
        }
    }

    // ---- widgets (positions, sizes and looks come from the widget editor)
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.plain("media")
        WidgetWindow {
            id: mediaWin
            wid: "media"; wc: root.wc("media"); active: root.on("media"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 400; ch: 120; defX: bw - 440; defY: 60
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, mediaWin)
            Component.onDestruction: root.unreg(wid, mediaWin)
            MediaWidget { anchors.fill: parent; pal: mediaWin.pal; bg: mediaWin.bgv; running: mediaWin.contentActive }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.plain("resources")
        WidgetWindow {
            id: resWin
            wid: "resources"; wc: root.wc("resources"); active: root.on("resources"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 160; ch: 380; defX: 40; defY: bh - 440
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, resWin)
            Component.onDestruction: root.unreg(wid, resWin)
            ResourcesWidget { anchors.fill: parent; pal: resWin.pal; running: resWin.contentActive; bg: resWin.bgv }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.plain("battery")
        WidgetWindow {
            id: batWin
            wid: "battery"; wc: root.wc("battery"); active: root.on("battery"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 280; ch: 110; defX: 40; defY: 520
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, batWin)
            Component.onDestruction: root.unreg(wid, batWin)
            BatteryWidget { anchors.fill: parent; pal: batWin.pal; running: batWin.contentActive; bg: batWin.bgv }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.plain("focus")
        WidgetWindow {
            id: focusWin
            wid: "focus"; wc: root.wc("focus"); active: root.on("focus"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 260; ch: 300; defX: 800; defY: 200
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, focusWin)
            Component.onDestruction: root.unreg(wid, focusWin)
            FocusWidget {
                anchors.fill: parent; pal: focusWin.pal; bg: focusWin.bgv
                focusMin: root.wc("focus").focus !== undefined ? root.wc("focus").focus : 25
                onSetFocus: function(m) { root.patch("focus", { focus: m }); root.wset("focus", "focus", m) }
            }
        }
    }
    // ---------- V8.20: the week, a countdown, a photo, the world clock, the internet, big words ----------
    LazyLoader { active: root.plain("week")
        WidgetWindow {
            id: weekWin
            wid: "week"; wc: root.wc("week"); active: root.on("week"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 440; ch: 122; defX: 40; defY: 430
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, weekWin)
            Component.onDestruction: root.unreg(wid, weekWin)
            WeekWidget { anchors.fill: parent; pal: weekWin.pal; bg: weekWin.bgv; running: weekWin.contentActive }
        }
    }
    LazyLoader { active: root.plain("month")
        WidgetWindow {
            id: monthWin
            wid: "month"; wc: root.wc("month"); active: root.on("month"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 330; ch: monthW.wantH; defX: 40; defY: 400
            onChChanged: Qt.callLater(monthWin.fit)
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, monthWin)
            Component.onDestruction: root.unreg(wid, monthWin)
            MonthWidget { id: monthW; anchors.fill: parent; pal: monthWin.pal; bg: monthWin.bgv; running: monthWin.contentActive }
        }
    }
    LazyLoader { active: root.plain("count")
        WidgetWindow {
            id: countWin
            wid: "count"; wc: root.wc("count"); active: root.on("count"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 210; ch: 210; defX: bw - 280; defY: 90
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, countWin)
            Component.onDestruction: root.unreg(wid, countWin)
            CountWidget { anchors.fill: parent; pal: countWin.pal; bg: countWin.bgv; running: countWin.contentActive; shape: root.shapeFor("count", countWin.sty); day: root.wc("count").day || ""; title: root.wc("count").title || "" }
        }
    }
    LazyLoader { active: root.plain("photo")
        WidgetWindow {
            id: photoWin
            wid: "photo"; wc: root.wc("photo"); active: root.on("photo"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: photoW.wantW; ch: photoW.wantH; defX: bw - 600; defY: 80
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, photoWin)
            Component.onDestruction: root.unreg(wid, photoWin)
            PhotoWidget { id: photoW; k: Math.max(1, photoWin.sc) * Math.max(1, photoWin.devicePixelRatio || 1); anchors.fill: parent; pal: photoWin.pal; bg: photoWin.bgv; running: photoWin.contentActive; shape: root.shapeFor("photo", photoWin.sty); photo: root.wc("photo").photo || ""; every: root.wc("photo").every !== undefined ? root.wc("photo").every : 10 }
        }
    }
    LazyLoader { active: root.plain("world")
        WidgetWindow {
            id: worldWin
            wid: "world"; wc: root.wc("world"); active: root.on("world"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: Math.ceil(worldW.wantW); ch: 182; defX: 40; defY: 570
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, worldWin)
            Component.onDestruction: root.unreg(wid, worldWin)
            WorldWidget { id: worldW; anchors.fill: parent; pal: worldWin.pal; bg: worldWin.bgv; running: worldWin.contentActive; cities: root.wc("world").cities || "london,newyork,tokyo" }
        }
    }
    LazyLoader { active: root.plain("net")
        WidgetWindow {
            id: netWin
            wid: "net"; wc: root.wc("net"); active: root.on("net"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 330; ch: 150; defX: bw - 370; defY: bh - 220
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, netWin)
            Component.onDestruction: root.unreg(wid, netWin)
            NetWidget { anchors.fill: parent; pal: netWin.pal; bg: netWin.bgv; running: netWin.contentActive }
        }
    }
    LazyLoader { active: root.plain("words")
        WidgetWindow {
            id: wordsWin
            wid: "words"; wc: root.wc("words"); active: root.on("words"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 760; ch: 280; defX: 80; defY: 120
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, wordsWin)
            Component.onDestruction: root.unreg(wid, wordsWin)
            WordsWidget { anchors.fill: parent; pal: wordsWin.pal; bg: wordsWin.bgv; running: wordsWin.contentActive; middle: (wordsWin.sty !== "" ? wordsWin.sty : (root.wc("words").style || "left")) === "middle" }
        }
    }
    // ---------- V9.6.1: the planets today, and Newton's cradle ----------
    LazyLoader { active: root.on("solar")
        WidgetWindow {
            id: solarWin
            wid: "solar"; wc: root.wc("solar"); active: root.on("solar"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 320; ch: 372; defX: bw - 380; defY: 90
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, solarWin)
            Component.onDestruction: root.unreg(wid, solarWin)
            SolarWidget { anchors.fill: parent; pal: solarWin.pal; bg: solarWin.bgv; running: solarWin.contentActive }
        }
    }
    LazyLoader { active: root.on("cradle")
        WidgetWindow {
            id: cradleWin
            wid: "cradle"; wc: root.wc("cradle"); active: root.on("cradle"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 380; ch: 236; defX: bw - 440; defY: bh - 320
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, cradleWin)
            Component.onDestruction: root.unreg(wid, cradleWin)
            CradleWidget { anchors.fill: parent; pal: cradleWin.pal; bg: cradleWin.bgv; running: cradleWin.contentActive }
        }
    }
    // audio visualizer: see-through, at the bottom of the screen by default, never takes clicks
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.plain("date")
        WidgetWindow {
            id: dateWin
            wid: "date"; wc: root.wc("date"); active: root.on("date"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 190; ch: 190; defX: 290; defY: 140
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, dateWin)
            Component.onDestruction: root.unreg(wid, dateWin)
            DateWidget { anchors.fill: parent; pal: dateWin.pal; bg: dateWin.bgv; running: dateWin.contentActive
                shape: dateWin.sty !== "" ? dateWin.sty : (root.wc("date").style || "flower") }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.plain("sky")
        WidgetWindow {
            id: skyWin
            wid: "sky"; wc: root.wc("sky"); active: root.on("sky"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 260; ch: 340; defX: 40; defY: 60
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, skyWin)
            Component.onDestruction: root.unreg(wid, skyWin)
            SkyWidget { anchors.fill: parent; pal: skyWin.pal; bg: skyWin.bgv; running: skyWin.contentActive }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("player")
        WidgetWindow {
            id: playerWin
            wid: "player"; wc: root.wc("player"); active: root.on("player"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 320; ch: Math.ceil(plW.wantH); defX: bw - 360; defY: bh - 580
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, playerWin)
            Component.onDestruction: root.unreg(wid, playerWin)
            PlayerWidget { id: plW; anchors.fill: parent; words: root.wc("player").words !== false; onSetWords: function(v) { root.patch("player", { words: v }); root.wset("player", "words", v ? "on" : "off") }
                pal: playerWin.pal; bg: playerWin.bgv; running: playerWin.contentActive }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.plain("storage")
        WidgetWindow {
            id: storageWin
            wid: "storage"; wc: root.wc("storage"); active: root.on("storage"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 330; ch: 76; defX: 660; defY: 440
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, storageWin)
            Component.onDestruction: root.unreg(wid, storageWin)
            StorageWidget { anchors.fill: parent; pal: storageWin.pal; bg: storageWin.bgv; running: storageWin.contentActive }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("trio")
        WidgetWindow {
            id: trioWin
            wid: "trio"; wc: root.wc("trio"); active: root.on("trio"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 330; ch: 104; defX: 660; defY: 530
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, trioWin)
            Component.onDestruction: root.unreg(wid, trioWin)
            TrioWidget { anchors.fill: parent; pal: trioWin.pal; bg: trioWin.bgv; running: trioWin.contentActive }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("forecast")
        WidgetWindow {
            id: forecastWin
            wid: "forecast"; wc: root.wc("forecast"); active: root.on("forecast"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: 360; ch: 240; defX: bw - 400; defY: 90
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, forecastWin)
            Component.onDestruction: root.unreg(wid, forecastWin)
            ForecastWidget { anchors.fill: parent; pal: forecastWin.pal; bg: forecastWin.bgv; running: forecastWin.contentActive }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("music")
        WidgetWindow {
            id: musicWin
            wid: "music"; wc: root.wc("music"); active: root.on("music"); editing: root.editingWidget(wid)
            // it grows when you open the lyrics
            screen: root.widgetScreen(wid); cw: 420; ch: Math.ceil(musW.wantH); defX: 40; defY: bh - 520
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, musicWin)
            Component.onDestruction: root.unreg(wid, musicWin)
            MusicCardWidget { id: musW; anchors.fill: parent; pal: musicWin.pal; bg: musicWin.bgv; running: musicWin.contentActive }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("datepill")
        WidgetWindow {
            id: datepillWin
            wid: "datepill"; wc: root.wc("datepill"); active: root.on("datepill"); editing: root.editingWidget(wid)
            screen: root.widgetScreen(wid); cw: Math.max(160, Math.ceil(dpW.wantW)); ch: 52; defX: 40; defY: 300
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, datepillWin)
            Component.onDestruction: root.unreg(wid, datepillWin)
            DatePillWidget { id: dpW; anchors.fill: parent; pal: datepillWin.pal; bg: datepillWin.bgv; running: datepillWin.contentActive }
        }
    }
    // ---------- V10: the new looks and the new widgets (WidgetLook.qml) ----------
    Variants {
        model: Object.keys(Looks.PACK).filter(function(k) { return k !== "clock" })
        Scope {
            id: fv
            required property string modelData
            readonly property int nth: Object.keys(Looks.PACK).indexOf(modelData)
            LazyLoader { active: root.on(fv.modelData) && root.fresh(fv.modelData)
                WidgetWindow {
                    id: freshWin
                    wid: fv.modelData; wc: root.wc(wid); active: root.on(wid); editing: root.editingWidget(wid)
                    screen: root.widgetScreen(wid); cw: Math.ceil(freshW.wantW); ch: Math.ceil(freshW.wantH); defX: 80 + 60 * (fv.nth % 9); defY: 90 + 40 * (fv.nth % 7)
                    onMoved: function(id, x, y) { root.savePos(id, x, y) }
                    Component.onCompleted: root.reg(wid, freshWin)
                    Component.onDestruction: root.unreg(wid, freshWin)
                    WidgetLook { id: freshW; anchors.fill: parent; wid: freshWin.wid; look: freshWin.sty !== "" ? freshWin.sty : (root.wc(wid).style || ""); pal: freshWin.pal; bg: freshWin.bgv; running: freshWin.contentActive; conf: root.wc(wid) }
                }
            }
        }
    }
    // V9.8.1: terminals: btop, fastfetch, cava, your own command, or your shell (TermWidget.qml)
    Variants {
        model: ["term", "term2", "term3"]
        Scope {
            id: tv
            required property string modelData
            readonly property int nth: ["term", "term2", "term3"].indexOf(modelData)
            LazyLoader { active: root.on(tv.modelData)
                WidgetWindow {
                    id: termWin
                    wid: tv.modelData; wc: root.wc(wid); active: root.on(wid); editing: root.editingWidget(wid)
                    free: true; keys: true
                    screen: root.widgetScreen(wid); defW: 720; defH: 470; defX: 60 + 40 * tv.nth; defY: 90 + 40 * tv.nth
                    onMoved: function(id, x, y) { root.savePos(id, x, y) }
                    Component.onCompleted: root.reg(wid, termWin)
                    Component.onDestruction: root.unreg(wid, termWin)
                    TermWidget { anchors.fill: parent; win: termWin; bg: termWin.bgv; running: termWin.contentActive; editing: termWin.editing; cmd: termWin.wc.cmd !== undefined ? termWin.wc.cmd : "fastfetch"; px: termWin.wc.px || 13 }
                }
            }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("visualizer")
        WidgetWindow {
            id: vizWin
            wid: "visualizer"; wc: root.wc("visualizer"); active: root.on("visualizer"); editing: root.editingWidget(wid)
            free: true; passive: true
            screen: root.widgetScreen(wid)
            defW: bw; defH: 180; defX: 0; defY: bh - 180
            Component.onCompleted: root.reg(wid, vizWin)
            Component.onDestruction: root.unreg(wid, vizWin)
            // V6.84: on any screen edge. Left and right are the bottom one turned on its side (the bars grow out of
            // that edge)
            readonly property string edge: root.optOf("visualizer", "edge", vizWin.flp ? "top" : "bottom")
            readonly property bool side: (edge === "left" || edge === "right")
            readonly property string style0: vizWin.sty !== "" ? vizWin.sty : (root.wc("visualizer").style || "rounded")
            // the edge changed somewhere else (Settings > Desktop): the window moves to that edge, as thick as before
            onEdgeChanged: Qt.callLater(vizWin.fitEdge)
            function fitEdge() {
                if (vizWin.dragging) return
                const e = vizWin.edge, sd = e === "left" || e === "right", sw = vizWin.bw, sh = vizWin.bh
                if (sw <= 0 || sh <= 0) return
                const t = Math.round(Math.max(60, Math.min(700, sd ? (vizWin.fw < vizWin.fh ? vizWin.fw : vizWin.fh) : (vizWin.fh < vizWin.fw ? vizWin.fh : vizWin.fw))))
                const want = sd ? [e === "left" ? 0 : sw - t, 0, t, sh] : [0, e === "top" ? 0 : sh - t, sw, t]
                if (Math.abs(vizWin.px - want[0]) < 2 && Math.abs(vizWin.py - want[1]) < 2 && Math.abs(vizWin.fw - want[2]) < 2 && Math.abs(vizWin.fh - want[3]) < 2) return
                vizWin.px = want[0]; vizWin.py = want[1]; vizWin.fw = want[2]; vizWin.fh = want[3]
                root.saveGeom("visualizer")
            }
            VizWidget { anchors.centerIn: parent
                width: vizWin.side ? parent.height : parent.width; height: vizWin.side ? parent.width : parent.height
                rotation: !vizWin.side ? 0 : (vizWin.edge === "left" ? 90 : -90)
                running: vizWin.contentActive && !root.wholeScreen; style: vizWin.style0; flip: vizWin.edge === "top"; pal: vizWin.pal; colorMode: vizWin.vcolor !== "" ? vizWin.vcolor : "accent"
                nBars: Number(root.optOf("visualizer", "bars", 64)); shape: root.optOf("visualizer", "shape", "square"); spacing: root.optOf("visualizer", "gap", "normal")
                gain: Number(root.optOf("visualizer", "gain", "1.4")) }
        }
    }

    // niri/MangoWM: the blurred wallpaper behind the workspaces in the overview (SUPER + Tab)
    // V9.7.2: made only on niri/MangoWM (Wm.told); on Hyprland the compositor never shows it, so it is not created
    LazyLoader { active: Wm.told; NiriBackdrop { path: root.wallpaper } }

    // V4.96: the widget editor (and its big side panel) is made when Edit mode starts and let go when it ends; it sat
    // in memory all the time before
    // (deskRoot, not "root: root": made by the loader, that bound EditorWindow's own root to itself, so it was empty
    // and Edit mode showed nothing)
    readonly property var deskRoot: root
    LazyLoader { active: root.editing; EditorWindow { root: deskRoot } }

    // The launcher builds its index on demand and releases it after a short idle period.
    LazyPanel { id: launchP; name: "launcher-open"; keep: 30000; Launcher { bar: root.barRef } }
    Catch { output: launchP.item && launchP.item.screen ? launchP.item.screen : Mon.screen; on: launchP.item !== null && launchP.item.pre; hole: launchP.item ? launchP.item.spot : Qt.rect(0, 0, 0, 0); onHit: launchP.item.away() }
    // SUPER + Tab: every workspace with its windows; ALT + Tab: the window switcher (rice-taskview)
    TaskView { }
    // V10: the wheel of modes (SUPER + SHIFT + M)
    // V10: the tools at the edge (SUPER + SHIFT + A), the board to draw on (SUPER + SHIFT + D)
    ToolsPanel { }
    KeySound { }
    // V10: the keyboard on the screen (SUPER + ALT + K)
    LazyPanel { name: "osk-open"; keep: 60000; file: "ScreenKeys.qml" }
    LazyPanel { name: "board-open"; keep: 3600000; file: "Board.qml" }
    // the clipboard history (SUPER + V)
    LazyPanel { name: "clip-open"; ClipboardPanel { dockClearance: dockObj.bottomClearance } }
    LazyPanel { name: "walls-open"; WallPicker { } }
    // V9.00: our own animations of a new wallpaper (made for the moment it takes)
    // V9.1.2: back from the lock screen (the file is there from the start, so the first time is noticed at once too)
    Component.onCompleted: Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.cache/rice\"; cd \"$HOME/.cache/rice\"; touch -a arrive tools-open board-open osk-open"])
    LazyPanel { name: "arrive"; keep: 20000; Arrive { wallpaper: root.wallpaper; onLockedNow: { Desk.away(); mainBar.hideAway() } onBack: { Desk.comeBack(); mainBar.comeBack() } } }
    LazyPanel { name: "wall-fx"; keep: 8000; WallFx { } }
    property var cardOwner: null
    function trackBarCard(bar) {
        if (bar.sticky) {
            const previous = cardOwner
            cardOwner = bar
            if (previous && previous !== bar) previous.closeCards()
        } else if (cardOwner === bar) {
            cardOwner = null
        }
    }
    readonly property string notificationOutput: {
        const output = Wm.hypr && Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : Wm.focusedOutput
        return Mon.everywhere && Mon.others.some(screen => screen.name === output)
            ? output : (mainBar.screen ? mainBar.screen.name : "")
    }
    Bar {
        id: mainBar
        gamePanel: gameP.item
        nf: notifs
        notificationTarget: screen && screen.name === root.notificationOutput
        onStickyChanged: root.trackBarCard(mainBar)
        onToggleControl: function(x) { root.toggleControl(mainBar, x) }
        onAskCard: function(kind, y) { root.menu(kind, "0 " + (vertical ? 1 : Math.round(root.sw / 2)) + " " + y) }
    }
    readonly property var barRef: mainBar
    // V8.10: the person in your wallpaper, cut out when the wallpaper changes (rice-depth: only once it is set up)
    Connections { target: Depth; function onCurrentChanged() { depthT.restart() } }
    Timer { id: depthT; interval: 1500; running: true; onTriggered: if (Depth.current !== "" && Depth.current !== Depth.wall) Quickshell.execDetached([root.home + "/.local/bin/rice-depth", "make"]) }
    // the bar on the left or right edge (Settings > Bar > Position)
    // V4.96: the side bar only while the bar is on the left or right (and a moment after, for its way out)
    property bool vbAlive: false
    readonly property bool vbWant: mainBar.vertical && mainBar.bc.enabled !== false
    onVbWantChanged: { if (vbWant) { vbOff.stop(); vbAlive = true } else vbOff.restart() }
    Timer { id: vbOff; interval: 2500; onTriggered: root.vbAlive = false }
    LazyLoader { active: root.vbAlive; VBar { } }
    // Settings > System > Monitors > Bar on every screen: the same bar on the other screens too
    Variants {
        model: Mon.everywhere ? Mon.others : []
        Scope {
            id: ob
            required property var modelData
            Bar {
                id: otherBar
                scr: ob.modelData
                nf: notifs
                notificationTarget: screen && screen.name === root.notificationOutput
                onStickyChanged: root.trackBarCard(otherBar)
                onToggleControl: function(x) { root.toggleControl(otherBar, x) }
            }
        }
    }
    Variants {
        model: Quickshell.screens
        DeskCatch { required property var modelData; screen: modelData; bar: root.cardOwner }
    }
    // V9.1.6: the equalizer follows the output you listen on, from the start
    readonly property bool eqOn: Eq.on
    // ... and screen time counts from the start, once you turned it on (Usage.qml)
    readonly property bool usageOn: Usage.on
    // V8.20: Wi-Fi, Bluetooth, sound, battery and power are cards of the bar (BarPop.qml), from a key or a script too; from
    // the dock, a side bar or with the bar off they open in a window of their own (BarMenus.qml)
    function menu(kind, o) {
        const p = o.trim().split(/\s+/), x = parseFloat(p[1]), y = p[2] || ""
        const dock = y.indexOf("dock:") === 0 ? (parseFloat(y.substring(5)) || 80) : -1
        if (dock < 0 && mainBar.takesCards) { if (menusL.item) menusL.item.open = false; mainBar.popKind(kind, x); return }
        menusL.active = true
        menusL.item.toggle(kind, x, parseFloat(y), dock)
        menusT.restart()
    }
    Trigger { name: "wifi-open"; onFired: function(o) { root.menu("wifi", o) } }
    Trigger { name: "bluetooth-open"; onFired: function(o) { root.menu("bluetooth", o) } }
    Trigger { name: "volume-open"; onFired: function(o) { root.menu("sound", o) } }
    Trigger { name: "battery-open"; onFired: function(o) { root.menu("battery", o) } }
    Trigger { name: "power-open"; onFired: function(o) { root.menu("power", o) } }
    LazyLoader { id: menusL; active: false; BarMenus { bc: mainBar.bc } }
    Timer { id: menusT; interval: 120000; repeat: true; running: menusL.active; onTriggered: if (menusL.item && !menusL.item.visible) menusL.active = false }
    // Print: the screenshot tool (the screen frozen, then Region / Window / Screen / Color), and the record menu
    LazyPanel { name: "snip-open"; Snip { } }
    // V9.1.8: the screen in your language, and the password window
    LazyPanel { name: "lens-open"; ScreenLens { } }
    Extras { }
    // what the screenshot tool read (text, a translation, a color)
    LazyPanel { name: "snip-result"; SnipResult { } }
    // V6.55: after a screenshot: the preview card, the editor, and pictures pinned on the screen
    LazyPanel { name: "shot-card"; ShotCard { } }
    LazyPanel { name: "shot-edit"; ShotEditor { } }
    LazyPanel { name: "shot-pin"; keep: 600000; ShotPin { } }
    LazyPanel { name: "theme-wave"; keep: 20000; ThemeWave { } }
    // V9.6.1: the black hole on the way out, and New Year's Eve (never over a game or a film on the whole screen)
    LazyPanel { name: "bye"; keep: 20000; Bye { } }
    LazyPanel { name: "away"; keep: 20000; Away { wallpaper: root.wallpaper } }
    readonly property bool wholeScreen: !!ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen
    LazyLoader { active: (Moments.close || Moments.show) && !root.wholeScreen && !Look.flat && !root.locked; NewYear { } }
    LazyPanel { name: "rec-card"; RecCard { } }
    // SUPER + /: every key on one sheet
    LazyPanel { name: "keys-open"; Cheatsheet { } }
    // SUPER + .: every emoji by kind
    LazyPanel { name: "emoji-open"; EmojiPanel { } }
    VolumeOsd { islandTakes: mainBar.islandVolume || Vol.look !== "pill" }
    LazyLoader { active: Vol.look === "columns"; VolumeColumns { } }
    // V9.00: numbers and keys over your games (Settings > Gaming); two small files are watched, nothing else while off
    Hud { }
    LazyPanel { id: gameP; name: "gamebar-open"; keep: 20000; GamePanel { bar: root.barRef; gb: root.cfg.gamebar ? root.cfg.gamebar : ({}) } }
    Catch { on: gameP.item !== null && gameP.item.pre && !gameP.item.joined; dim: gameP.item && !gameP.item.hug ? 0.28 : 0; hole: gameP.item ? gameP.item.spot : Qt.rect(0, 0, 0, 0); onHit: gameP.item.hide() }
    Notifs { id: notifs; islandTakes: mainBar.islandNotifs && notifs.shellMode }
    property var controlRequest: null
    function startControlRequest() {
        if (!ccP.item || !controlRequest) return
        const request = controlRequest
        controlRequest = null
        if (request.bar) ccP.item.toggleFrom(request.bar, request.x)
    }
    function toggleControl(bar, x) {
        controlRequest = { bar: bar, x: x }
        ccP.load()
        startControlRequest()
    }
    LazyPanel {
        id: ccP
        name: "cc-open"
        keep: 30000
        retain: !!item && item.busy
        onItemChanged: root.startControlRequest()
        ControlCenter { nf: notifs; shortcutBar: root.barRef }
    }
    Catch { on: ccP.item !== null && ccP.item.pre && !ccP.item.attached; dim: ccP.item && ccP.item.edit ? 0.45 : 0; hole: ccP.item ? Qt.rect(ccP.item.sw - ccP.item.implicitWidth, 0, ccP.item.implicitWidth, 9999) : Qt.rect(0, 0, 0, 0); onHit: ccP.item.away() }

    // V9.3.1 Christmas: snow that gathers on windows and widgets (off until you turn it on)
    LazyLoader { active: Fest.onWins || Fest.onWids; SnowPile { bar: mainBar; dock: dockObj; wins: root.wins; editing: root.editing || root.locked } }
    Dock { id: dockObj; windowRects: root.dockRects; windowGeometryReady: root.dockGeometryReady; dc: root.cfg.dock ? root.cfg.dock : ({}); ic: root.iconCfg; desk: root; editing: root.editing }


}
