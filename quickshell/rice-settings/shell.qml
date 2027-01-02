// V9.2.1: every window keeps a sheet for small pictures as big as the screen (32 MB on a 4K one), nearly empty: 2 MB do
//@ pragma Env QSG_ATLAS_WIDTH=1024
//@ pragma Env QSG_ATLAS_HEIGHT=512
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
FloatingWindow {
    id: win
    signal languageApplied(string code)
    function chooseLanguage(code) { languageChoice.pick(code) }
    // never translated: Hyprland and niri find the window by this title (its blur, size and floating rules)
    title: "Rice Settings"
    // about half of a 1080p screen, a little bigger on bigger screens, never more than fits
    readonly property var scr0: Quickshell.screens && Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property int sw0: scr0 ? scr0.width : 1920
    readonly property int sh0: scr0 ? scr0.height : 1080
    implicitWidth: Prefs.winW(sw0, Prefs.size)
    implicitHeight: Prefs.winH(sh0, Prefs.size)
    // While the size changes the window is pinned to it for a moment (Hyprland keeps a floating window inside these limits)
    property bool pin: false
    minimumSize: pin ? Qt.size(implicitWidth, implicitHeight) : Qt.size(0, 0)
    maximumSize: pin ? Qt.size(implicitWidth, implicitHeight) : Qt.size(16384, 16384)
    // A floating window cannot resize itself on Wayland, only Hyprland can. rice-settings-size asks it and checks the result.
    property bool sizeAgain: false
    function applySize() {
        pin = true
        unpin.restart()
        if (sizer.running) sizeAgain = true; else sizer.running = true
    }
    Process {
        id: sizer
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-settings-size\" \"$1\" \"$2\" >/dev/null 2>&1 || true", "_", String(win.implicitWidth), String(win.implicitHeight)]
        onExited: if (win.sizeAgain) { win.sizeAgain = false; running = true }
    }
    Timer { id: unpin; interval: 1200; onTriggered: win.pin = false }
    Timer { interval: 600; running: true; onTriggered: win.applySize() }
    Timer { id: sizeSoon; interval: 120; onTriggered: win.applySize() }
    Connections { target: Prefs; function onSizeChanged() { sizeSoon.restart() } }
    color: "transparent"
    // RICE_SETTINGS_HIDDEN=1 (rice-settings preload, at login): it starts hidden and waits, so the first opening is
    // instant too
    readonly property bool startHidden: Quickshell.env("RICE_SETTINGS_HIDDEN") === "1"
    visible: !startHidden
    property bool keepReady: Quickshell.env("RICE_SETTINGS_KEEP") === "1"
    property bool parked: false
    function park(mark) {
        if (!keepReady) {
            Qt.callLater(quitWhenReady)
            return
        }
        parked = true
        if (flat) parkT.restart()
        if (mark !== false) Quickshell.execDetached(["bash", "-c", ": > \"$HOME/.cache/rice/settings-parked\""])
    }
    function working() {
        const pages = pagesHolder.children
        for (const slot of pages) if (slot.working && slot.working()) return true
        return false
    }
    function quitWhenReady() {
        if (visible || keepReady) return
        if (working()) quitT.restart()
        else Qt.quit()
    }
    Timer { id: quitT; interval: 250; onTriggered: win.quitWhenReady() }
    // closed for a while after a walk through many pages: a new, fresh one takes its place and waits (what the pages
    // had loaded is not all given back by a running program). Not while a page still works on something
    property var been: ({})
    readonly property bool told: { Prefs.win = win; return true }
    Timer {
        id: freshT; interval: 120000
        onTriggered: {
            if (win.visible || Object.keys(win.been).length < 4) return
            if (win.working()) { freshT.restart(); return }
            Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-settings\" park; sleep 0.5; exec \"$HOME/.local/bin/rice-settings\" preload"])
        }
    }
    onVisibleChanged: {
        Prefs.shown = visible
        if (visible) { freshT.stop(); parkT.stop(); quitT.stop() } else if (keepReady) freshT.restart()
        if (!visible) park()
        else if (parked || startHidden) {
            parked = false
            Quickshell.execDetached(["bash", "-c", "rm -f \"$HOME/.cache/rice/settings-parked\""])
            sizeSoon.restart()
            // it may have waited a long time: what the pages show is read again
            hrefresh.restart()
        }
    }
    Timer { id: parkT; interval: 60000; onTriggered: { Quickshell.execDetached(["bash", "-c", "rm -f \"$HOME/.cache/rice/settings-parked\""]); Qt.quit() } }
    // "TIME PAGE" opens it (on that page; "-" keeps the page), "TIME hide" closes it
    property string lastShow: (Quickshell.env("RICE_SETTINGS_BASELINE") || "").trim()
    property bool showPrimed: Quickshell.env("RICE_SETTINGS_KEEP") === "0" || keepReady
    function showReq(t) {
        t = (t || "").trim()
        if (!showPrimed) { showPrimed = true; lastShow = t; return }
        if (t === "" || t === lastShow) return
        lastShow = t
        const w = t.split(/\s+/)
        if (w[1] === "hide") { visible = false; return }
        let n = parseInt(w[1])
        if (n === 3 || n === 45) n = 2          // Bar layout and Bar styles are on the Bar page now
        if (!isNaN(n) && n >= 0 && n < pages.length && pages[n].name !== "") page = n
        visible = true
    }
    // V9.2.0: somebody looks after this window. It says every second that it is alive; when it is silent for eight, it hangs:
    // rice-settings watch writes down where it stands, closes it and opens a new one (before, only the system could end it)
    Process {
        id: watchP
        property bool background: true
        running: win.visible && Quickshell.env("RICE_SETTINGS_NOWATCH") !== "1"
        stdinEnabled: true
        command: [win.home + "/.local/bin/rice-settings", "watch", String(Quickshell.processId)]
    }
    Timer { interval: 1000; repeat: true; running: watchP.running; onTriggered: watchP.write(win.page + "\n") }
    // which Settings answers settings-show (rice-settings checks it is this one, not an older version still open)
    Process { running: true; command: ["bash", "-c", "mkdir -p \"$HOME/.cache/rice\"; echo \"$PPID\" > \"$HOME/.cache/rice/settings-pid\""] }
    FileView {
        path: win.home + "/.cache/rice/settings-show"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: win.showReq(text())
        onLoadFailed: win.showPrimed = true
    }

    readonly property string home: Quickshell.env("HOME")
    // the tour is on: the rest of the screen goes dark (dimWin below)
    property bool tourOn: false
    function startTour() { page = 0; tour.start() }

    function closeNow() { visible = false }
    property string lastQuery: ""
    // a page was let go (PageSlot.qml): its memory is given back once things are calm
    function freed() { gcT.restart() }
    Timer { id: gcT; interval: 1200; onTriggered: gc() }

    // ---------- search: every setting on every page, found by its name, its section, its page or its text ----------
    property var results: []
    property int searchSel: 0
    // V9.4.1: what can be found is written down (search.json, made by tests/search-index.py). The first letter you typed used
    // to make all sixty pages at once to look into them: half a gigabyte of memory, and Settings stood still while they came
    // and again twenty seconds later, when they went
    property var searchIndex: []
    Connections { target: I18n; function onLangChanged() { win.searchIndex = [] } }
    FileView { id: searchF; path: ""; printErrors: false; blockLoading: true }
    readonly property var synonyms: ({
        colour: ["color"], colors: ["color", "theme", "scheme"],
        glass: ["glass", "blur"], frosted: ["glass", "blur"], transparent: ["opacity", "transparency"], transparency: ["opacity", "transparency"], seethrough: ["opacity"],
        round: ["rounding", "radius", "round"], corners: ["rounding", "corner"], lock: ["lock", "idle"],
        sound: ["sound", "sfx", "volume"], sounds: ["sound", "sfx"], sfx: ["sound", "sfx"], music: ["music", "welcome"],
        volume: ["volume", "sound"], mouse: ["cursor", "pointer"], pointer: ["cursor", "pointer"], font: ["font", "text"],
        fonts: ["font"], gap: ["gaps", "gap"], anim: ["animation"], animations: ["animation"], notification: ["notification", "popup"],
        popup: ["popup", "notification"], popups: ["popup", "notification"], keyboard: ["keybind", "bind", "key", "layout", "keyboard"],
        shortcut: ["keybind", "bind", "shortcut"], shortcuts: ["keybind", "bind"], screen: ["screen", "monitor", "display"],
        keybind: ["keybinds", "keys"], keybinds: ["keybinds", "keys"], hotkey: ["keybinds", "keys"], hotkeys: ["keybinds", "keys"],
        terminal: ["terminal", "shell"], kitty: ["terminal"], foot: ["terminal"], alacritty: ["terminal"], ghostty: ["terminal"],
        neofetch: ["fastfetch"], fetch: ["fastfetch"], zsh: ["shell"], bash: ["shell"], fish: ["shell"], prompt: ["shell"],
        monitor: ["monitor", "screen", "display"], dark: ["dark", "black", "theme"], wallpaper: ["wallpaper", "background"],
        background: ["background", "wallpaper"], top: ["top", "position"], bottom: ["bottom", "position"],
        place: ["position"], where: ["position"], size: ["size", "width", "height", "scale"], big: ["size", "scale"],
        speed: ["speed", "animation"], fast: ["speed"], slow: ["speed", "light", "performance"], lag: ["light", "performance"], laggy: ["light", "performance"], performance: ["light", "performance"], power: ["power", "battery"], wifi: ["wi-fi", "wifi", "network"],
        launcher: ["launcher", "apps"], rofi: ["launcher"], record: ["record", "recorder", "recording"], recording: ["record", "recorder"], video: ["record", "recorder", "video"], desktop: ["widgets", "widget"], widget: ["widgets", "widget"], hide: ["auto-hide", "hide"], apps: ["apps", "rofi", "dock"], game: ["gaming"], games: ["gaming"], layout: ["layout", "keyboard"], color: ["color", "role", "theme"], switch: ["switch", "icons"], slider: ["slider", "thickness"], wavy: ["wavy", "progress"], spring: ["spring", "motion"],
        minimal: ["minimal"], minimalist: ["minimal"], square: ["minimal", "square"], frame: ["minimal", "frame"], border: ["minimal", "frame", "border"], borders: ["minimal", "frame", "border"], dwm: ["minimal"], lilith: ["minimal"], flat: ["minimal", "flat"]
    })
    function plain(s) { return (s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/\u0142/g, "l").replace(/\u00df/g, "ss") }
    function buildIndex() {
        const out = []
        for (let i = 0; i < pages.length; i++) {
            // only pages you can go to: one that is gone, or in no group of the rail, is never found
            const n = pages[i].name
            if (n === "" || (i !== 0 && !navTree.some(g => g.pages && g.pages.indexOf(i) >= 0))) continue
            out.push({ page: i, label: I18n.t(n), section: "", desc: I18n.t("Page"), pageName: I18n.t(n), kind: "page" })
        }
        const here = {}
        for (const e of out) here[e.page] = e.pageName
        try {
            if (searchF.path === "") searchF.path = Quickshell.shellDir + "/search.json"
            // [page, name, section, line under it, "section" or "row"], in English
            for (const r of JSON.parse(searchF.text())) if (here[r[0]] !== undefined)
                out.push({ page: r[0], label: I18n.t(r[1]), section: r[2] ? I18n.t(r[2]) : "", desc: r[3] ? I18n.t(r[3]) : "", pageName: here[r[0]], kind: r[4] || "row" })
        } catch (e) { console.log("search.json: " + e) }
        // as it is typed: small letters, without the marks ("glosnosc" finds "Głośność"), and the English name finds it too
        for (const e of out) { e.L = plain(e.label); e.S = plain(e.section); e.P = plain(e.pageName); e.D = plain(e.desc); e.E = plain(I18n.en(e.label)) }
        searchIndex = out
    }
    // the settings of one page, as they stand there now: call back(name, section, line under it, kind, item) until it says true
    function eachSetting(slot, back) {
        const ctx = { section: "" }
        const walk = function(it) {
            for (const c of (it.children || [])) {
                if (c.objectName === "noindex") continue      // a greeting is not a setting
                if (c.sub !== undefined && c.text !== undefined && c.topPadding !== undefined && typeof c.text === "string") {
                    ctx.section = c.text
                    if (c.text.length && back(c.text, "", c.sub || "", "section", c)) return true
                    continue
                }
                if (c.reserved !== undefined && c.label !== undefined && typeof c.label === "string" && c.label.length) {
                    if (back(c.label, ctx.section, c.desc || "", "row", c)) return true
                    continue
                }
                // a heading made with a plain title text: it names the section too
                if (c.kind === "title" && typeof c.text === "string" && c.text.length > 1 && c.text.length < 40 && c.font && c.font.pixelSize >= 15) { ctx.section = c.text; continue }
                // a setting with its own layout (like the clock fonts): its 14 px name counts too
                if (c.kind === "body" && typeof c.text === "string" && c.font && c.font.pixelSize === 14 && !c.font.bold
                        && c.text.length > 2 && c.text.length < 40 && c.text.indexOf("<") < 0 && back(c.text, ctx.section, "", "row", it)) return true
                if (walk(c)) return true
            }
            return false
        }
        walk(slot)
    }
    function slotOf(n) { const l = pagesHolder.children; for (let i = 0; i < l.length; i++) if (l[i].idx === n) return l[i]; return null }
    function runSearch(q) {
        lastQuery = q
        q = plain(q.trim())
        searchSel = 0
        if (!q.length) { results = []; return }
        if (!searchIndex.length) buildIndex()
        const toks = q.split(/\s+/).filter(t => t.length)
        const scored = []
        for (const e of searchIndex) {
            const L = e.L, S = e.S, P = e.P, D = e.D, E = e.E
            let score = 0, ok = true
            for (const t of toks) {
                const alts = [t].concat(win.synonyms[t] || [])
                let best = 0
                for (const a of alts) {
                    const w = a === t ? 1 : 0.8
                    if (L.startsWith(a) || L.indexOf(" " + a) >= 0) best = Math.max(best, 7 * w)
                    else if (L.indexOf(a) >= 0) best = Math.max(best, 5 * w)
                    else if (E.indexOf(a) >= 0) best = Math.max(best, 4 * w)
                    if (S.indexOf(a) >= 0) best = Math.max(best, 3 * w)
                    if (P.indexOf(a) >= 0) best = Math.max(best, 3 * w)
                    if (D.indexOf(a) >= 0) best = Math.max(best, 1.5 * w)
                }
                if (best === 0) { ok = false; break }
                score += best
            }
            if (!ok) continue
            if (e.kind === "page") score += 1
            if (L === q) score += 6
            scored.push({ e: e, s: score, i: scored.length })
        }
        scored.sort((a, b) => (b.s - a.s) || (a.e.label.length - b.e.label.length) || (a.i - b.i))
        results = scored.slice(0, 24).map(x => x.e)
    }
    // the setting of a hit, on the page as it is now: the same name in the same section, else the first with that name
    function itemOf(slot, r) {
        let first = null, best = null
        eachSetting(slot, function(label, section, desc, kind, it) {
            if (label !== r.label || kind !== r.kind) return false
            if (section === r.section && it.visible) { best = it; return true }
            if (!first) first = it
            return false
        })
        return best || first
    }
    function openResult(r) {
        if (!r) return
        Sfx.play("select")
        searchIn.text = ""
        card.forceActiveFocus()
        page = r.page
        jumpTo.hit = r.kind === "page" ? null : r; jumpTo.restart()
    }
    // after the page has changed: scroll to the setting and light it up for a moment
    Timer {
        id: jumpTo
        property var hit: null
        interval: 380
        onTriggered: {
            const slot = jumpTo.hit ? win.slotOf(jumpTo.hit.page) : null
            const it = slot ? win.itemOf(slot, jumpTo.hit) : null
            if (!it) return
            // in a section you folded: it opens first
            for (let q = it; q && q !== slot; q = q.parent) {
                if (!q.parent || q.parent.foldable !== true) continue
                const l = q.parent.children
                let t = null
                for (let i = 0; i < l.length && l[i] !== q; i++) if (l[i].folded !== undefined && l[i].toggle) t = l[i]
                if (t && t.folded) { t.open(); jumpTo.restart(); return }
            }
            let f = it.parent
            while (f && f.contentY === undefined) f = f.parent
            if (f) {
                const y = it.mapToItem(f.contentItem, 0, 0).y
                f.contentY = Math.max(0, Math.min(f.contentHeight - f.height, y - 30))
            }
            Qt.createQmlObject('import QtQuick; Rectangle { anchors.fill: parent; anchors.margins: -3; radius: M3.sq ? 0 : ((parent.radius !== undefined ? parent.radius : 8) + 3); color: "transparent"; border.width: 2; border.color: "#F6F5F4"; opacity: 0; z: 50;' +
                ' SequentialAnimation on opacity { running: true; NumberAnimation { to: 1; duration: 220 } PauseAnimation { duration: 500 } NumberAnimation { to: 0.35; duration: 260 } NumberAnimation { to: 1; duration: 260 } PauseAnimation { duration: 500 } NumberAnimation { to: 0; duration: 600 } ScriptAction { script: destroy() } } }', it, "searchFlash")
        }
    }
    property int page: 0
    function showWhatsNew() { newVersion.showNow() }
    // rice-settings PAGE: open on that page (the Settings card of the dashboard uses it)
    Process {
        command: ["bash", "-c", "f=\"$HOME/.cache/rice/settings-page\"; if [ -f \"$f\" ]; then cat \"$f\"; rm -f \"$f\"; " +
                  "elif grep -q '\"state\": \"running\"' \"$HOME/.cache/rice/update-live.json\" 2>/dev/null && kill -0 \"$(sed -n 's/.*\"pid\": \\([0-9]*\\).*/\\1/p' \"$HOME/.cache/rice/update-live.json\")\" 2>/dev/null; then echo 35; fi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseInt(text.trim())
                if (!isNaN(n) && n >= 0 && n < win.pages.length && win.pages[n].name !== "") win.page = n
            }
        }
    }
    property string status: ""
    property string colorMode: "auto"
    property var dst: ({ widgets: {}, clock: {}, dock: {}, lock: {} })
    property string osName: "Linux"
    property var osIds: ["linux"]
    // distro logo from the Nerd Font "font logos" set (NixOS logo on NixOS, Arch logo on Arch, ...)
    readonly property var osGlyphs: ({
        nixos: "\uf313", arch: "\uf303", archarm: "\uf303", cachyos: "\uf385", endeavouros: "\uf322", manjaro: "\uf312",
        garuda: "\uf303", ubuntu: "\uf31b", fedora: "\uf30a", nobara: "\uf380", bazzite: "\uf30a", ultramarine: "\uf30a", debian: "\uf306", opensuse: "\uf314", gentoo: "\uf30d",
        void: "\uf32e", alpine: "\uf300", linuxmint: "\uf30e", pop: "\uf32a"
    })
    function osGlyph() {
        for (let i = 0; i < osIds.length; i++) if (osGlyphs[osIds[i]] !== undefined) return osGlyphs[osIds[i]]
        return "\uf17c"
    }
    readonly property string userName: Quickshell.env("USER")
    // the profile picture changed (Account and the sidebar read it again)
    property int faceRev: 0
    function pickFace() { faceBox.show() }
    readonly property bool mat: Prefs.winLook === "dynamic"       // V10: the Material window (MatSide.qml)
    readonly property bool slim: width < 900 || (mat && Prefs.folded)                  // a small window: the side is only the signs
    property real railW: slim ? 82 : mat ? 264 : 252
    Behavior on railW { enabled: win.mat && win.startupReady; NumberAnimation { duration: M3.d(320); easing.type: Easing.OutCubic } }
    readonly property int railStep: 46
    // V9.2.2: the pages of the open group stand under it, in the side (they were tabs over the page)
    readonly property int subStep: 34
    // V9.2.7: a click on the open group folds its pages away, another one brings them back
    property bool shut: false
    readonly property int subCount: slim || shut || curRail.pages.length < 2 ? 0 : curRail.pages.length
    Binding { target: M3; property: "group"; value: win.curRailIdx }
    // rice-effects: blur and transparency are off right now
    property bool flat: false
    // Hyprland's blur off (its own setting, not the shell's): the window stays nearly solid, so the desktop's widgets
    // do not show through it sharp (V4.84: a big clock and the weather could be read through the pages)
    property bool noBlur: false
    // how see-through the shell is (Glass & blur; rice-glass): this window goes with it, but stays readable
    property real glass: 0.8
    // V9.2.7: how solid this window is (Appearance > Look of Settings). The window, the pane and the cards lie on each other: each one
    // lets the blur through a little, together they stay readable
    readonly property real solid: flat || ["paper", "manga"].indexOf(Prefs.skin) >= 0 ? 1 : ["terminal", "luxe"].indexOf(Prefs.skin) >= 0 ? 0.94 : noBlur ? 0.97 : Prefs.withGlass ? glass : 1 - Math.max(Prefs.clear, M3.clear ? 55 : 0) / 100 * (M3.light ? 0.7 : 1)
    Binding { target: M3; property: "cardA"; value: win.solid >= 0.96 ? 1 : Math.max(0.42, win.solid * 0.94) }
    // ---------- the card on top of the page scrolls away with it ----------
    property var scroller: null                   // what scrolls on the page you see
    readonly property real lift: scroller ? Math.max(0, scroller.contentY) : 0
    property bool turning: false
    Timer { id: turnT; interval: 420; onTriggered: win.turning = false }
    function headOf(i) { return mat ? 78 : (i === 0 ? 184 : i === 17 || i === 35 ? 78 : 104) + (slim && rail[railOf(i)].pages.length > 1 ? 60 : 14) + 4 }
    Behavior on glass { NumberAnimation { duration: 240 } }
    FileView { path: win.home + "/.config/rice/glass.json"; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { try { const j = JSON.parse(text()); if (j.alpha !== undefined) win.glass = Math.max(0.6, Math.min(1, Number(j.alpha) + 0.04)); if (j.blur === false) win.noBlur = true } catch (e) { } } }
    Process {
        running: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
        command: ["bash", "-c", "hyprctl -j getoption decoration:blur:enabled 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); win.noBlur = j.int === 0 || j.bool === false } catch (e) { } } }
    }
    FileView {
        path: win.home + "/.cache/rice/flat"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: win.flat = true
        onLoadFailed: win.flat = false
    }

    function dset(group, key, value) {
        const d = JSON.parse(JSON.stringify(dst))
        if (group === "widget") {
            if (!d.widgets[key]) d.widgets[key] = {}
            d.widgets[key].enabled = (value === "on")
        } else {
            if (!d[group]) d[group] = {}
            d[group][key] = (value === "on" || value === "off") ? (value === "on") : value
        }
        dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" \"$@\"", "_", group, key, String(value)])
        status = "Applied"
        drefresh.restart()
    }

    // one setting of a widget: wset ID KEY VALUE (visualizer color, clock font, focus minutes)
    // your own commands in the list of the Terminal widget
    function termFav(add, c) {
        const d = JSON.parse(JSON.stringify(dst)); d.termFavs = (d.termFavs || []).filter(function(x) { return x !== c }).concat(add ? [c] : []); dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" term-fav \"$1\" \"$2\"", "_", add ? "add" : "del", c])
        status = "Applied"; drefresh.restart()
    }
    function dwset(id, key, value) {
        const d = JSON.parse(JSON.stringify(dst))
        if (id === "clock") { if (!d.clock) d.clock = {}; d.clock[key] = value }
        else { if (!d.widgets[id]) d.widgets[id] = {}; d.widgets[id][key] = value }
        dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" wset \"$1\" \"$2\" \"$3\"", "_", id, key, String(value)])
        status = "Applied"
        drefresh.restart()
    }
    // widget style: shadow (DarkShadow's Shell), google, outline
    function setWidgetTheme(v) {
        const d = JSON.parse(JSON.stringify(dst)); d.widgetTheme = v; dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" widgets-theme \"$1\"", "_", v])
        status = "Widget style: " + v
    }
    // dark or light text and cards by the wallpaper behind each widget
    function setWidgetAdapt(on) {
        const d = JSON.parse(JSON.stringify(dst)); d.widgetAdapt = on; dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" widgets-adapt \"$1\"", "_", on ? "on" : "off"])
        status = "Adaptive colors " + (on ? "on" : "off")
    }

    function dreset() {
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" reset-pos"])
        status = "Widget positions reset"
        drefresh.restart()
    }

    Process {
        id: dstate
        command: ["bash", "-c", "\"$HOME/.local/bin/desktop-set\" state"]
        running: win.startupReady
        stdout: StdioCollector {
            onStreamFinished: { try { win.dst = JSON.parse(text) } catch (e) { } }
        }
    }
    Timer { id: drefresh; interval: 900; onTriggered: dstate.running = true }

    Process {
        id: osProc
        command: ["bash", "-c", ". /etc/os-release 2>/dev/null; printf '%s\\n%s\\n%s\\n' \"${NAME:-Linux}\" \"${ID:-linux}\" \"${ID_LIKE:-}\""]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.split("\n")
                if (p[0] && p[0].trim().length > 0) win.osName = p[0].trim()
                win.osIds = ((p[1] || "") + " " + (p[2] || "")).trim().toLowerCase().split(/\s+/)
            }
        }
    }

    // Hyprland, niri or MangoWM (the page of window settings is named after the one that runs)
    readonly property bool niri: Wmk.niri
    readonly property string wmLabel: Wmk.name
    // a page without a name is gone (its number stays, so the numbers of the others, which keys and scripts use, do not move)
    readonly property var pages: [
        { name: "Home", icon: "\uf015" },
        { name: "Sfx & sounds", icon: "\uf028" },
        { name: "Bar", icon: "\uf0c9" },
        { name: "", icon: "" },
        { name: wmLabel, icon: "\uf108" },
        { name: "Recorder", icon: "\uf03d" },
        { name: "Dynamic island", icon: "\uf017" },
        { name: "Launcher", icon: "\uf002" },
        { name: "Color theme", icon: "\udb80\udfd8" },
        { name: "Cursors", icon: "\uf245" },
        { name: "Notifications", icon: "\uf0f3" },
        { name: "Lock screen", icon: "\uf023" },
        { name: "Widgets", icon: "\uf26c" },
        { name: "Glass & blur", icon: "\uf043" },
        { name: "Dock", icon: "\uf2d0" },
        { name: "", icon: "" },
        { name: "Gaming hub", icon: "\uf11b" },
        { name: "About", icon: "\uf05a" },
        { name: "Your wallpapers", icon: "\uf03e" },
        { name: "Fonts", icon: "\uf031" },
        { name: "Style", icon: "\uf1e6" },
        { name: "", icon: "" },
        { name: "", icon: "" },
        { name: "Keyboard", icon: "\uf11c" },
        { name: "", icon: "" },
        { name: "Windows", icon: "\uf2d0" },
        { name: "Language & region", icon: "\uf1ab" },
        { name: "", icon: "" },
        { name: "Monitors", icon: "\uf108" },
        { name: "Look & Feel", icon: "\uf120" },
        { name: "Keybinds", icon: "\uf11c" },
        { name: "Languages", icon: "\uf1ab" },
        { name: "", icon: "" },
        { name: "", icon: "" },
        { name: "Styles", icon: "\uf53f" },
        { name: "Update Center", icon: "\uf021" },
        { name: "Window rules", icon: "\uf2d2" },
        { name: "", icon: "" },          // 37: the toolbox, gone in V4.92 (the number stays: the pages after it keep theirs)
        { name: "", icon: "" },
        { name: "", icon: "" },       // 39 (V5.04)
        { name: "", icon: "" },       // 40 (V5.07)
        { name: "Care", icon: "\uf0f1" },          // 41 (V6.00)
        { name: "Infinite Desktop", icon: "\uf0b2" },          // 42 (V8.70)
        { name: "Performance overlay", icon: "\uf0e4" },      // 43 (V9.00)
        { name: "Keys on screen", icon: "\uf11c" },   // 44 (V9.00)
        { name: "Screen time", icon: "\uf017" },    // 45 (V9.1.6)
        { name: "Extras", icon: "\uf023" },      // 46
        { name: "Terminal", icon: "\uf120" },    // 47 (V9.2.3)
        { name: "Apps", icon: "\uf009" },        // 48
        { name: "System check", icon: "\uf0f1" },   // 49 (V9.2.6)
        { name: "Other desktops", icon: "\uf108" },  // 50 (V9.2.6)
        // V9.2.7: Wallpaper and Motion are several pages now (one file each, PageSlot.part)
        { name: "Live wallpapers", icon: "\uf03d" },       // 51
        { name: "Folders", icon: "\uf07b" },               // 52
        { name: "Change animation", icon: "\uf0d0" },      // 53
        { name: "Picker and login", icon: "\uf1de" },      // 54
        { name: "Feel of Settings", icon: "\uf1de" },      // 55
        { name: "Springs", icon: "\uf201" },               // 56
        { name: "Easing curves", icon: "\uf201" },         // 57
        { name: "Durations", icon: "\uf017" },             // 58
        { name: "Gesture + spring", icon: "\uf25a" },      // 59
        { name: "Look of Settings", icon: "\uf1fc" },      // 60
        { name: "Report a problem", icon: "\uf188" },      // 61
        { name: "Versions and packages", icon: "\uf1da" },  // 62
        { name: "Christmas", icon: "\uf2dc" },             // 63 (V9.3.0)
        // V9.8.0: the lock screen, the picture while you are away and the login screen: a group of their own (LockPage.qml)
        { name: "When you're away", icon: "\uf017" },      // 64
        { name: "Login screen", icon: "\uf090" },          // 65
        { name: "Boot animation", icon: "\uf011" },         // 66 (V9.8.1, BootPage.qml)
        { name: "Shapes", icon: "\uf5fd" },
        // V10
        { name: "Tools", icon: "\uf0ad" },                 // 68 (free: the pages after it keep their number)
        { name: "Tools", icon: "\uf0ad" },                 // 69
        { name: "Apps and startup", icon: "\uf135" },      // 70
        { name: "Phone", icon: "\uf10b" },                 // 71
        { name: "Ease of use", icon: "\uf29a" },           // 72
        { name: "Changes", icon: "\uf1da" }                // 73
    ]


    // V9.2.2: what a page is for, under its name, and its own sign
    readonly property var pageSubs: ({
        1: "Clicks, typing and the volume keys", 2: "Its style, its place and what is on it", 4: "Gaps, borders, blur and animations", 5: "Record the screen and find your videos",
        6: "What the pill in the middle shows", 7: "The look of the app launcher", 8: "Dark or light, and the colors of everything", 9: "The pointer and its size",
        10: "Pop-ups, their place and their look", 11: "Ten looks, each alive, and what stands on it", 12: "A clock, the weather, music and more on your wallpaper", 13: "How see-through things are",
        14: "The dock at the edge of the screen", 16: "Play without distractions", 18: "Click one to use it", 19: "The letters of the shell", 20: "How windows and menus move",
        23: "The language of your keys and how they repeat", 25: "Gaps, borders, corners and shadows", 26: "Dates, numbers and units", 28: "Size, place and refresh rate", 29: "Terminal, shell and your file manager",
        30: "Every key, and your own", 31: "The language of the shell", 34: "The whole desktop in one click", 36: "Where and how each app opens", 41: "Cleaning up, health and battery",
        42: "A desktop without edges", 43: "Frames a second over your game", 44: "Your keys, for videos and streams", 45: "How long you use what", 46: "Things you can switch on",
        47: "See-through, letters and cursor, with a live preview", 48: "Another icon for any app, and apps of your own", 49: "What is all right, what is not, and a button for it", 50: "Hyprland, niri, MangoWM and what else is here",
        51: "Videos as your wallpaper", 52: "Where your pictures come from", 53: "How a new wallpaper comes in", 54: "Who sets the wallpaper, SUPER + W and the login",
        55: "How this window moves", 56: "Stiffness and damping, the way things bounce", 57: "For changes with a fixed duration", 58: "From a quick tap to a whole screen", 59: "Throw the shape and let go",
        60: "Blur, color and the card on top", 61: "One click writes the report", 62: "Copies, packages and the way back", 63: "Lights, snow and a wallpaper for the season", 64: "A moving picture first, then the lock, then sleep", 65: "Where you sign in, before your desktop", 66: "The very first thing you see when the computer starts", 67: "Pick the shape used across the shell",
        69: "At the edge of the screen: calculator, timer, notes, drawing and more", 70: "What opens your files, and what starts with the computer", 71: "Its notifications, files, battery and screen",
        72: "Contrast, less motion, a magnifier and keys that make a sound", 73: "What you changed lately, and one click back" })
    function subOf(i) { return pageSubs[i] ? I18n.t(pageSubs[i]) : (rail[railOf(i)].caption || "") }
    readonly property var pageSyms: ({ 0: "home", 1: "volume_up", 2: "toolbar", 4: "select_window", 5: "videocam", 6: "smart_display", 7: "apps", 8: "palette", 9: "arrow_selector_tool", 10: "notifications", 11: "lock", 12: "widgets",
        13: "blur_on", 14: "dock_to_bottom", 16: "sports_esports", 17: "info", 18: "wallpaper", 19: "text_fields", 20: "animation", 23: "keyboard", 25: "web_asset", 26: "public", 28: "monitor", 29: "tune", 30: "keyboard_command_key",
        31: "translate", 34: "style", 35: "system_update_alt", 36: "rule", 41: "health_and_safety", 42: "open_with", 43: "speed", 44: "keyboard", 45: "hourglass", 46: "extension", 47: "terminal", 48: "apps", 49: "stethoscope", 50: "devices",
        51: "movie", 52: "folder", 53: "animation", 54: "tune", 55: "tune", 56: "vital_signs", 57: "show_chart", 58: "timer", 59: "pan_tool", 60: "format_paint", 61: "bug_report", 62: "history", 63: "ac_unit", 64: "hourglass", 65: "login", 66: "rocket_launch", 67: "category", 68: "tune", 69: "construction", 70: "rocket_launch", 71: "smartphone", 72: "accessibility_new", 73: "undo" })
    function symOf(i) { return pageSyms[i] || rail[railOf(i)].sym }

    // the sidebar: Home, then groups with an arrow (touch one to see its pages)
    readonly property var navTree: [
        { page: 0 },
        { sep: true },
        { group: "wall", name: "Wallpaper", icon: "\uf03e", sym: "wallpaper", pages: [18, 51, 52, 53, 54], caption: I18n.t("Wallpaper and the colors it gives") },
        { group: "look", name: "Appearance", icon: "\udb80\udfd8", sym: "palette", pages: [34, 63, 8, 13, 60, 67, 19, 47, 9, 14], caption: I18n.t("Styles, colors, glass and blur, fonts, cursors and the dock") },
        { group: "motion", name: "Motion", icon: "\uf1e6", sym: "animation", pages: [20, 55, 56, 57, 58, 59], caption: I18n.t("How windows and Settings move") },
        { group: "desk", name: "Desktop", icon: "\uf108", sym: "desktop_windows", pages: Wmk.hypr ? [29, 12, 25, 36, 4, 42] : [29, 12, 25, 36, 4], caption: I18n.t("Look & feel, widgets, windows, window rules and %1", wmLabel) },
        { group: "lock", name: "Lock & login", icon: "\uf023", sym: "lock", pages: [11, 64, 65, 66], caption: I18n.t("The lock screen, the picture while you're away, the login screen and the boot animation") },
        { group: "bar", name: "Bar & launcher", icon: "\uf0c9", sym: "toolbar", pages: [2, 6, 7, 48], caption: I18n.t("The bar, the dynamic island and the launcher") },
        { group: "tools", name: "Tools", icon: "\uf0ad", sym: "construction", pages: [69], caption: I18n.t("At the edge of the screen: calculator, timer, notes, drawing and more") },
        { group: "snd", name: "Sound & language", icon: "\uf028", sym: "graphic_eq", pages: [1, 10, 26], caption: I18n.t("Sounds, notifications, language and region") },
        { group: "sys", name: "System", icon: "\uf013", sym: "settings", pages: [41, 73, 49, 70, 71, 72, 46, 45, 30, 31, 28, 5, 23, 50], caption: I18n.t("Care, keybinds, languages, monitors, recording and keyboard") },
        { group: "game", name: "Gaming", icon: "\uf11b", sym: "sports_esports", pages: [16, 43, 44], caption: I18n.t("Play without distractions") },
        { group: "about", name: "About", icon: "\uf05a", sym: "info", pages: [17, 61], caption: I18n.t("Version, system and credits") },
        { group: "upd", name: "Update Center", icon: "\uf021", sym: "system_update_alt", pages: [35, 62], caption: I18n.t("Get the newest version, right here") }
    ]
    // the navigation rail: Home, then one stop per group (Gaming hub and About are groups with one page)
    readonly property var rail: [{ gid: "", name: "Home", icon: "\uf015", sym: "home", pages: [0], caption: I18n.t("Your desktop at a glance") }]
        .concat(navTree.filter(function(n) { return n.group }).map(function(n) { return { gid: n.group, name: n.name, icon: n.icon, sym: n.sym, pages: n.pages, caption: n.caption } }))
    // the tour: where a group's stop on the rail is, and where an item is (in the window's card)
    function railRect(idx) {
        if (mat && sideL.item) return sideL.item.rectOf(idx)
        const i = railOf(idx)
        return { x: navFlick.x + 2, y: navFlick.y + i * railStep - 2 - navFlick.contentY, w: navFlick.width - 4, h: 50 }
    }
    function rectOf(item, pad) {
        const p = item.mapToItem(card, 0, 0), d = pad || 0
        return { x: p.x - d, y: p.y - d, w: item.width + 2 * d, h: item.height + 2 * d }
    }
    // the part of the screen the tour lights up outside this window (the Dynamic island)
    readonly property string tourSpot: tour.spot
    function railOf(idx) { for (let i = 0; i < rail.length; i++) if (rail[i].pages.indexOf(idx) >= 0) return i; return 0 }
    readonly property int curRailIdx: railOf(page)
    readonly property var curRail: rail[curRailIdx]
    property var lastIn: ({})
    function goRail(i) { const r = rail[i]; page = lastIn[i] !== undefined ? lastIn[i] : r.pages[0] }
    readonly property var navRows: {
        const out = []
        for (let i = 0; i < navTree.length; i++) {
            const n = navTree[i]
            if (n.sep) { out.push({ kind: "sep" }); continue }
            if (n.group) {
                out.push({ kind: "group", gid: n.group, name: n.name, icon: n.icon })
                for (let k = 0; k < n.pages.length; k++) out.push({ kind: "page", idx: n.pages[k], gid: n.group, child: true })
                continue
            }
            out.push({ kind: "page", idx: n.page, gid: "", child: false })
        }
        return out
    }
    readonly property var navGroups: navTree.filter(function(n) { return n.group }).map(function(n) { return n.group })
    property var navOpen: ({})
    function groupOf(idx) {
        for (let i = 0; i < navRows.length; i++) if (navRows[i].kind === "page" && navRows[i].idx === idx) return navRows[i].gid
        return ""
    }
    function toggleGroup(g) { const o = Object.assign({}, navOpen); o[g] = !(o[g] === true); navOpen = o }
    function openFor(idx) { const g = groupOf(idx); if (g !== "" && navOpen[g] !== true) { const o = Object.assign({}, navOpen); o[g] = true; navOpen = o } }
    // the row of a page; when its group is closed: the row of the group
    function navRowOf(idx) {
        let g = -1
        for (let i = 0; i < navRows.length; i++) {
            const r = navRows[i]
            if (r.kind === "page" && r.idx === idx) { if (navLayout.vis[i]) return i; g = r.gid; break }
        }
        if (g === -1) return -1
        for (let i = 0; i < navRows.length; i++) if (navRows[i].kind === "group" && navRows[i].gid === g) return i
        return -1
    }
    readonly property var navLayout: {
        const ys = [], hs = [], vis = [], gbg = {}
        let y = 0
        for (let i = 0; i < navRows.length; i++) {
            const r = navRows[i]
            if (r.kind === "sep") { ys.push(y + 4); hs.push(10); vis.push(true); y += 18; continue }
            if (r.kind === "page" && r.child) {
                if (navOpen[r.gid] !== true) { ys.push(y); hs.push(38); vis.push(false); continue }
                if (!gbg[r.gid]) gbg[r.gid] = { y: y, h: 0 }
                ys.push(y); hs.push(38); vis.push(true)
                gbg[r.gid].h += 40
                y += 40
                continue
            }
            ys.push(y); hs.push(44); vis.push(true)
            y += 48
            // a little air under an open group
            if (r.kind === "group" && navOpen[r.gid] === true) y += 3
        }
        return { ys: ys, hs: hs, vis: vis, gbg: gbg, total: y }
    }
    // where the next page comes from (Material 3 shared axis): tabs of one group slide sideways,
    // another group comes up or down like the rail
    property int prevPage: 0
    property int navX: 0
    property int navY: 0
    function navFrom(a, b) {
        const ra = railOf(a), rb = railOf(b)
        if (ra === rb) {
            const l = rail[ra].pages
            navX = l.indexOf(b) >= l.indexOf(a) ? 1 : -1; navY = 0
        } else { navX = 0; navY = rb >= ra ? 1 : -1 }
    }
    // the back arrow in the header: the pages you came through
    property var hist: []
    property int railTip: -1
    property real railTipY: 0
    property bool goingBack: false
    function goBack() {
        if (hist.length === 0) { page = 0; return }
        const h = hist.slice(); const p = h.pop(); hist = h
        ahead = ahead.concat([page])
        goingBack = true; page = p; goingBack = false
    }
    property var ahead: []                 // the pages you went back from (the arrow forward of the Material window)
    function goAhead() {
        if (!ahead.length) return
        const a = ahead.slice(), p = a.pop()
        hist = hist.concat([page]); goingBack = true; page = p; goingBack = false; ahead = a
    }
    function tipAt(p, y) { matTip = p; railTipY = y + 2 }
    property int matTip: -1
    onPageChanged: { if (!goingBack) ahead = []; turning = true; turnT.restart(); been[page] = true; if (railOf(prevPage) !== railOf(page)) shut = false; if (!goingBack && prevPage !== page) { const h = hist.concat([prevPage]); hist = h.slice(-30) } navFrom(prevPage, page); prevPage = page; openFor(page); const n = Object.assign({}, lastIn); n[railOf(page)] = page; lastIn = n }
    Component.onCompleted: { openFor(page); Prefs.shown = visible; if (startHidden && !visible) park(false) }

    readonly property string hyprTool: home + "/.local/bin/hypr-set"
    property var hv: ({})
    property var hb: ({ mode: "wallpaper", active: "#F6F5F4", inactive: "#444444" })
    property var ha: ({ enabled: true, speed: 100 })
    property int hShadowInt: 60

    // V8.40: one after another, in the order you set them (each was its own program: two quick ones could land the wrong
    // way round), and only the last value of the same setting while others wait
    property var hq: []
    property int hTurn: 0                 // counts what you set, so an answer from before it is not shown
    function hrun(args, msg) {
        const a = args.map(x => String(x)), same = x => a[0] === "set" ? x[0] === "set" && x[1] === a[1] : false
        hq = hq.filter(x => !same(x)).concat([a])
        hTurn++
        if (msg) status = msg
        hnext()
    }
    function hnext() {
        if (hproc.running) return
        if (!hq.length) { hrefresh.restart(); return }
        const a = hq[0]; hq = hq.slice(1)
        hproc.command = [hyprTool].concat(a)
        hproc.running = true
    }
    Process {
        id: hproc
        stderr: StdioCollector { id: herr }
        onExited: function(code) {
            if (code !== 0) win.status = I18n.t("This could not be applied: %1", herr.text.trim().split("\n").pop().slice(0, 90))
            win.hnext()
        }
    }

    function hset(key, value) {
        const v = Object.assign({}, hv)
        v[key] = value
        hv = v
        if (key === "decoration.blur.enabled") { noBlur = !value; Quickshell.execDetached([home + "/.local/bin/rice-glass", "note", value ? "on" : "off"]) }
        hrun(["set", key, String(value)], "Applied")
    }

    function setBorderMode(m) {
        const b = Object.assign({}, hb)
        b.mode = m
        hb = b
        hrun(["border-mode", m], "Borders: " + m)
    }

    function setBorderColor(which, hex) {
        const b = Object.assign({}, hb)
        b[which] = hex
        hb = b
        hrun(["border-color", which, hex], "Border color set")
    }

    function setAnimStyle(v) {
        const a = Object.assign({}, ha); a.style = v; ha = a
        hrun(["anim-style", v], "Motion: " + v)
    }
    function setAnim(k, v) {
        const a = Object.assign({}, ha)
        a[k] = v
        ha = a
        hrun([k === "enabled" ? "anim-enabled" : "anim-speed", k === "enabled" ? (v ? "on" : "off") : v], "Applied")
    }

    function setColorMode(m) {
        colorMode = m
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-colors\" mode \"$1\"", "_", m])
        let nm = m
        for (let i = 0; i < schemes.length; i++) if (schemes[i].key === m) nm = schemes[i].name
        status = "Colors: " + nm + " (applying...)"
    }

    property bool startupReady: false
    Timer { interval: 180; running: win.visible && !win.startupReady; onTriggered: win.startupReady = true }

    property var schemes: []
    Process {
        id: schemeProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-colors\" list"]
        running: win.startupReady
        stdout: StdioCollector {
            onStreamFinished: { try { win.schemes = JSON.parse(text) } catch (e) { } }
        }
    }

    Process {
        id: modeProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-colors\" get"]
        running: win.startupReady
        stdout: StdioCollector {
            onStreamFinished: { const m = text.trim(); if (m.length > 0) win.colorMode = m }
        }
    }

    Process {
        id: hstate
        command: ["bash", "-c", "\"$HOME/.local/bin/hypr-set\" state"]
        running: win.startupReady
        property int turn: 0
        onStarted: turn = win.hTurn
        stdout: StdioCollector {
            onStreamFinished: {
                if (hstate.turn !== win.hTurn) { hrefresh.restart(); return }     // you set something since
                try {
                    const j = JSON.parse(text)
                    if (j.opts) win.hv = j.opts
                    if (j.borders) win.hb = j.borders
                    if (j.anim) win.ha = j.anim
                    if (j.shadow_int !== undefined) win.hShadowInt = j.shadow_int
                } catch (e) { }
            }
        }
    }

    Timer { id: hrefresh; interval: 500; onTriggered: if (hstate.running) restart(); else hstate.running = true }


    Rectangle {
        id: card
        readonly property var own: win
        anchors.fill: parent
        // solid while blur and transparency are off (gaming mode)
        // see-through enough that the blur behind it shows (Hyprland: its window blur; niri: a window rule)
        color: M3.alpha(M3.surface, win.solid)
        Behavior on color { ColorAnimation { duration: 300 } }
        Skin { r: 0; edge: false; live: true }
        focus: true
        Keys.onEscapePressed: win.closeNow()
        // somebody is here: the decorations move (Prefs.moves)
        HoverHandler {
            property point last: Qt.point(-100, -100)
            onPointChanged: {
                const p = point.position
                if (Math.abs(p.x - last.x) + Math.abs(p.y - last.y) < 2) return
                last = p
                Prefs.poke()
            }
        }
        Connections { target: win; function onPageChanged() { Prefs.poke() } }
        Connections { target: win.scroller; ignoreUnknownSignals: true; function onContentYChanged() { Prefs.poke() } }
        // opening: fades in and settles from a touch smaller (Material 3 emphasized-decelerate)
        NumberAnimation on opacity { from: 0; to: 1; duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
        NumberAnimation on scale { from: 0.965; to: 1; duration: 560; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }


        // ================= the side: you, the search, the groups =================
        // V9.1.2: a whole column with names, every group with its own color (a small window: only the signs)
        Item { id: railBg; x: 0; y: 0; width: win.railW; height: parent.height }
        Loader { id: sideL; active: win.mat; width: win.railW; height: parent.height; sourceComponent: MatSide { win: card.own; faceRev: card.own.faceRev; onFaceAsked: faceBox.show() } }

        // the page lies on a big rounded pane beside it, with its name on top
        Rectangle {
            id: pane
            x: win.railW
            y: win.mat ? 10 : 14
            width: parent.width - x - y
            height: parent.height - 2 * y
            radius: M3.sq ? 0 : M3.rk * (Math.round((win.mat ? 24 : 32) * M3.shapeK))
            // (the Material one: a lighter pane lies on the glass)
            color: win.mat ? M3.alpha(M3.light ? M3.surfaceLowest : M3.surfaceC, win.solid >= 0.96 ? 1 : win.solid * 0.6) : M3.alpha(M3.surfaceLow, win.solid >= 0.96 ? 1 : win.solid * 0.45)
            border.width: M3.sq || M3.edge || win.mat ? 1 : 0
            border.color: M3.sq ? M3.outlineVariant : win.mat ? Qt.rgba(1, 1, 1, M3.light ? 0.4 : 0.07) : M3.edgeLine
            Behavior on color { ColorAnimation { duration: 300 } }
            Skin { r: pane.radius; edge: false; visible: Prefs.skin === "manga" || Prefs.skin === "aero" || Prefs.skin === "paper" }
        }

        // V9.5.0: a sky behind the pages, with shooting stars in your color (Appearance > Look of Settings). It stands still when
        // nobody does anything: no star stops half way, the last ones fade first
        Loader {
            anchors.fill: parent
            active: Prefs.stars && !M3.light && !M3.sq && !win.flat
            sourceComponent: Sky {
                kind: "stars"; low: true; light: true; amount: 0.3; glow: M3.primary; opacity: 0.72; dpr: win.screen ? Math.max(1, win.screen.devicePixelRatio || 1) : 1
                property bool go: Prefs.moves && !Fest.settings
                fall: go ? 1 : 0
                Behavior on fall { NumberAnimation { duration: 300; easing.type: Easing.InOutSine } }
                running: Prefs.shown && (go || fall > 0.004)
            }
        }
        // you: your picture and your name (a click changes the picture)
        Item {
            id: profile
            visible: !win.mat
            x: win.slim ? (win.railW - width) / 2 : 20
            y: 22
            width: 46
            height: 46
            Blob {
                anchors.fill: parent
                kind: Prefs.accentShape
                color: M3.primary
                rotation: avm.containsMouse ? 120 : 0
                Behavior on rotation { NumberAnimation { duration: 900; easing.type: Easing.OutBack } }
            }
            T { anchors.centerIn: parent; text: win.userName.length ? win.userName[0].toUpperCase() : "?"; font.pixelSize: 19; font.bold: true; color: M3.inkPrimary }
            RoundImage {
                id: avImg
                anchors.fill: parent
                source: "file://" + win.home + "/.face"
                visible: ok
            }
            Rectangle {
                anchors.fill: parent
                radius: M3.sq ? 0 : M3.rk * (width / 2)
                color: Qt.rgba(0, 0, 0, 0.5)
                opacity: avm.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Icon { anchors.centerIn: parent; name: "edit"; glyph: "\uf040"; size: 17; color: "white" }
            }
            Loader { active: Fest.settings && Fest.hats; sourceComponent: Hat { size: 46 } }        // Christmas (Fest.qml)
            scale: avm.pressed ? 0.94 : (avm.containsMouse ? 1.05 : 1)
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        }
        Column {
            visible: !win.slim && !win.mat
            x: profile.x + profile.width + 13; anchors.verticalCenter: profile.verticalCenter; width: win.railW - x - 14; spacing: 1
            T { kind: "title"; width: parent.width; elide: Text.ElideRight; text: win.userName.length ? win.userName[0].toUpperCase() + win.userName.slice(1) : ""; font.pixelSize: 17; font.weight: Font.Bold }
            T { width: parent.width; elide: Text.ElideRight; text: "DarkShadowShell"; font.pixelSize: 12; color: M3.inkDim }
        }
        MouseArea { id: avm; visible: !win.mat; x: profile.x; y: profile.y; width: win.slim ? 46 : win.railW - 40; height: 46; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: faceBox.show() }
        Timer { id: faceReload; interval: 400; onTriggered: { avImg.source = ""; avImg.source = "file://" + win.home + "/.face" } }

        Flickable {
            id: navFlick
            visible: !win.mat
            x: 0
            y: win.slim ? 86 : 144
            width: win.railW
            height: parent.height - y - 14
            contentWidth: width
            contentHeight: railCol.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            WheelScroll { id: navWheel; flick: navFlick }
            // the open group and its pages lie on one soft card; it glides along and grows
            Rectangle {
                x: win.slim ? (win.railW - width) / 2 : 12
                width: win.slim ? 54 : win.railW - 24
                height: 44 + (win.subCount ? win.subCount * win.subStep + 8 : 0)
                radius: M3.sq ? 0 : M3.rk * 22 * M3.shapeK
                color: win.slim ? M3.tone.box : M3.alpha(M3.tone.box, M3.light ? 0.62 : 0.5)
                y: win.curRailIdx * win.railStep
                Behavior on y { NumberAnimation { duration: M3.d(M3.bouncy ? 460 : 340); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 0.7 * Prefs.bounce } }
                Behavior on height { NumberAnimation { duration: M3.d(380); easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 260 } }
            }
            Column {
                id: railCol
                width: win.railW
                bottomPadding: 8
                Repeater {
                    model: win.rail
                    delegate: Item {
                        id: ri
                        required property var modelData
                        required property int index
                        readonly property bool on: win.curRailIdx === index
                        readonly property bool many: modelData.pages.length > 1
                        readonly property var tn: M3.tones[index]
                        width: win.railW
                        height: win.railStep + (on ? win.subCount * win.subStep + (win.subCount ? 8 : 0) : 0)
                        Behavior on height { NumberAnimation { duration: M3.d(380); easing.type: Easing.OutCubic } }
                        clip: true
                        Rectangle { x: 12; width: parent.width - 24; height: 44; radius: M3.sq ? 0 : M3.rk * 22 * M3.shapeK; color: M3.surfaceC; opacity: rim.containsMouse && !ri.on && !win.slim ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
                        Rectangle {
                            id: chip
                            x: win.slim ? (win.railW - width) / 2 : 18; y: 5
                            width: 34; height: 34
                            radius: M3.sq ? 0 : M3.rk * (ri.on ? 17 : 11 * M3.shapeK)
                            color: ri.on ? ri.tn.c : ri.tn.box
                            scale: rim.pressed ? 0.9 : (rim.containsMouse && !ri.on ? 1.08 : 1)
                            Behavior on radius { NumberAnimation { duration: M3.d(340); easing.type: M3.springy; easing.overshoot: 1.6 * Prefs.bounce } }
                            Behavior on color { ColorAnimation { duration: 220 } }
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Icon { anchors.centerIn: parent; name: ri.modelData.sym; glyph: ri.modelData.icon; size: 19; color: ri.on ? ri.tn.ink : ri.tn.inkBox }
                        }
                        T { visible: !win.slim; x: 64; y: 0; height: 44; verticalAlignment: Text.AlignVCenter; width: parent.width - x - (ri.many ? 46 : 20); elide: Text.ElideRight; text: I18n.t(ri.modelData.name)
                            font.pixelSize: 14; font.weight: ri.on ? Font.Bold : Font.Medium; color: ri.on ? ri.tn.inkBox : M3.ink }
                        Icon { visible: !win.slim && ri.many; x: parent.width - 40; y: 12; size: 18; name: "chevron_right"; glyph: "\uf054"; color: ri.on ? ri.tn.inkBox : M3.inkDim
                            rotation: ri.on && !win.shut ? 90 : 0; Behavior on rotation { NumberAnimation { duration: M3.d(380); easing.type: M3.springy; easing.overshoot: 1.4 * Prefs.bounce } } }
                        MouseArea { id: rim; width: parent.width; height: 44; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (ri.on && ri.many && !win.slim) win.shut = !win.shut; else { win.shut = false; win.goRail(ri.index) } }
                            onContainsMouseChanged: if (containsMouse && win.slim) { win.railTip = ri.index; win.railTipY = ri.mapToItem(card, 0, 4).y } else if (win.railTip === ri.index) win.railTip = -1 }
                        // its pages: a thin line down from the sign, and a bead that runs along it to the open one
                        Loader {
                            active: !win.slim && ri.many && ri.height > win.railStep + 1
                            y: win.railStep; width: parent.width
                            sourceComponent: Item {
                                id: subs
                                readonly property int at: Math.max(0, ri.modelData.pages.indexOf(win.page))
                                height: ri.modelData.pages.length * win.subStep
                                Rectangle { x: 34; y: 4; width: 2; radius: 1; height: parent.height - 10; color: M3.alpha(ri.tn.inkBox, 0.18) }
                                Rectangle { x: 58; width: parent.width - 58 - 20; height: win.subStep - 4; y: subs.at * win.subStep; radius: M3.sq ? 0 : M3.rk * height / 2; color: ri.tn.c
                                    Behavior on y { NumberAnimation { duration: M3.d(M3.bouncy ? 420 : 300); easing.type: M3.springy; easing.overshoot: 1.1 * Prefs.bounce } } }
                                Rectangle { x: 31; width: 8; height: 16; radius: 4; color: ri.tn.c; y: subs.at * win.subStep + (win.subStep - 4 - height) / 2
                                    Behavior on y { NumberAnimation { duration: M3.d(M3.bouncy ? 520 : 360); easing.type: M3.springy; easing.overshoot: 1.4 * Prefs.bounce } } }
                                Repeater {
                                    model: ri.modelData.pages
                                    delegate: Item {
                                        id: sp
                                        required property int modelData
                                        required property int index
                                        readonly property bool on: ri.on && win.page === modelData
                                        x: 58; y: index * win.subStep; width: subs.width - 58 - 20; height: win.subStep - 4
                                        Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * height / 2; color: M3.alpha(ri.tn.inkBox, 0.1); opacity: spm.containsMouse && !sp.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
                                        T { x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24; elide: Text.ElideRight; text: I18n.t(win.pages[sp.modelData].name)
                                            font.pixelSize: 13; font.weight: sp.on ? Font.DemiBold : Font.Medium; color: sp.on ? ri.tn.ink : M3.alpha(ri.tn.inkBox, 0.86); Behavior on color { ColorAnimation { duration: 180 } } }
                                        MouseArea { id: spm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.page = sp.modelData }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // the open group stays in view
            Behavior on contentY { enabled: !navFlick.dragging && !navFlick.flicking && !navWheel.active; NumberAnimation { duration: M3.d(380); easing.type: Easing.OutCubic } }
            Connections { target: win; function onPageChanged() { Qt.callLater(navFlick.keep) } }
            function keep() {
                const full = win.rail.length * win.railStep + 8 + (win.subCount ? win.subCount * win.subStep + 8 : 0), top = win.curRailIdx * win.railStep
                const bottom = top + 44 + (win.subCount ? win.subCount * win.subStep + 8 : 0)
                let y = contentY
                if (bottom > y + height) y = bottom - height
                if (top < y) y = top
                contentY = Math.max(0, Math.min(Math.max(0, full - height), y))
            }
        }

        // a small window: the name of a group beside it while the pointer is on it
        Rectangle {
            readonly property var it: win.mat ? (win.slim && win.matTip >= 0 ? win.pages[win.matTip] : null) : win.railTip >= 0 && win.railTip < win.rail.length ? win.rail[win.railTip] : null
            visible: it !== null
            x: win.railW - 4
            y: win.railTipY + 2
            z: 50
            height: 36
            width: tipT.implicitWidth + 28
            radius: M3.sq ? 0 : M3.rk * (18)
            color: M3.inverseSurface
            T { id: tipT; anchors.centerIn: parent; text: parent.it ? I18n.t(parent.it.name) : ""; font.pixelSize: 13; font.weight: Font.Medium; color: M3.surface }
        }

        Item {
            id: pagesHolder
            x: pane.x
            y: pane.y + (win.mat ? 54 : 8)
            width: pane.width
            height: pane.height - (win.mat ? 62 : 16)
            clip: true


            PageSlot { nav: win; idx: 0; cur: win.page; file: "HomePage.qml"; id: homeSlot }
            PageSlot { nav: win; idx: 1; cur: win.page; file: "SoundsPage.qml" }
            PageSlot { nav: win; idx: 2; cur: win.page; file: "BarPage.qml" }
            PageSlot { nav: win; idx: 4; cur: win.page; file: "HyprlandPage.qml" }
            PageSlot { nav: win; idx: 5; cur: win.page; file: "RecorderPage.qml" }
            PageSlot { nav: win; idx: 6; cur: win.page; file: "IslandPage.qml" }
            PageSlot { nav: win; idx: 7; cur: win.page; file: "RofiPage.qml" }
            PageSlot { nav: win; idx: 8; cur: win.page; file: "ThemePage.qml" }
            PageSlot { nav: win; idx: 9; cur: win.page; file: "CursorsPage.qml" }
            PageSlot { nav: win; idx: 10; cur: win.page; file: "NotificationsPage.qml" }
            PageSlot { nav: win; idx: 11; cur: win.page; file: "LockPage.qml"; part: "lock" }
            PageSlot { nav: win; idx: 64; cur: win.page; file: "LockPage.qml"; part: "away" }
            PageSlot { nav: win; idx: 65; cur: win.page; file: "LockPage.qml"; part: "login" }
            PageSlot { nav: win; idx: 66; cur: win.page; file: "BootPage.qml" }
            PageSlot { nav: win; idx: 12; cur: win.page; file: "DesktopPage.qml" }
            PageSlot { nav: win; idx: 13; cur: win.page; file: "BlurPage.qml" }
            PageSlot { nav: win; idx: 60; cur: win.page; file: "SettingsLookPage.qml" }
            PageSlot { nav: win; idx: 69; cur: win.page; file: "ToolsPage.qml" }
            PageSlot { nav: win; idx: 70; cur: win.page; file: "StartupPage.qml" }
            PageSlot { nav: win; idx: 71; cur: win.page; file: "PhonePage.qml" }
            PageSlot { nav: win; idx: 72; cur: win.page; file: "EasePage.qml" }
            PageSlot { nav: win; idx: 73; cur: win.page; file: "ChangesPage.qml" }
            PageSlot { nav: win; idx: 67; cur: win.page; file: "ShapesPage.qml" }
            PageSlot { nav: win; idx: 14; cur: win.page; file: "InterfacePage.qml" }
            PageSlot { nav: win; idx: 16; cur: win.page; file: "GamingPage.qml" }
            PageSlot { nav: win; idx: 17; cur: win.page; file: "AboutPage.qml"; part: "about" }
            PageSlot { nav: win; idx: 61; cur: win.page; file: "AboutPage.qml"; part: "report" }
            PageSlot { nav: win; idx: 18; cur: win.page; file: "WallpaperPage.qml"; part: "pics" }
            PageSlot { nav: win; idx: 51; cur: win.page; file: "WallpaperPage.qml"; part: "live" }
            PageSlot { nav: win; idx: 52; cur: win.page; file: "WallpaperPage.qml"; part: "folders" }
            PageSlot { nav: win; idx: 53; cur: win.page; file: "WallpaperPage.qml"; part: "change" }
            PageSlot { nav: win; idx: 54; cur: win.page; file: "WallpaperPage.qml"; part: "options" }
            PageSlot { nav: win; idx: 19; cur: win.page; file: "FontsPage.qml" }
            PageSlot { nav: win; idx: 20; cur: win.page; file: "MotionPage.qml"; part: "style" }
            PageSlot { nav: win; idx: 55; cur: win.page; file: "MotionPage.qml"; part: "feel" }
            PageSlot { nav: win; idx: 56; cur: win.page; file: "MotionPage.qml"; part: "springs" }
            PageSlot { nav: win; idx: 57; cur: win.page; file: "MotionPage.qml"; part: "easing" }
            PageSlot { nav: win; idx: 58; cur: win.page; file: "MotionPage.qml"; part: "durations" }
            PageSlot { nav: win; idx: 59; cur: win.page; file: "MotionPage.qml"; part: "gesture" }
            PageSlot { nav: win; idx: 23; cur: win.page; file: "KeyboardPage.qml" }
            PageSlot { nav: win; idx: 25; cur: win.page; file: "WindowsPage.qml" }
            PageSlot { nav: win; idx: 26; cur: win.page; file: "RegionPage.qml" }
            PageSlot { nav: win; idx: 28; cur: win.page; file: "ScreenPage.qml" }
            PageSlot { nav: win; idx: 29; cur: win.page; file: "LookFeelPage.qml" }
            PageSlot { nav: win; idx: 30; cur: win.page; file: "KeybindsPage.qml" }
            PageSlot { nav: win; idx: 31; cur: win.page; file: "LanguagesPage.qml" }
            PageSlot { nav: win; idx: 34; cur: win.page; file: "StylesPage.qml" }
            PageSlot { nav: win; idx: 63; cur: win.page; file: "ChristmasPage.qml" }
            PageSlot { nav: win; idx: 41; cur: win.page; file: "CarePage.qml" }
            PageSlot { nav: win; idx: 35; cur: win.page; file: "UpdatePage.qml"; part: "update" }
            PageSlot { nav: win; idx: 62; cur: win.page; file: "UpdatePage.qml"; part: "more" }
            PageSlot { nav: win; idx: 42; cur: win.page; file: "CanvasPage.qml" }
            PageSlot { nav: win; idx: 43; cur: win.page; file: "HudPage.qml" }
            PageSlot { nav: win; idx: 44; cur: win.page; file: "KeysPage.qml" }
            PageSlot { nav: win; idx: 46; cur: win.page; file: "ExtrasPage.qml" }
            PageSlot { nav: win; idx: 47; cur: win.page; file: "TerminalPage.qml" }
            PageSlot { nav: win; idx: 48; cur: win.page; file: "AppsPage.qml" }
            PageSlot { nav: win; idx: 49; cur: win.page; file: "CheckPage.qml" }
            PageSlot { nav: win; idx: 50; cur: win.page; file: "SessionsPage.qml" }
            PageSlot { nav: win; idx: 45; cur: win.page; file: "UsagePage.qml" }
            PageSlot { nav: win; idx: 36; cur: win.page; file: "WindowRulesPage.qml" }
        }

        // Christmas (Fest.qml): lights along the top of the window
        Loader { z: 40; x: 8; y: -4; width: parent.width - 16; active: Fest.settings && Fest.lights !== "" && win.visible; sourceComponent: FairyLights { } }

        // ================= over the pages: the card with the name, the buttons, the tabs =================
        // V9.2.7: it stands at the beginning of the page and goes up with it (it stayed on top and took a third of a small window)
        Item {
            id: headLayer
            x: pagesHolder.x; y: pagesHolder.y; width: pagesHolder.width; height: pagesHolder.height
            clip: true
            property real lift: win.lift
            Behavior on lift { enabled: win.turning; NumberAnimation { duration: M3.d(380); easing.type: Easing.OutCubic } }
            // ================= the top of the pane: what this is, back, close =================
            PageHero {
                id: hero
                objectName: "noindex"
                win: win; home: homeSlot.pageItem
                x: 12; y: 4 - headLayer.lift; width: headLayer.width - 24
                visible: !win.mat && headLayer.lift < height + 12
                roomRight: win.slim ? 180 + searchBox.width : 172
            }
            component HeadBtn: Rectangle {
                id: hbn
                property string sym: ""
                property string gl: ""
                signal hit()
                width: 42; height: 42; radius: M3.sq ? 0 : M3.rk * (hbm.pressed ? 14 : 21)
                color: hero.plain ? (hbm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh) : M3.alpha(M3.inkPrimaryC, hbm.containsMouse ? 0.22 : 0.1)
                Behavior on radius { NumberAnimation { duration: 160 } }
                Behavior on color { ColorAnimation { duration: 140 } }
                Icon { anchors.centerIn: parent; name: hbn.sym; glyph: hbn.gl; size: 20; color: hero.plain ? M3.ink : M3.inkPrimaryC }
                MouseArea { id: hbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hbn.hit() }
            }
            // V10, the Material window: the name of the page and what it is for, plain
            Column {
                visible: win.mat && headLayer.lift < 90
                x: 26; y: 4 - headLayer.lift; width: parent.width - 52; spacing: 3
                T { kind: "title"; width: parent.width; elide: Text.ElideRight; font.pixelSize: 26; font.weight: Font.DemiBold
                    text: win.page === 0 && homeSlot.pageItem ? homeSlot.pageItem.greeting() + ", " + win.userName.charAt(0).toUpperCase() + win.userName.slice(1) : I18n.t(win.pages[win.page].name) }
                T { kind: "reading"; width: parent.width; elide: Text.ElideRight; font.pixelSize: 13; color: M3.inkDim; text: win.subOf(win.page) }
            }
            HeadBtn { id: closeBtn; visible: !win.mat; anchors.right: hero.right; anchors.rightMargin: 16; y: hero.y + (hero.bare ? 18 : 16); sym: "close"; gl: "\u00d7"; onHit: win.closeNow() }
            HeadBtn { id: backBtn; visible: !win.mat; anchors.right: closeBtn.left; anchors.rightMargin: 8; y: closeBtn.y; sym: "arrow_back"; gl: "\uf060"; onHit: win.goBack()
                opacity: win.page === 0 && win.hist.length === 0 ? 0.35 : 1 }
            // V9.2.2: the whole desktop dark or light, from every page
            HeadBtn { id: toneBtn; visible: !win.mat; anchors.right: backBtn.left; anchors.rightMargin: 8; y: closeBtn.y; sym: M3.light ? "dark_mode" : "light_mode"; gl: M3.light ? "\uf186" : "\uf185"
                onHit: { M3.light = !M3.light; Quickshell.execDetached([win.home + "/.local/bin/rice-tone", M3.light ? "light" : "dark"]) } }

            // ================= tabs: the pages of this group =================
            Item {
                id: tabs
                readonly property var list: win.curRail.pages
                visible: win.slim && !win.mat && list.length > 1          // (a big window has them in the side)
                x: 18
                y: win.mat ? 74 - headLayer.lift : hero.y + hero.height + 6
                width: headLayer.width - 36
                height: visible ? 44 : 0
                // many tabs (or a narrow window): they scroll sideways, the open one is kept in view
                Flickable {
                    id: tabFlick
                    anchors.fill: parent
                    clip: true
                    contentWidth: tabRow.width
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    Behavior on contentX { enabled: !tabWheel.active; NumberAnimation { duration: M3.d(320); easing.type: Easing.OutCubic } }
                    WheelScroll { id: tabWheel; flick: tabFlick; horizontal: true }
                    onWidthChanged: Qt.callLater(function() { tabFlick.keep(tabPill.it) })
                    function keep(it) {
                        if (!it || contentWidth <= width) { contentX = 0; return }
                        contentX = Math.max(0, Math.min(contentWidth - width, it.x - (width - it.width) / 2))
                    }
                // the pill under the open tab slides to it and stretches on the way
                Rectangle {
                    id: tabPill
                    // (the width of the row changes when its tabs are made: look again then)
                    readonly property var it: {
                        const k = tabs.list.indexOf(win.page)
                        return tabRow.width >= 0 && k >= 0 && k < tabRow.children.length ? tabRow.children[k] : null
                    }
                    x: tabRow.x + (it ? it.x : 0)
                    width: it ? it.width : 0
                    y: 4
                    height: 36
                    radius: M3.sq ? 0 : M3.rk * (18)
                    color: M3.tone.c
                    Behavior on color { ColorAnimation { duration: 240 } }
                    onItChanged: Qt.callLater(function() { tabFlick.keep(tabPill.it) })
                    Behavior on x { NumberAnimation { duration: M3.d(M3.bouncy ? 440 : 340); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 1.2 * Prefs.bounce } }
                    Behavior on width { NumberAnimation { duration: M3.d(M3.bouncy ? 440 : 340); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 1.2 * Prefs.bounce } }
                }
                Row {
                    id: tabRow
                    x: 0
                    height: 44
                    spacing: 6
                    Repeater {
                        model: tabs.list
                        delegate: Item {
                            id: tb
                            readonly property bool on: win.page === modelData
                            width: tbt.implicitWidth + 36
                            height: 44
                            Rectangle { x: 0; y: 4; width: parent.width; height: 36; radius: M3.sq ? 0 : M3.rk * (18); color: tb.on ? "transparent" : tbm.containsMouse ? M3.surfaceHighest : M3.surfaceC
                                Behavior on color { ColorAnimation { duration: 140 } } }
                            T {
                                id: tbt
                                anchors.centerIn: parent
                                text: I18n.t(win.pages[modelData].name)
                                font.pixelSize: 14
                                font.weight: tb.on ? Font.DemiBold : Font.Medium
                                color: tb.on ? M3.tone.ink : M3.inkDim
                                Behavior on color { ColorAnimation { duration: 180 } }
                            }
                            MouseArea { id: tbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.page = modelData }
                        }
                    }
                }
                }
            }

            // far down a long page: back up
            Rectangle {
                id: upBtn
                readonly property bool on: win.scroller !== null && win.lift > headLayer.height * 0.6
                anchors.right: parent.right; anchors.rightMargin: 22; anchors.bottom: parent.bottom; anchors.bottomMargin: 14
                width: 46; height: 46; radius: M3.sq ? 0 : M3.rk * (upM.pressed ? 15 : 23)
                color: upM.containsMouse ? M3.primary : M3.secondaryContainer
                opacity: on ? 1 : 0; visible: opacity > 0.01; scale: 0.7 + 0.3 * opacity
                Behavior on opacity { NumberAnimation { duration: 180 } } Behavior on color { ColorAnimation { duration: 140 } }
                Icon { anchors.centerIn: parent; name: "arrow_upward"; glyph: "\uf062"; size: 21; color: upM.containsMouse ? M3.inkPrimary : M3.inkSecondaryC }
                MouseArea { id: upM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); if (win.scroller) upA.restart() } }
                NumberAnimation { id: upA; target: win.scroller; property: "contentY"; to: 0; duration: M3.d(420); easing.type: Easing.OutCubic }
            }
        }

        // V10, the Material window: back and forward, and its name once the page is scrolled; dark or light, close
        Item {
            visible: win.mat
            x: pane.x; y: pane.y; width: pane.width; height: 54
            component PaneBtn: Rectangle {
                id: pb
                property string sym: ""
                property string gl: ""
                property bool dim: false
                signal hit()
                y: 8; width: 38; height: 38; radius: M3.sq ? 0 : M3.rk * (pbm.pressed ? 12 : 19)
                color: pbm.containsMouse && !dim ? M3.veil(0.1) : "transparent"; opacity: dim ? 0.35 : 1
                Behavior on radius { NumberAnimation { duration: 160 } }
                Behavior on color { ColorAnimation { duration: 140 } }
                Icon { anchors.centerIn: parent; name: pb.sym; glyph: pb.gl; size: 20; color: M3.ink }
                MouseArea { id: pbm; anchors.fill: parent; hoverEnabled: true; enabled: !pb.dim; cursorShape: Qt.PointingHandCursor; onClicked: pb.hit() }
            }
            PaneBtn { id: pBack; x: 14; sym: "arrow_back"; gl: "\uf060"; dim: win.hist.length === 0; onHit: win.goBack() }
            PaneBtn { id: pNext; x: 54; sym: "arrow_forward"; gl: "\uf061"; dim: win.ahead.length === 0; onHit: win.goAhead() }
            T { x: 104; anchors.verticalCenter: pBack.verticalCenter; width: parent.width - x - 110 - (win.slim ? 230 : 0); elide: Text.ElideRight; text: I18n.t(win.pages[win.page].name); font.pixelSize: 16; font.weight: Font.DemiBold
                opacity: win.lift > 46 ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } }
            PaneBtn { id: pClose; anchors.right: parent.right; anchors.rightMargin: 14; sym: "close"; gl: "\u00d7"; onHit: win.closeNow() }
            PaneBtn { anchors.right: pClose.left; anchors.rightMargin: 2; sym: M3.light ? "dark_mode" : "light_mode"; gl: M3.light ? "\uf186" : "\uf185"; onHit: toneBtn.hit() }
        }

        // ---------- search anything (a search bar; results drop down under it) ----------
        Rectangle {
            id: searchBox
            x: win.mat ? (win.slim ? pane.x + pane.width - 102 - width : 12) : win.slim ? headLayer.x + toneBtn.x - width - 8 : 14
            // (a small window has it beside the buttons: it goes up with them)
            y: win.mat ? (win.slim ? pane.y + 7 : 142) : win.slim ? headLayer.y + backBtn.y + 1 : 84
            opacity: win.slim && !win.mat ? Math.max(0, 1 - headLayer.lift / 40) : 1; visible: opacity > 0.01
            width: win.slim ? Math.max(120, Math.min(210, parent.width * 0.24)) : win.railW - (win.mat ? 24 : 28)
            height: win.slim ? (win.mat ? 40 : 42) : 46
            radius: M3.sq ? 0 : M3.rk * (height / 2)
            color: win.mat ? M3.alpha(M3.light ? M3.surfaceLowest : M3.surfaceHigh, searchIn.activeFocus ? 1 : 0.7) : searchIn.activeFocus ? M3.surfaceHighest : M3.surfaceHigh
            border.width: searchIn.activeFocus ? 2 : 0; border.color: M3.primary
            Behavior on color { ColorAnimation { duration: 160 } }
            Icon { name: "search"; glyph: "\uf002"; size: 19; x: 15; anchors.verticalCenter: parent.verticalCenter; color: searchIn.activeFocus ? M3.primary : M3.inkDim }
            TextInput {
                id: searchIn
                objectName: "searchIn"
                x: 46; width: parent.width - 80
                anchors.verticalCenter: parent.verticalCenter
                color: M3.ink
                font.family: Fonts.family("body")
                font.pixelSize: 14
                clip: true
                selectByMouse: true
                onTextChanged: { Prefs.poke(); if (activeFocus) Sfx.play("type"); win.runSearch(text) }
                Keys.onDownPressed: win.searchSel = Math.min(win.searchSel + 1, win.results.length - 1)
                Keys.onUpPressed: win.searchSel = Math.max(0, win.searchSel - 1)
                Keys.onReturnPressed: win.openResult(win.results[win.searchSel])
                Keys.onEnterPressed: win.openResult(win.results[win.searchSel])
                Keys.onEscapePressed: { text = ""; card.forceActiveFocus() }
            }
            T {
                x: 46; anchors.verticalCenter: parent.verticalCenter
                visible: searchIn.text.length === 0
                width: parent.width - 56; elide: Text.ElideRight
                text: I18n.t("Search settings")
                color: M3.inkDim; font.pixelSize: 14
            }
            Rectangle {
                visible: searchIn.text.length > 0
                width: 26; height: 26; radius: M3.sq ? 0 : M3.rk * (13)
                anchors.right: parent.right; anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                color: clrM.containsMouse ? M3.veil(0.12) : "transparent"
                T { anchors.centerIn: parent; text: "×"; font.pixelSize: 16; color: M3.inkDim }
                MouseArea { id: clrM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: searchIn.text = "" }
            }
            MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onClicked: searchIn.forceActiveFocus() }
        }

        // results: the setting, and where it is (page > section). V10: every row stays where it is and only what it says changes (they
        // used to travel to their new places: typing quickly, one over the other). New rows come in at the end, the box grows with them
        ListModel { id: found }
        function syncFound() {
            const n = win.results.length
            if (found.count > n) found.remove(n, found.count - n)
            for (let i = found.count, k = 0; i < n; i++, k++) found.append({ nth: k })
            resultList.contentY = 0
        }
        Connections { target: win; function onResultsChanged() { card.syncFound() } }
        Rectangle {
            id: resultBox
            readonly property bool open: searchIn.text.length > 0
            property real p: open ? 1 : 0
            Behavior on p { NumberAnimation { duration: resultBox.open ? 380 : 180; easing.type: resultBox.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
            visible: p > 0.01
            opacity: Math.min(1, p * 1.5)
            transformOrigin: win.slim ? Item.TopRight : Item.TopLeft; scale: 0.88 + 0.12 * p
            z: 50
            x: win.slim ? searchBox.x + searchBox.width - width : searchBox.x
            y: searchBox.y + searchBox.height + 8 - (1 - p) * 14
            width: 400
            readonly property real wantH: Math.min(parent.height - searchBox.y - searchBox.height - 28, win.results.length ? resultList.contentHeight + 16 : 116)
            height: wantH
            Behavior on height { enabled: resultBox.p > 0.5; NumberAnimation { duration: 340; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
            radius: M3.sq ? 0 : M3.rk * (M3.rL)
            color: M3.surfaceHigh
            border.width: 1
            border.color: M3.outlineVariant
            clip: true
        ListView {
            id: resultList
            x: 8; y: 8
            width: parent.width - 16
            height: resultBox.wantH - 16       // at once its full height (the box clips): rows below the edge come in like the others
            clip: true
            model: found
            currentIndex: win.searchSel
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            WheelScroll { flick: resultList }
            highlightFollowsCurrentItem: false
            // the chosen one: a tonal pill that glides
            highlight: Rectangle { opacity: win.results.length > 0 ? 1 : 0; width: resultList.width; height: 54; radius: M3.sq ? 0 : M3.rk * 18; color: M3.secondaryContainer; y: Math.max(0, win.searchSel) * 56; Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1 } } }
            delegate: Item {
                id: hit
                required property int index
                required property int nth
                readonly property var r: win.results[index] || keep || ({ label: "", kind: "" })
                property var keep: null                     // while it goes away it keeps its words
                onRChanged: { if (win.results[index]) keep = r; if (here) freshA.restart() }
                // in: one after another; later, when it says something else, only the words come in
                property bool here: false
                property real come: 0
                property real said: 1
                Component.onCompleted: comeA.start()
                SequentialAnimation { id: comeA; PauseAnimation { duration: Math.min(9, hit.nth) * 24 } ScriptAction { script: hit.here = true } NumberAnimation { target: hit; property: "come"; to: 1; duration: 300; easing.type: Easing.OutCubic } }
                NumberAnimation { id: freshA; target: hit; property: "said"; from: 0.35; to: 1; duration: 200; easing.type: Easing.OutCubic }
                opacity: come
                transform: Translate { y: (1 - hit.come) * 14 }
                readonly property bool sel: index === win.searchSel
                width: resultList.width; height: 54
                Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: M3.sq ? 0 : M3.rk * (hit.sel ? 13 : 19); color: hit.sel ? M3.primary : M3.surfaceHighest
                    Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                    Icon { anchors.centerIn: parent; size: 18; color: hit.sel ? M3.inkPrimary : M3.inkDim; glyph: "\uf002"
                        name: Symbols.of(I18n.en(hit.r.label || "")) || Symbols.of(I18n.en(hit.r.section || "")) || (win.pages[hit.r.page] ? Symbols.of(win.pages[hit.r.page].name) : "") || "tune" } }
                Column {
                    x: 58 + (1 - hit.said) * 8; width: parent.width - 70; opacity: hit.said
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    // what you typed stands out
                    T { textFormat: Text.StyledText; text: card.lit(hit.r.label || "", win.lastQuery); font.pixelSize: 14; font.weight: hit.sel ? Font.DemiBold : Font.Medium; width: parent.width; elide: Text.ElideRight; color: hit.sel ? M3.inkSecondaryC : M3.ink }
                    T {
                        text: hit.r.kind === "page" ? I18n.t("Page") : ((hit.r.pageName || "") + (hit.r.section && hit.r.section !== hit.r.label ? "  \u203a  " + hit.r.section : ""))
                        font.pixelSize: 11; color: M3.inkDim; width: parent.width; elide: Text.ElideRight
                    }
                }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onPositionChanged: win.searchSel = hit.index; onClicked: win.openResult(hit.r) }
            }
        }
            // nothing fits
            Row {
                visible: opacity > 0.01; opacity: win.results.length === 0 && resultBox.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260 } }
                x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 16
                Item { width: 56; height: 56; anchors.verticalCenter: parent.verticalCenter
                    Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.secondaryContainer; RotationAnimator on rotation { from: 0; to: 360; duration: 9000; loops: Animation.Infinite; running: resultBox.open && win.results.length === 0 } }
                    Icon { anchors.centerIn: parent; name: "search_off"; glyph: "\uf002"; size: 24; color: M3.inkSecondaryC } }
                T { anchors.verticalCenter: parent.verticalCenter; width: 280; text: I18n.t("Nothing found. Try other words, like \"blur\" or \"bar position\"."); wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim }
            }
        }
        function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
        function lit(t, q) {
            const w = (q || "").trim().toLowerCase().split(/\s+/)[0]
            const p = win.plain(t), i = w && p.length === t.length ? p.indexOf(win.plain(w)) : -1
            return i < 0 ? esc(t) : esc(t.slice(0, i)) + "<font color='" + M3.primary + "'><b>" + esc(t.slice(i, i + w.length)) + "</b></font>" + esc(t.slice(i + w.length))
        }


        // ---------- your profile picture (click it in the sidebar) ----------
        FacePicker { id: faceBox; onChanged: { faceReload.restart(); win.faceRev++ } }

        // ---------- V5.03: what is new (once after an update; Update Center shows it again) ----------
        WhatsNew { id: whatsNew; objectName: "whatsNew" }
        // V8.30: the welcome to a new version, with a walk through it; without one, the list above
        NewVersion { id: newVersion; onList: whatsNew.showNow() }

        // ---------- the tour (after the welcome intro, or rice-welcome tour) ----------
        Tour {
            id: tour
            objectName: "tour"
            onFinished: { card.forceActiveFocus(); win.tourOn = false }
            onActiveChanged: if (active) win.tourOn = true
            nav: win
            steps: [
                { title: I18n.t("Welcome to %1", "DarkShadowShell Reimagined"), art: "welcome", icon: "waving_hand", page: 0,
                  body: I18n.t("A one-minute tour: where things are on your desktop and in Settings. Enter or the arrow keys move on, Esc ends it.") },
                { title: I18n.t("The Dynamic island"), art: "island", spot: "island", icon: "smart_display",
                  body: I18n.t("The pill in the middle of your bar. It shows the time and the weather, and grows for music, the volume, workspace changes, recordings and notifications.") },
                { title: I18n.t("Click the island for more"), art: "islandCard", spot: "island", icon: "touch_app",
                  body: I18n.t("A left click opens Today (calendar and weather), a right click System (CPU, GPU and memory, live). About and Music are tabs inside. Scroll over the island to change the volume.") },
                { title: I18n.t("Find anything"), r: 15, icon: "search",
                  body: I18n.t("Type what you want to change, like \"blur\", \"bar position\" or \"terminal\", and jump right to it."),
                  rect: function() { return { x: searchBox.x - 5, y: searchBox.y - 5, w: searchBox.width + 10, h: searchBox.height + 10 } } },
                { title: I18n.t("Every part has a place"), r: 18, icon: "menu",
                  body: I18n.t("Wallpaper, Appearance, Motion, Desktop, Bar, Sound, System, Gaming and About. Click one and its pages open under it."),
                  rect: function() { if (win.mat) return { x: 4, y: 196, w: win.railW - 8, h: card.height - 210 }; return { x: navFlick.x - 6, y: navFlick.y - 6, w: navFlick.width + 12, h: Math.min(navFlick.height, railCol.height) + 12 } } },
                { title: I18n.t("Bar & launcher"), page: 2, r: 14, icon: "toolbar",
                  body: I18n.t("The bar's look and place, its modules, the Dynamic island's own settings (what it shows, what a click opens) and the app launcher (%1).", win.niri ? "Super + D" : "Super + R"),
                  rect: function() { return win.railRect(2) } },
                { title: I18n.t("Wallpaper and colors"), page: 18, r: 14, icon: "wallpaper",
                  body: I18n.t("Super + W picks a wallpaper, and the colors of everything follow it. Appearance has the styles, colors, fonts and cursors."),
                  rect: function() { return win.railRect(18) } },
                { title: I18n.t("Desktop: Look & Feel and widgets"), page: 29, r: 14, icon: "desktop_windows",
                  body: I18n.t("Look & Feel: your terminal, shell and fastfetch. Widgets: a clock, weather, music and more on the desktop (Super + Alt + W moves them). Windows: gaps, borders, corners."),
                  rect: function() { return win.railRect(29) } },
                { title: I18n.t("Every key in one place"), page: 30, r: 20, icon: "keyboard", art: "keys",
                  body: I18n.t("System > Keybinds lists all the keys, in groups, with a search. Start with these three. Super is the key with the Windows logo."),
                  rect: function() { return win.rectOf(pagesHolder, 4) } },
                { title: I18n.t("Gaming"), page: 16, r: 14, icon: "sports_esports",
                  body: I18n.t("One switch for games: no animations, blur or gaps while you play, and the game bar (Super + G)."),
                  rect: function() { return win.railRect(16) } },
                { title: I18n.t("This is you"), page: 0, r: 22, icon: "account_circle",
                  body: I18n.t("Click your picture to change it, it shows on the lock screen too."),
                  rect: function() { if (win.mat) return { x: 8, y: 66, w: win.railW - 16, h: 72 }; return { x: profile.x - 5, y: profile.y - 5, w: profile.width + 10, h: profile.height + 10 } } },
                { title: I18n.t("That's it!"), r: 20, icon: "celebration",
                  body: I18n.t("Open Settings any time with Super + U. The tour is in System > Keybinds (Show me around). Have fun with your desktop."),
                  rect: function() { return win.rectOf(win.mat ? pClose : closeBtn, 6) } }
            ]
        }
        Process {
            // the welcome intro leaves this file behind when it opens Settings
            id: tourCheck
            running: true
            command: ["bash", "-c", "f=\"$HOME/.cache/rice/settings-tour\"; [ -e \"$f\" ] && rm -f \"$f\" && echo 1 || echo 0"]
            stdout: StdioCollector { onStreamFinished: if (text.trim() === "1") tourDelay.start() }
        }
        Timer { id: tourDelay; interval: 650; onTriggered: { win.page = 0; tour.start() } }

        // the click sound for everything clickable in Settings (Sfx & sounds)
        SfxTap {}

        // what just happened: "Up to date", "Applied" ...
        Toast { anchors.right: parent.right; anchors.rightMargin: 30; anchors.bottom: parent.bottom; anchors.bottomMargin: 30; z: 60; onActed: win.page = 35 }
    }

    LanguageChoice {
        id: languageChoice
        onApplied: function(code) {
            win.status = I18n.t("Language saved. Reopen running applications to update their language.")
            win.languageApplied(code)
        }
        onFailed: function(message) { win.status = message }
    }
}

