import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The DarkShadow Launcher: the app launcher of this shell (Settings > Launcher, SUPER + R, ALT + Space), in Material 3
// Expressive (LauncherM3.qml draws it) in your theme's colors and the icon style of Edit mode > Icons. V4.91: three
// styles: Drawer (big icons, filter chips, all apps in a grid), Spotlight (a search bar and a list that grows as you
// type) and Side sheet (a tall panel at the edge of the screen). This file finds things; LauncherM3.qml shows them.
// Type to search, arrows or Tab to move, Enter to open, Esc to close. "2+2" calculates and "10 km in mi" or "100 usd pln" converts (Enter copies the result),
// files in your home show after three letters ("/" in front: only files), anything else can be searched on the web. The apps you open most come first.
// V5.03: ":" in front finds emoji (":fire", ":heart", ":kot"): Enter copies it and pastes it where you were typing.
PanelWindow {
    id: ln
    // V9.8.2 (#105): on the screen you are working on, not always on the main one (it stays where it is until it is gone)
    property var at: null
    readonly property bool other: at !== null && at !== Mon.screen && Mon.has(at)
    screen: other ? at : Mon.screen
    property bool open: false
    onOpenChanged: if (!open) { ctx = null; qs = false }
    property var bar: null                    // the bar it can pour out of (shell.qml)

    // ---------- settings (rice-rofi state) ----------
    property var rs: ({})
    // the style: drawer (the old List, Grid, Split, Bar and Classic come here too), spotlight, side
    readonly property string lay: rs.layout === "spotlight" || rs.layout === "side" ? rs.layout : "drawer"
    readonly property string where: rs.position === "top" || rs.position === "bottom" ? rs.position : "center"
    readonly property real alpha: rs.transparency === false ? 1 : Look.firm(rs.opacity !== undefined ? rs.opacity : 0.82)
    readonly property bool icons: rs.icons !== false
    readonly property int nlines: rs.lines ? rs.lines : 8
    readonly property string ff: Fonts.main
    readonly property bool mat: true
    NPal { id: lpal; theme: "shell"; alpha: Math.max(0.6, ln.alpha) }
    // the menus' colors (col() turns them into colors with their own see-through)
    readonly property var th: ({ bg: lpal.surface, alt: lpal.card, fg: lpal.fg, dim: lpal.dim, sel: lpal.primary, selfg: lpal.inkPrimary, bd: lpal.line })
    function col(h, a) {            // "#rrggbb" or "#rrggbbaa" (like rofi) to a color; a color stays one
        if (typeof h === "object" && h !== null) return Qt.rgba(h.r, h.g, h.b, a !== undefined ? a : h.a)
        const s = String(h).replace("#", "")
        const al = s.length >= 8 ? parseInt(s.substr(6, 2), 16) / 255 : 1
        return Qt.rgba(parseInt(s.substr(0, 2), 16) / 255, parseInt(s.substr(2, 2), 16) / 255, parseInt(s.substr(4, 2), 16) / 255, a !== undefined ? a : al)
    }

    // ---------- the apps ----------
    property string query: ""
    property var usage: ({})
    // your favorites: first in the list (and ahead in a search). Right click an app (or Ctrl + D) adds or takes it
    // away; ~/.config/rice/launcher-favs.json
    property var favs: []
    function isFav(id) { return favs.indexOf(id) >= 0 }
    function toggleFav(r) {
        if (!r || r.kind !== "app" || !r.id) return
        const l = favs.slice(), i = l.indexOf(r.id)
        if (i >= 0) l.splice(i, 1); else l.unshift(r.id)
        favs = l
        Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.config/rice\" && printf '%s\\n' \"$1\" > \"$HOME/.config/rice/launcher-favs.json\"", "_", JSON.stringify(l)])
        Sfx.play("click")
        const keep = cur; recompute(); cur = Math.min(keep, Math.max(0, results.length - 1))
    }
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/launcher-favs.json"
        printErrors: false
        onLoaded: { try { const l = JSON.parse(text()); if (Array.isArray(l)) ln.favs = l.filter(x => typeof x === "string") } catch (e) { } }
    }
    property int cur: 0
    // V10: the ones you took out (a right click > Hide it, or Settings > Apps and startup)
    property var hiddenApps: []
    FileView { path: Quickshell.env("HOME") + "/.config/rice/startup.json"; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { try { const l = JSON.parse(text()).hidden; if (Array.isArray(l) && JSON.stringify(l) !== JSON.stringify(ln.hiddenApps)) { ln.hiddenApps = l; if (ln.open) ln.recompute() } } catch (e) { } } }
    readonly property var apps: DesktopEntries.applications.values.filter(function(e) { return !e.noDisplay && ln.hiddenApps.indexOf((e.id || "").replace(/\.desktop$/, "")) < 0 })
    readonly property var indexedApps: apps.map(e => ({
        row: appRow(e),
        name: (e.name || "").toLowerCase(),
        terms: ((e.genericName || "") + " " + (e.keywords || []).join(" ")).toLowerCase(),
        comment: (e.comment || "").toLowerCase(),
        categories: e.categories || []
    })).sort((a, b) => (a.row.name || "").localeCompare(b.row.name || ""))
    // the app list was read again (an app was installed or removed, rice-app wrote its entries): Quickshell deletes
    // the old entries, so the results are made again at once. Kept, they pointed at deleted entries and the whole
    // shell crashed the next time the launcher showed them (V4.85)
    onIndexedAppsChanged: Qt.callLater(recompute)
    property var results: []
    property var homeList: []                 // all the apps, before you type: made while it is closed, so opening makes nothing
    function sub(s, q) {            // letters of q appear in s in order
        let i = 0
        for (let k = 0; k < s.length && i < q.length; k++) if (s[k] === q[i]) i++
        return i === q.length
    }
    function score(n, q, terms = "", comment = "") {
        if (n === q) return 1000
        if (n.indexOf(q) === 0) return 900 - n.length * 0.1
        if (n.indexOf(" " + q) >= 0) return 800
        const at = n.indexOf(q)
        if (at >= 0) return 700 - at
        if (terms.indexOf(q) >= 0) return 400
        if (comment.indexOf(q) >= 0) return 250
        if (q.length >= 2 && sub(n, q)) return 150
        return -1
    }
    function calc(q) {
        const s = q.replace(/^=/, "").trim()
        if (s === "" || !/^[0-9+\-*\/%^().,\s]+$/.test(s) || !/[+\-*\/%^]/.test(s.replace(/^[-+]/, ""))) return null
        try {
            const v = Function('"use strict"; return (' + s.replace(/\^/g, "**").replace(/,/g, ".") + ")")()
            if (typeof v === "number" && isFinite(v)) return String(Math.round(v * 1e10) / 1e10)
        } catch (e) { }
        return null
    }
    // ---------- V5.03: emoji (":" in front) ----------
    // emoji.json: [emoji, its Unicode name, the group, more words (English and Polish)], read the first time ":" is typed
    property var emojis: []
    property bool emoWanted: false
    FileView {
        path: ln.emoWanted ? Quickshell.shellPath("emoji.json") : ""
        printErrors: false
        onLoaded: { try { ln.emojis = JSON.parse(text()) } catch (e) { ln.emojis = [] } if (ln.open) ln.recompute() }
    }
    function emojiFind(q) {
        const words = q.split(/\s+/).filter(function(w) { return w !== "" })
        const out = []
        for (let i = 0; i < emojis.length; i++) {
            const e = emojis[i]
            const hay = e[1] + " " + e[3]
            let sc = 0, ok = true
            for (const w of words) {
                const at = hay.indexOf(w)
                if (at < 0) { ok = false; break }
                sc += at === 0 ? 30 : (hay.charAt(at - 1) === " " ? 15 : 2)
            }
            if (!ok) continue
            if (e[3] !== "") sc += 12                       // the ones people use most have extra words
            out.push({ s: sc - i * 0.001, e: e })
        }
        out.sort(function(a, b) { return b.s - a.s })
        return out.slice(0, 60).map(function(x) {
            const n = x.e[1]
            return { kind: "emoji", name: n.charAt(0).toUpperCase() + n.slice(1), sub: Tr.lang === "pl" ? (x.e[4] || "") : x.e[2], val: x.e[0] }
        })
    }
    function recompute() {
        if (query.indexOf(":") === 0) {
            emoWanted = true
            const eq = query.slice(1).trim().toLowerCase()
            results = emojis.length === 0 ? [] : (eq === "" ? emojis.filter(function(e) { return e[3] !== "" }).slice(0, 60).map(function(e) {
                const n = e[1]; return { kind: "emoji", name: n.charAt(0).toUpperCase() + n.slice(1), sub: Tr.lang === "pl" ? (e[4] || "") : e[2], val: e[0] } }) : emojiFind(eq))
            resetScroll()
            cur = 0
            return
        }
        const q = query.trim().toLowerCase()
        const out = []
        const list = []
        for (let i = 0; i < indexedApps.length; i++) {
            const e = indexedApps[i]
            const u = Math.min(usage[e.row.id] || 0, 30)
            const fv = favs.indexOf(e.row.id)
            const fb = fv >= 0 ? 100000 - fv : 0
            if (lay !== "spotlight" && cat !== "" && !inCat(e, cat, fv >= 0)) continue
            if (q === "") list.push({ e: e, i: i, s: u * 10 + fb })
            else { const sc = score(e.name, q, e.terms, e.comment); if (sc >= 0) list.push({ e: e, i: i, s: sc + u * 4 + (fv >= 0 ? 150 : 0) }) }
        }
        // the drawer and the side sheet before you type: the grid goes A to Z (the most used are the big icons above it)
        const az = lay !== "spotlight" && q === ""
        if (az) { freqList = list.slice().sort(function(a, b) { return b.s - a.s || a.i - b.i }).filter(function(x) { return x.s > 0 }).slice(0, 8).map(function(x) {
                      return x.e.row }) }
        if (!az) list.sort((a, b) => b.s - a.s || a.i - b.i)         // (equally good ones by their name: they came in any order)
        const c = q !== "" ? calc(query) : null
        if (c !== null) out.push({ kind: "calc", name: "= " + c, sub: Tr.t("Press Enter to copy the result"), val: c })
        // "10 km in mi", "100 usd pln": units and money (Conv.qml; the rates are fetched only when you type money)
        if (q !== "" && /^\s*-?[\d.,]/.test(query)) {
            if (Conv.looksLikeMoney(query)) Conv.ask()
            const cvr = Conv.parse(query)
            if (cvr) out.push({ kind: "calc", name: "= " + cvr.text, sub: cvr.from + "  ·  " + Tr.t("Press Enter to copy the result"), val: cvr.val })
        }
        for (let i = 0; i < list.length && (az || i < 80); i++) out.push(list[i].e.row)
        // V9.1.2: what the shell can do, and the pages of Settings ("lock", "next wallpaper", "wi-fi")
        if (q.length >= 2) {
            const dl = []
            for (const d of doDefs) {
                const nm = Tr.t(d[1]), sc = Math.max(score(nm.toLowerCase(), q), score(d[1].toLowerCase(), q), d[2] !== "" && (" " + d[2]).indexOf(" " + q) >= 0 ? 500 : -1)
                if (sc >= 400) dl.push({ s: sc, r: { kind: "do", name: nm, sub: d[4] ? Tr.t("Settings") : Tr.t("DarkShadowShell"), sym: d[0], cmd: d[3] } })
            }
            dl.sort(function(a, b) { return b.s - a.s })
            // the very name of one of them: before the apps that only have the letters somewhere
            const top = dl.length > 0 && dl[0].s >= 895 && (out.length === 0 || out[0].kind !== "app" || list[0].s < 700)
            const at = top ? out.findIndex(function(x) { return x.kind === "app" }) : -1
            const rows = dl.slice(0, 5).map(function(x) { return x.r })
            if (top) out.splice.apply(out, [at < 0 ? out.length : at, 0].concat(rows)); else rows.forEach(function(x) { out.push(x) })
        }
        // files in your home (rice-find files), after a few letters; "/" in front: only files
        const fq = query.trim().replace(/^\//, "").trim()
        if (fq === filesFor) for (let i = 0; i < files.length; i++)
            out.push({ kind: "file", name: files[i].name, sub: files[i].where, path: files[i].path, dir: files[i].dir })
        if (q !== "") out.push({ kind: "web", name: Tr.t("Search the web for") + " \"" + query.trim() + "\"", sub: "DuckDuckGo", q: query.trim() })
        if (query.trim().indexOf("/") === 0) { for (let i = out.length - 1; i >= 0; i--) if (out[i].kind !== "file") out.splice(i, 1) }
        if (q === "" && lay !== "spotlight") homeList = out
        results = out
        resetScroll()
        cur = 0
    }
    function appRow(e) { return { kind: "app", name: e.name, sub: e.genericName || e.comment || "", icon: e.icon || "", id: e.id } }
    onLayChanged: recompute()
    Timer { id: resultT; interval: 16; onTriggered: ln.recompute() }
    onQueryChanged: { resultT.restart(); fileT.restart() }

    // ---------- V4.90: Material: the filter chips, the icon style, the keys ----------
    property string cat: ""
    property var freqList: []           // Material: the apps you use most and your favorites
    onCatChanged: resultT.restart()
    readonly property var catDefs: [
        { id: "fav", name: "Favorites", sym: "star", c: [] },
        { id: "net", name: "Internet", sym: "language", c: ["Network", "WebBrowser", "Email", "Chat", "InstantMessaging"] },
        { id: "media", name: "Media", sym: "play_circle", c: ["AudioVideo", "Audio", "Video", "Music", "Player"] },
        { id: "games", name: "Games", sym: "sports_esports", c: ["Game"] },
        { id: "dev", name: "Development", sym: "code", c: ["Development", "IDE", "TextEditor"] },
        { id: "gfx", name: "Graphics", sym: "palette", c: ["Graphics", "Photography", "2DGraphics", "3DGraphics"] },
        { id: "office", name: "Office", sym: "description", c: ["Office", "Education"] },
        { id: "sys", name: "System", sym: "settings", c: ["System", "Settings", "Monitor", "PackageManager"] },
        { id: "util", name: "Utilities", sym: "handyman", c: ["Utility", "Accessories", "FileManager", "TerminalEmulator", "Archiving"] }
    ]
    function inCat(e, id, fav) {
        if (id === "fav") return fav
        let d = null
        for (let i = 0; i < catDefs.length; i++) if (catDefs[i].id === id) d = catDefs[i]
        if (!d) return true
        const c = e.categories || []
        for (let i = 0; i < c.length; i++) if (d.c.indexOf(c[i]) >= 0) return true
        return false
    }
    // the chips: All, then only those that have apps (Favorites once you have some)
    readonly property var cats: {
        const out = [{ id: "", name: "All", sym: "apps" }]
        for (let k = 0; k < catDefs.length; k++) {
            const d = catDefs[k]
            if (d.id === "fav") { if (favs.length > 0) out.push(d); continue }
            for (let i = 0; i < apps.length; i++) if (inCat(apps[i], d.id, false)) { out.push(d); break }
        }
        return out
    }
    readonly property int mcols: m3 ? m3.cols : 6
    // the grid before you type moves by rows with up and down
    readonly property bool gridNow: lay !== "spotlight" && query.trim() === ""
    function groupName(k) { return ({ calc: "Result", app: "Apps", file: "Files", web: "The web", emoji: "Emoji", do: "What the shell can do" })[k] || "" }
    function fileIcon(r) {
        const ext = (String(r.name).split(".").pop() || "").toLowerCase()
        const m = { png: "image-x-generic", jpg: "image-x-generic", jpeg: "image-x-generic", webp: "image-x-generic", gif: "image-x-generic",
                    mp4: "video-x-generic", mkv: "video-x-generic", webm: "video-x-generic", mp3: "audio-x-generic", flac: "audio-x-generic",
                    pdf: "application-pdf", zip: "package-x-generic", gz: "package-x-generic", tar: "package-x-generic",
                    sh: "text-x-script", py: "text-x-script", qml: "text-x-script" }
        return m[ext] || "text-x-generic"
    }
    // how app icons look: Edit mode > Icons (desktop.json "icons"); "auto" is the app's own picture here
    property var iconCfg: ({})
    readonly property string iLook: iconCfg.look && iconCfg.look !== "auto" ? iconCfg.look : "original"
    readonly property string iShape: iconCfg.shape && iconCfg.shape !== "auto" && iconCfg.shape !== "none" ? iconCfg.shape : ""
    // the keys of the search field (both looks)
    function keyNav(e, inp) {
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        if (resultT.running && (ctrl || (e.key >= Qt.Key_Tab && e.key <= Qt.Key_PageDown))) {
            resultT.stop()
            recompute()
        }
        const grid = gridNow, cols = mcols
        if (e.key === Qt.Key_Escape) { if (ctx || qs) { ctx = null; qs = false } else if (cat !== "" && query === "") cat = ""; else hide(); e.accepted = true }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (act > 0 && !gridNow) doAct(act); else activate(results[cur]); e.accepted = true }
        else if (ctrl && e.key === Qt.Key_D) { toggleFav(results[cur]); e.accepted = true }
        else if (lay !== "spotlight" && ctrl && e.key === Qt.Key_Tab) { const i = cats.findIndex(function(c) { return c.id === cat }); cat = cats[(i + 1) % cats.length].id; e.accepted = true }
        else if (e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier)) || (ctrl && (e.key === Qt.Key_J || e.key === Qt.Key_N))) { move(grid && e.key === Qt.Key_Down ? cols : (grid && e.key !== Qt.Key_Tab ? cols : 1)); e.accepted = true }
        else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || (ctrl && (e.key === Qt.Key_K || e.key === Qt.Key_P))) { move(grid && e.key !== Qt.Key_Backtab ? -cols : -1); e.accepted = true }
        else if (grid && e.key === Qt.Key_Right && inp.cursorPosition === inp.text.length) { move(1); e.accepted = true }
        else if (grid && e.key === Qt.Key_Left && inp.cursorPosition === 0) { move(-1); e.accepted = true }
        // while you type: right and left go through what you can do with the chosen one
        else if (!grid && e.key === Qt.Key_Right && inp.cursorPosition === inp.text.length && acts.length > 1) { act = Math.min(acts.length - 1, act + 1); e.accepted = true }
        else if (!grid && e.key === Qt.Key_Left && act > 0) { act--; e.accepted = true }
        else if (e.key === Qt.Key_PageDown) { move(grid ? cols * 3 : nlines); e.accepted = true }
        else if (e.key === Qt.Key_PageUp) { move(grid ? -cols * 3 : -nlines); e.accepted = true }
    }
    // ---------- files: asked a moment after you stop typing ----------
    property var files: []
    property string filesFor: ""
    Timer {
        id: fileT
        interval: 260
        onTriggered: {
            const fq = ln.query.trim().replace(/^\//, "").trim()
            if (fq.length < 3 && !(ln.query.trim().indexOf("/") === 0 && fq.length >= 2)) { ln.files = []; ln.filesFor = ""; return }
            if (fq === ln.filesFor) return
            if (fileP.running) { fileT.restart(); return }     // one at a time: asked again when this one is done
            fileP.want = fq
            fileP.running = true
        }
    }
    Process {
        id: fileP
        property string want: ""
        command: ["bash", "-c", "exec \"$HOME/.local/bin/rice-find\" files \"$1\" 2>/dev/null", "_", want]
        stdout: StdioCollector { onStreamFinished: {
            let l = []
            try { l = JSON.parse(text) } catch (e) { l = [] }
            if (fileP.want !== ln.query.trim().replace(/^\//, "").trim()) { fileT.restart(); return }
            ln.files = l; ln.filesFor = fileP.want
            const keep = ln.cur; ln.recompute(); ln.cur = Math.min(keep, Math.max(0, ln.results.length - 1))
        } }
    }
    Connections { target: Conv; function onRatesChanged() { if (ln.open && ln.query !== "") ln.recompute() } }
    onUsageChanged: stale = true

    // ---------- opening and closing ----------
    function show() {
        if (pre) return
        if (!visible) at = Mon.here()
        hoverAt = Qt.point(-1, -1)
        if (!visible) {
            settle()
            rest()
        }
        // Map the catcher, then the transparent launcher, before revealing the card.
        pre = true
        Qt.callLater(function() {
            if (!ln.pre) return
            ln.mapped = true
            m3.input.forceActiveFocus()
            revealT.restart()
        })
    }
    property bool pre: false
    property bool mapped: false
    Timer { id: revealT; interval: 16; onTriggered: if (ln.pre) ln.open = true }
    function hide() {
        pre = false
        mapped = false
        revealT.stop()
        open = false
    }
    // V9.1.2: back to the start once it is closed (what you used most may have changed), so the next opening only shows what
    // is there already. It read its files and made every icon again in the middle of its way in
    property bool stale: true
    function rest() {
        if (query !== "") query = ""
        if (cat !== "") cat = ""
        if (stale || resultT.running) { resultT.stop(); recompute(); stale = false }
        else { cur = 0; resetScroll() }
    }
    Timer { id: settleT; interval: 420; onTriggered: ln.show() }
    // V6.11 (issue #34): a result is picked by pointing only when the pointer really moves. The list changes under
    // a pointer that stands still while you type, and that gave hover events too, so Enter opened whatever happened
    // to be under it. hoverAt: where the pointer was last; (-1, -1) right after opening.
    property point hoverAt: Qt.point(-1, -1)
    function pointerMoved(item, m) {
        const p = item.mapToItem(null, m.x, m.y), was = hoverAt
        hoverAt = p
        if (was.x < 0) return false
        return Math.abs(p.x - was.x) + Math.abs(p.y - was.y) >= 4
    }
    function bump(id) {
        const n = Object.assign({}, usage); n[id] = (n[id] || 0) + 1; usage = n
        Quickshell.execDetached(["bash", "-c", "python3 - \"$1\" <<'PY'\nimport json, os, sys, fcntl\np = os.path.expanduser('~/.cache/rice/launcher-usage.json')\nos.makedirs(os.path.dirname(p), exist_ok=True)\nwith open(p + '.lock', 'a') as lk:\n    fcntl.flock(lk, fcntl.LOCK_EX)\n    try:\n        d = json.load(open(p))\n    except Exception:\n        d = {}\n    d[sys.argv[1]] = d.get(sys.argv[1], 0) + 1\n    t = p + '.tmp'\n    json.dump(d, open(t, 'w'))\n    os.replace(t, p)\nPY", "_", id])
    }
    function activate(r) {
        if (!r) return
        // close first (and give the keyboard back), then start the app: the new window gets the focus and the
        // launcher never stays on top of it, even if something below fails
        hide()
        try { Sfx.play("select") } catch (e) { }
        try {
            if (r.kind === "app") { const e = entryOf(r.id); if (e) e.execute(); bump(r.id) }
            else if (r.kind === "calc") Quickshell.execDetached(["bash", "-c", "printf %s \"$1\" | wl-copy", "_", r.val])
            // an emoji: on the clipboard, then typed into the window you were in (wtype, when it is here)
            else if (r.kind === "emoji") Quickshell.execDetached(["bash", "-c", "printf %s \"$1\" | wl-copy; command -v wtype >/dev/null 2>&1 && { sleep 0.25; wtype -s 120 -- \"$1\"; }", "_", r.val])
            else if (r.kind === "web") Quickshell.execDetached(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(r.q)])
            else if (r.kind === "do") Quickshell.execDetached(["bash", "-c", "sleep 0.2; PATH=\"$HOME/.local/bin:$PATH\"; " + r.cmd])
            else if (r.kind === "file") Quickshell.execDetached(["xdg-open", r.path])
        } catch (e) { console.warn("launcher: could not start " + r.name + ": " + e) }
    }
    // ---------- V9.1.2: what you can do with the chosen one (the card on the right; the right arrow goes through it) ----------
    property int act: 0
    readonly property var acts: {
        const r = results.length > cur ? results[cur] : null, o = []
        if (!r || !open) return o
        if (r.kind === "app") {
            o.push({ sym: "open_in_new", name: Tr.t("Open"), k: "open" })
            const e = entryOf(r.id), l = e && e.actions ? e.actions : []
            for (let i = 0; i < l.length && i < 4; i++) o.push({ sym: "bolt", name: String(l[i].name), k: "entry", id: String(l[i].id) })
            o.push({ sym: "star", name: isFav(r.id) ? Tr.t("Remove from favorites") : Tr.t("Add to favorites"), k: "fav" })
            o.push({ sym: "keep", name: onDock(r) ? Tr.t("Unpin from the dock") : Tr.t("Pin to the dock"), k: "pin" })
            o.push({ sym: "visibility_off", name: Tr.t("Hide it from the launcher"), k: "hide" })
        } else if (r.kind === "file") {
            o.push({ sym: "open_in_new", name: Tr.t("Open"), k: "open" }, { sym: "folder_open", name: Tr.t("Open its folder"), k: "dir" }, { sym: "content_copy", name: Tr.t("Copy its path"), k: "path" })
            if (/\.(png|jpe?g|webp|gif|bmp)$/i.test(r.name)) o.push({ sym: "wallpaper", name: Tr.t("Use as wallpaper"), k: "wall" })
        } else o.push({ sym: r.kind === "calc" ? "content_copy" : r.kind === "emoji" ? "keyboard" : r.kind === "web" ? "travel_explore" : "play_arrow",
                        name: r.kind === "calc" ? Tr.t("Copy") : r.kind === "emoji" ? Tr.t("Type it") : r.kind === "web" ? Tr.t("Search") : Tr.t("Do it"), k: "open" })
        return o
    }
    function doAct(i) {
        const a = acts[i], r = results[cur]
        if (!a || !r) return
        if (a.k === "open") activate(r)
        else if (a.k === "fav") toggleFav(r)
        else if (a.k === "pin") { togglePin(r); Sfx.play("click") }
        else if (a.k === "hide") { const id = appId(r); Sfx.play("click"); hiddenApps = hiddenApps.concat([id]); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-startup", "hide", id]); recompute() }
        else if (a.k === "entry") { hide(); const e = entryOf(r.id), x = e && e.actions ? e.actions.find(function(y) { return String(y.id) === a.id }) : null; if (x) { x.execute(); bump(r.id) } }
        else if (a.k === "dir") { hide(); Quickshell.execDetached(["xdg-open", r.dir && typeof r.dir === "string" ? r.dir : r.path.replace(/\/[^\/]*$/, "")]) }
        else if (a.k === "path") { hide(); Quickshell.execDetached(["bash", "-c", "printf %s \"$1\" | wl-copy", "_", r.path]) }
        else if (a.k === "wall") { hide(); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-walls", "set", r.path]) }
    }
    // [sign, name, more words (English and Polish), command, a page of Settings]
    readonly property var doDefs: [
        ["lock", "Lock", "screen zablokuj ekran blokada", "rice-lock now"], ["bedtime", "Suspend", "sleep uspij spij", "rice-services session suspend"],
        ["restart_alt", "Restart the computer", "reboot restart uruchom ponownie zrestartuj", "rice-services session reboot"], ["power_settings_new", "Shut down", "poweroff off wylacz komputer zamknij", "rice-services session poweroff"],
        ["logout", "Log out", "exit wyloguj", "rice-services session logout"],
        ["screenshot_region", "Take a screenshot", "print zrzut ekranu screen snip", "rice-hotcorner shot region"], ["videocam", "Record the screen", "video nagraj nagrywanie ekranu", "rice-hotcorner record region"],
        ["translate", "Translate the screen", "przetlumacz ekran tlumaczenie lens", "rice-lens"], ["vpn_key", "VPN on or off", "siec polaczenie wlacz wylacz", "rice-vpn toggle"],
        ["brightness_5", "Soft white", "flashbang miekka biel jasnosc oczy", "hypr-set soft toggle"], ["wallpaper", "Change the wallpaper", "background tapeta tapety", "rice-dashboard wallpaper"],
        ["calendar_month", "Calendar", "the day month holidays kalendarz miesiac dzien swieta", "rice-dashboard day"], ["monitoring", "System", "system cpu ram task manager procesy zuzycie menedzer zadan", "rice-dashboard monitor"],
        ["light_mode", "Dark or light", "theme mode tryb ciemny jasny motyw", "rice-tone toggle"], ["shuffle", "Next wallpaper", "random nastepna tapeta losowa", "rice-walls next"],
        ["widgets", "Edit the desktop", "widgets edit mode widzety edytuj pulpit", "desktop-set edit on"], ["sports_esports", "Gaming mode", "game tryb gry", "rice-effects gaming toggle"],
        ["speed", "Performance overlay", "fps hud nakladka wydajnosc", "rice-hud toggle perf"], ["dock_to_right", "Game panel", "gaming hub pasek panel gier", "rice-gamebar"],
        ["do_not_disturb_on", "Do not disturb", "dnd silent nie przeszkadzac", "rice-cc dnd toggle"], ["content_paste", "Clipboard", "copy schowek historia", "rice-clip toggle"],
        ["mood", "Emoji", "smile buzki", "rice-emoji"], ["keyboard", "All the keys", "keybinds shortcuts skroty klawisze", "rice-keymap show"], ["grid_view", "Task view", "workspaces overview okna przeglad", "rice-taskview overview"],
        ["settings", "Settings", "preferences ustawienia opcje", "rice-settings 0", true], ["toolbar", "Bar", "panel top pasek", "rice-settings 2", true], ["search", "Launcher", "menu apps", "rice-settings 7", true],
        ["palette", "Color theme", "colours kolory motyw", "rice-settings 8", true], ["blur_on", "Glass & blur", "transparency rozmycie przezroczystosc szklo", "rice-settings 13", true], ["style", "Themes", "motywy style", "rice-settings 34", true],
        ["notifications", "Notifications", "powiadomienia", "rice-settings 10", true], ["lock_clock", "Lock screen", "ekran blokady styl hasło haslo", "rice-settings 11", true], ["hourglass", "When you're away", "bezczynnosc bezczynność idle sleep screensaver wygaszacz", "rice-settings 64", true], ["login", "Login screen", "sddm ekran logowania", "rice-settings 65", true], ["rocket_launch", "Boot animation", "plymouth animacja startu bootowanie splash logo", "rice-settings 66", true], ["widgets", "Widgets", "widzety", "rice-settings 12", true],
        ["dock_to_bottom", "Dock", "dok", "rice-settings 14", true], ["animation", "Motion", "animations animacje ruch", "rice-settings 20", true], ["text_fields", "Fonts", "czcionki", "rice-settings 19", true],
        ["monitor", "Monitors", "display screen resolution ekrany monitory", "rice-settings 28", true], ["keyboard", "Keyboard", "layout klawiatura uklad", "rice-settings 23", true], ["keyboard_command_key", "Keybinds", "shortcuts skroty", "rice-settings 30", true],
        ["translate", "Languages", "jezyk", "rice-settings 31", true], ["system_update_alt", "Update Center", "aktualizacja aktualizacje upgrade", "rice-settings 35", true], ["construction", "Tools", "calculator timer notes whiteboard autoclicker narzedzia kalkulator minutnik tablica", "rice-settings 69", true], ["rocket_launch", "Apps and startup", "default autostart domyslne aplikacje", "rice-settings 70", true], ["smartphone", "Phone", "android kde connect telefon", "rice-settings 71", true], ["accessibility_new", "Ease of use", "accessibility contrast zoom magnifier dostepnosc kontrast lupa", "rice-settings 72", true], ["undo", "Changes", "undo history cofnij zmiany historia", "rice-settings 73", true], ["timelapse", "Screen time", "usage limit czas przed ekranem limity", "rice-settings 45", true], ["instant_mix", "Equalizer", "eq bass sound korektor bas dzwiek", "rice-settings 1", true], ["info", "About", "o systemie informacje", "rice-settings 17", true]
    ]
    function move(d) { if (results.length > 0) cur = Math.max(0, Math.min(results.length - 1, cur + d)) }

    // ---------- V4.87: a menu on the right click (open, favorite, pin to the dock) and quick settings (the gear) ----------
    property var ctx: null              // { r, x, y }
    property bool qs: false
    function menuFor(r, p) { if (r) { qs = false; ctx = { r: r, x: p.x, y: p.y } } }
    function setv(k, v) {
        // shown at once (as a number or a yes/no, like rice-rofi state gives them back)
        const x = v === "true" ? true : v === "false" ? false : (typeof v === "string" && /^[0-9.]+$/.test(v) ? Number(v) : v)
        const n = JSON.parse(JSON.stringify(rs)); n[k] = x; rs = n
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-rofi\" set \"$1\" \"$2\"", "_", k, String(v)])
    }
    // the dock's pinned apps (desktop.json), to pin and unpin from here
    property var dockApps: []
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/desktop.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const j = JSON.parse(text()); ln.dockApps = j.dock && j.dock.apps ? j.dock.apps : []; ln.iconCfg = j.icons || ({}) } catch (e) { } }
    }
    function appId(r) { return r && r.kind === "app" ? (r.id || "").replace(/\.desktop$/, "") : "" }
    // V7.0 (issue #21): the results keep the app's id, name and icon, never its DesktopEntry. Quickshell deletes the
    // entries when the desktop files are read again, and a binding that read a dead one crashed the whole shell
    // (QObjectWrapper::wrap). The entry is looked up when the app is started
    function entryOf(id) {
        const all = DesktopEntries.applications.values
        for (let i = 0; i < all.length; i++) if (all[i].id === id) return all[i]
        return DesktopEntries.heuristicLookup((id || "").replace(/\.desktop$/, ""))
    }
    function onDock(r) { return dockApps.indexOf(appId(r)) >= 0 }
    function togglePin(r) {
        const id = appId(r), on = onDock(r)
        if (!id) return
        dockApps = on ? dockApps.filter(function(x) { return x !== id }) : dockApps.concat([id])
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" \"$1\" \"$2\"", "_", on ? "dock-unpin" : "dock-pin", id])
    }

    Process {
        id: rsProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-rofi\" state 2>/dev/null"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { ln.rs = JSON.parse(text) } catch (e) { console.warn("launcher: bad rice-rofi state") } } }
    }
    // the launcher settings are re-read as soon as Settings > Launcher changes them, not only when it opens
    Trigger { path: Quickshell.env("HOME") + "/.config/rice/rofi.json"; every: 3000
        onContent: function(t) { if (!rsProc.running) rsProc.running = true } }
    Process {
        id: usageProc
        running: true
        command: ["bash", "-c", "cat \"$HOME/.cache/rice/launcher-usage.json\" 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { ln.usage = JSON.parse(text); if (!ln.pre && !ln.visible) Qt.callLater(ln.rest) } catch (e) { } } }
    }
    // rice-launch writes a line into this file: open it, or close it when it is already open
    Trigger { name: "launcher-open"; fresh: true; onFired: function(o) { if (ln.pre) ln.hide(); else ln.show() } }

    // ---------- window ----------
    visible: mapped || open || (m3.t > 0.005 && !closeT.done)
    onVisibleChanged: if (!visible) Qt.callLater(function() { if (!ln.visible && !ln.pre) ln.rest() })
    // if the closing animation ever stalls (the compositor sent no frames for a moment), it still goes away
    Timer { id: closeT; property bool done: false; interval: 900; running: !open; onRunningChanged: if (running) done = false; onTriggered: done = true }
    // V9.1.3: (the timer is still "done" from the last time: the window went away and came back at the start of every close)
    Connections { target: ln; function onOpenChanged() { if (ln.open) closeT.done = false } }
    // niri: blur behind the card (Hyprland blurs this layer with its own rule)
    NiriBlur { win: ln; items: [ln.box, ctxM] }
    readonly property Item box: m3.card
    color: "transparent"
    // V9.1.2: one piece with the bar (Flow, Floating, Notch; Settings > Launcher > Grows out of the bar): it starts right at the bar's edge
    readonly property bool atBarEdge: !!bar && where === (bar.atBottom ? "bottom" : "top")
    readonly property bool onFlow: !other && atBarEdge && bar.roots && bar.on && !bar.vertical && rs.from_bar !== false
                                   && lay !== "side" && !Wm.fullOn(screen)
    // (it does not change its mind while it is on the screen)
    property bool hug: false
    property bool up: false
    property color hugFill: bar ? bar.flowFill : "#141414"
    function settle() {
        hug = onFlow && bar.shownBar
        up = hug ? bar.atBottom : where === "bottom"
        atTop = sidew || (!up && (hug || where === "top"))
        atEnd = sidew || (up && (hug || where === "bottom"))
        edge = hug ? bar.pourEdge : sidew ? 0 : 58
    }
    onOnFlowChanged: if (!visible) settle()
    onWhereChanged: if (!visible) settle()
    onSidewChanged: if (!visible) settle()
    // V10: its settings are there from the first moment: what it is asked for below comes a little later, and the first time it
    // opened in the middle as the Drawer, whatever you had chosen (and the Side sheet was cut off)
    FileView { id: rsF; path: Quickshell.env("HOME") + "/.config/rice/rofi.json"; blockLoading: true; printErrors: false }
    Component.onCompleted: { try { const j = JSON.parse(rsF.text()); if (j && !rs.layout) rs = j } catch (e) { } settle() }
    readonly property int padX: 26
    readonly property int padY: 12
    readonly property int padEdge: hug ? 0 : (Fest.launcher && Fest.caps ? 10 : 6)
    // the window is as big as the card, not as the screen: every frame drew and blurred all of the screen before
    readonly property bool sidew: lay === "side"
    property bool atTop: false
    property bool atEnd: false
    anchors { left: ln.sidew; top: ln.atTop; bottom: ln.atEnd }
    property real edge: 58
    margins { top: ln.edge; bottom: ln.edge }
    // where it lies on the screen
    readonly property rect spot: { const w = screen ? screen.width : 1920, h = screen ? screen.height : 1080, c = m3.cw, f = m3.fullMax
        return sidew ? Qt.rect(0, 0, c + padX, h) : Qt.rect((w - c) / 2, atTop ? edge + padEdge : atEnd ? h - edge - padEdge - f : (h - f) / 2 - 20, c, f + 20) }
    implicitWidth: m3.cw + 2 * padX
    implicitHeight: sidew ? 400 : m3.fullMax + padEdge + 34          // (a side sheet is as tall as the screen anyway)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-launcher"
    WlrLayershell.keyboardFocus: mapped ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea { anchors.fill: parent; onClicked: ln.away() }
    function away() { if (ctx || qs) { ctx = null; qs = false } else hide() }

    LauncherM3 { id: m3; ln: ln; pal: lpal }

    property bool noScroll: false
    function resetScroll() { if (m3) m3.reset() }
    onCurChanged: { act = 0; if (!noScroll) m3.follow() }
    onResultsChanged: act = 0

    // ---------- the right-click menu ----------
    Rectangle {
        id: ctxM
        visible: ln.ctx !== null
        width: 232
        height: ctxC.implicitHeight + 12
        x: ln.ctx ? Math.min(ln.width - width - 8, ln.ctx.x) : 0
        y: ln.ctx ? Math.max(4, Math.min(ln.height - height - 8, ln.ctx.y)) : 0
        radius: Look.sq ? 0 : Look.rk * (22)
        color: ln.col(ln.th.bg, Math.min(1, ln.alpha + 0.12))
        border.width: 1; border.color: ln.col(ln.th.bd)
        MouseArea { anchors.fill: parent }
        Column {
            id: ctxC
            x: 6; y: 6
            width: parent.width - 12
            readonly property var r: ln.ctx ? ln.ctx.r : null
            readonly property bool app: !!(r && r.kind === "app")
            LItem { sym: "open_in_new"; glyph: "\uf35d"; text: Tr.t("Open"); onPicked: { const r = ctxC.r; ln.ctx = null; ln.activate(r) } }
            LItem { visible: ctxC.app; sym: "star"; glyph: "\uf005"; text: ctxC.app && ln.isFav(ctxC.r.id) ? Tr.t("Remove from favorites") : Tr.t("Add to favorites")
                onPicked: { ln.toggleFav(ctxC.r); ln.ctx = null } }
            LItem { visible: ctxC.app; sym: "keep"; glyph: "\uf08d"; text: ctxC.app && ln.onDock(ctxC.r) ? Tr.t("Unpin from the dock") : Tr.t("Pin to the dock")
                onPicked: { ln.togglePin(ctxC.r); ln.ctx = null } }
            LItem { visible: !!(ctxC.r && ctxC.r.kind === "file"); sym: "folder_open"; glyph: "\uf07c"; text: Tr.t("Open its folder")
                onPicked: { Quickshell.execDetached(["xdg-open", ctxC.r.dir]); ln.ctx = null; ln.hide() } }
        }
    }

    // ---------- quick settings (the gear) ----------
    Rectangle {
        id: qsP
        visible: ln.qs && ln.open
        width: 300
        height: qsC.implicitHeight + 28
        x: Math.max(8, ln.box.x + ln.box.width - width - 14)
        y: Math.max(4, Math.min(ln.height - height - 8, ln.box.y + 78))
        radius: Look.sq ? 0 : Look.rk * (28)
        color: ln.col(ln.th.bg, Math.min(1, ln.alpha + 0.12))
        border.width: 1; border.color: ln.col(ln.th.bd)
        opacity: visible ? 1 : 0
        MouseArea { anchors.fill: parent }
        Column {
            id: qsC
            x: 14; y: 14
            width: parent.width - 28
            spacing: 12
            DText { text: Tr.t("Launcher"); font.family: ln.ff; font.pixelSize: 16; font.weight: Font.DemiBold; color: ln.col(ln.th.fg) }
            LSeg { title: Tr.t("Style"); value: ln.lay; opts: [["drawer", Tr.t("Drawer")], ["spotlight", Tr.t("Spotlight")], ["side", Tr.t("Side sheet")]]
                onChosen: function(v) { ln.setv("layout", v) } }
            LSeg { visible: ln.lay !== "side" && ln.atBarEdge && ln.bar.roots; title: Tr.t("Grows out of the bar"); value: ln.rs.from_bar !== false ? "on" : "off"; opts: [["on", Tr.t("Yes")], ["off", Tr.t("No")]]
                onChosen: function(v) { ln.hide(); ln.setv("from_bar", v === "on" ? "true" : "false"); settleT.restart() } }
            LSeg { visible: ln.lay !== "side"; title: Tr.t("Position"); value: ln.where; opts: [["top", Tr.t("Top")], ["center", Tr.t("Center")], ["bottom", Tr.t("Bottom")]]
                onChosen: function(v) { ln.setv("position", v) } }
            LSeg { title: Tr.t("Icons"); value: ln.icons ? "on" : "off"; opts: [["on", Tr.t("Shown")], ["off", Tr.t("Hidden")]]
                onChosen: function(v) { ln.setv("icons", v === "on" ? "true" : "false") } }
            LStep { title: Tr.t("Rows"); value: ln.nlines; lo: 3; hi: 14; step: 1; onPick: function(v) { ln.setv("lines", v) } }
            LStep { title: Tr.t("Width"); value: ln.rs.width || 620; lo: 360; hi: 1200; step: 40; unit: " px"; onPick: function(v) { ln.setv("width", v) } }
            LStep { title: Tr.t("See-through"); value: Math.round((1 - ln.alpha) * 100); lo: 0; hi: 70; step: 5; unit: " %"
                onPick: function(v) { ln.setv("opacity", (1 - v / 100).toFixed(2)) } }
            LItem { sym: "settings"; glyph: "\uf013"; text: Tr.t("All launcher settings")
                onPicked: { ln.hide(); Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-settings\" 7"]) } }
        }
    }

    component LItem: Rectangle {
        id: li
        property string sym: ""
        property string glyph: ""
        property string text: ""
        signal picked()
        width: parent ? parent.width : 200
        height: visible ? 40 : 0
        radius: Look.sq ? 0 : Look.rk * (14)
        color: lim.containsMouse ? ln.col(ln.th.alt) : "transparent"
        MIcon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: li.sym; glyph: li.glyph; size: 17; color: ln.col(ln.th.dim) }
        DText { x: 42; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 50; elide: Text.ElideRight
            text: li.text; font.family: ln.ff; font.pixelSize: 13; color: ln.col(ln.th.fg) }
        MouseArea { id: lim; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: li.picked() }
    }
    component LSeg: Column {
        id: ls
        property string title: ""
        property string value: ""
        property var opts: []
        signal chosen(string v)
        width: parent ? parent.width : 260
        spacing: 6
        DText { text: ls.title; font.family: ln.ff; font.pixelSize: 12; color: ln.col(ln.th.dim) }
        Rectangle {
            width: parent.width; height: 36; radius: Look.sq ? 0 : Look.rk * (18)
            color: ln.col(ln.th.alt)
            Row {
                anchors.fill: parent; anchors.margins: 3
                Repeater {
                    model: ls.opts
                    Rectangle {
                        id: so
                        required property var modelData
                        readonly property bool on: modelData[0] === ls.value
                        width: (ls.width - 6) / ls.opts.length; height: 30; radius: Look.sq ? 0 : Look.rk * (15)
                        color: on ? ln.col(ln.th.sel) : (som.containsMouse ? ln.col(ln.th.bg, 0.5) : "transparent")
                        Behavior on color { ColorAnimation { duration: 140 } }
                        DText { anchors.centerIn: parent; text: so.modelData[1]; font.family: ln.ff; font.pixelSize: 12
                            font.weight: so.on ? Font.DemiBold : Font.Normal; color: so.on ? ln.col(ln.th.selfg) : ln.col(ln.th.fg) }
                        MouseArea { id: som; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ls.chosen(so.modelData[0]) }
                    }
                }
            }
        }
    }
    component LStep: Item {
        id: lst
        property string title: ""
        property int value: 0
        property int lo: 0
        property int hi: 10
        property int step: 1
        property string unit: ""
        signal pick(int v)
        width: parent ? parent.width : 260
        height: 36
        DText { anchors.verticalCenter: parent.verticalCenter; text: lst.title; font.family: ln.ff; font.pixelSize: 13; color: ln.col(ln.th.fg) }
        Row {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater {
                model: [-1, 0, 1]
                Item {
                    id: sb
                    required property int modelData
                    width: modelData === 0 ? 64 : 32; height: 32
                    Rectangle {
                        visible: sb.modelData !== 0
                        anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (16)
                        color: sbm.containsMouse ? ln.col(ln.th.sel) : ln.col(ln.th.alt)
                        opacity: (sb.modelData < 0 ? lst.value > lst.lo : lst.value < lst.hi) ? 1 : 0.35
                        MIcon { anchors.centerIn: parent; name: sb.modelData < 0 ? "remove" : "add"; glyph: sb.modelData < 0 ? "\uf068" : "\uf067"; size: 15
                            color: sbm.containsMouse ? ln.col(ln.th.selfg) : ln.col(ln.th.fg) }
                        MouseArea { id: sbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: lst.pick(Math.max(lst.lo, Math.min(lst.hi, lst.value + sb.modelData * lst.step))) }
                    }
                    DText { visible: sb.modelData === 0; anchors.centerIn: parent; text: lst.value + lst.unit; font.family: ln.ff; font.pixelSize: 13; color: ln.col(ln.th.fg) }
                }
            }
        }
    }

}