// ---------- during the tour: the whole screen goes dark (wallpaper, bar, widgets), only Settings stays lit ----------
PanelWindow {
    id: dimWin
    readonly property bool want: win.tourOn
    // where the Settings window is on this monitor (hyprctl), plus a little room for its border
    property real hx: 0
    property real hy: 0
    property real hw: 0
    property real hh: 0
    property real k: 0
    visible: k > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-tour-dim"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // clicks on the dark part go nowhere, clicks on Settings go to Settings
    mask: Region { item: dimAll; Region { item: dimHole; intersection: Intersection.Subtract } }
    Item { id: dimAll; anchors.fill: parent }
    Item { id: dimHole; x: dimWin.hx; y: dimWin.hy; width: dimWin.hw; height: dimWin.hh }

    onWantChanged: { dimK.to = want ? 1 : 0; dimK.restart(); if (want) dimWhere.running = true }
    NumberAnimation { id: dimK; target: dimWin; property: "k"; duration: 420; easing.type: Easing.OutCubic }
    Process {
        id: dimWhere
        // "MONITOR x y w h" of the Settings window (Hyprland or niri), relative to its monitor
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-wm\" window 'Rice Settings'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const w = text.trim().split(" ")
                if (w.length < 5) return
                for (let j = 0; j < Quickshell.screens.length; j++)
                    if (Quickshell.screens[j].name === w[0]) dimWin.screen = Quickshell.screens[j]
                dimWin.hx = Number(w[1]) - 3; dimWin.hy = Number(w[2]) - 3
                dimWin.hw = Number(w[3]) + 6; dimWin.hh = Number(w[4]) + 6
            }
        }
    }
    // follow the window if it is moved during the tour
    Timer { interval: 500; repeat: true; running: dimWin.want; onTriggered: if (!dimWhere.running) dimWhere.running = true }

    // the tour can light the Dynamic island too (in the middle of the bar, at the top or the bottom)
    property var bar: ({})
    readonly property bool spotOn: win.tourSpot === "island"
    property real sk: 0
    Behavior on sk { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
    onSpotOnChanged: { sk = spotOn ? 1 : 0; if (spotOn) barProc.running = true }
    Process {
        id: barProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-bar\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { dimWin.bar = JSON.parse(text) } catch (e) { } } }
    }
    readonly property real iw: 460 * sk
    readonly property real ih: ((bar.height ? bar.height : 38) + 26) * sk
    readonly property real ix: (width - iw) / 2
    readonly property real iy: bar.position === "bottom" ? height - ih - 4 : 4
    onIwChanged: shade.requestPaint()
    onHxChanged: shade.requestPaint()
    onHyChanged: shade.requestPaint()
    onHwChanged: shade.requestPaint()
    onHhChanged: shade.requestPaint()

    Canvas {
        id: shade
        anchors.fill: parent
        opacity: dimWin.k
        function hole(c, x, y, w, h, r) {
            if (w <= 0 || h <= 0) return
            r = Math.min(r, w / 2, h / 2)
            c.moveTo(x + r, y); c.arcTo(x + w, y, x + w, y + h, r); c.arcTo(x + w, y + h, x, y + h, r)
            c.arcTo(x, y + h, x, y, r); c.arcTo(x, y, x + w, y, r); c.closePath()
        }
        onPaint: {
            const c = getContext("2d")
            c.reset()
            c.fillStyle = Qt.rgba(0, 0, 0, 0.88)
            c.fillRule = Qt.OddEvenFill
            c.beginPath()
            c.rect(0, 0, width, height)
            hole(c, dimWin.hx, dimWin.hy, dimWin.hw, dimWin.hh, 14)
            hole(c, dimWin.ix, dimWin.iy, dimWin.iw, dimWin.ih, dimWin.ih / 2)
            c.fill()
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }
    // the island's outline, in your key color
    Rectangle {
        visible: dimWin.sk > 0.02
        property real pulse: 1
        opacity: dimWin.k * dimWin.sk * pulse
        x: dimWin.ix - 4; y: dimWin.iy - 4; width: dimWin.iw + 8; height: dimWin.ih + 8
        radius: M3.sq ? 0 : M3.rk * (height / 2)
        color: "transparent"
        border.width: 3
        border.color: M3.primary
        SequentialAnimation on pulse {
            running: dimWin.spotOn; loops: Animation.Infinite
            NumberAnimation { from: 1; to: 0.45; duration: 1200; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.45; to: 1; duration: 1200; easing.type: Easing.InOutSine }
        }
    }
}
}
