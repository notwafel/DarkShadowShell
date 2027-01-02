import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// SUPER + W: your wallpapers on a Material 3 hero carousel. The one in focus is big in the middle, the ones next to
// it get narrower the farther they are, so you see a lot of them without a wall of pictures. Wheel, arrows or a
// click move the focus; Enter (or a click on the big one) sets it. Type to search; Tab goes through All, Pictures
// and Live. Esc or a click outside closes it.
// Light on memory: only 15 cards are ever made (they show whatever is near the focus), the pictures are the small
// previews of rice-walls, and only the big card loads the wallpaper itself (sharp), once you stay on it. V9.1.9: every card
// draws itself in one go (wallcard.frag). Before, all of them went into a layer as wide as the screen, their shapes into a
// second one and a mask over both, on every frame: that was what stuttered on a laptop.
// Settings > Wallpaper can turn this picker off, or the shell's wallpapers altogether (rice-walls picker|manage).
// V9.1.9: four ways to look (the button beside the colors, or Ctrl+1 to 5). Stage: the wallpaper over the whole screen, as it
// would be, with a rail of the others below (WallStage.qml). Grid: many at once (WallGrid.qml). The carousel, and Coverflow
// (the cards turn in 3D around the one in the middle). Your wallpapers can be looked up by color too (rice-walls reads them).
// V10: the Gallery, the first of them: the big ones turn around the middle, all about the one you look at stands on the left
// (WallInfo.qml) and a strip of every one along the bottom. And the tab Workshop: Wallpaper Engine's, from Steam (rice-workshop).
// A star (or Ctrl+S) keeps one in Favourites, a tab of its own. ~/.config/rice/walls-view and walls-favs.json.
PanelWindow {
    screen: Mon.screen
    id: wp
    property bool open: false
    property real t: 0
    Behavior on t { NumberAnimation { duration: Look.ms(wp.open ? 640 : 300); easing.type: Easing.Linear } }
    function ease(p) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, p)), 4) }
    function clamp01(p) { return Math.max(0, Math.min(1, p)) }
    readonly property real et: open ? ease(t) : 1 - Math.pow(1 - clamp01(t), 1.6)      // (on the way out it is seen leaving from the start)
    readonly property real seen: open ? clamp01(et * 1.4) : et * et
    onOpenChanged: {
        t = open ? 1 : 0
        if (open) { query = ""; search.text = ""; leaveA.stop(); leave = 0; dir = 0; kind = "all"; want = "all"; hue = ""; more = ""; centered = false; tries = 0; list.running = true; prefsP.running = true; focusT.restart() }
    }
    NPal { id: pal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }

    visible: open || (t > 0.01 && !closeT.done)
    // if the closing animation ever stalls (the compositor sent no frames for a moment), it still goes away
    Timer { id: closeT; property bool done: false; interval: Look.ms(300) + 680; running: !open; onRunningChanged: if (running) done = false; onTriggered: done = true }
    // V9.1.3: (the timer is still "done" from the last time: the window went away and came back at the start of every close)
    Connections { target: wp; function onOpenChanged() { if (wp.open) closeT.done = false } }
    NiriBlur { win: wp; items: wp.stage || wp.gallery ? [bar] : wp.grid ? [bar, gridL.item] : [bar] }
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-walls"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Trigger { name: "walls-open"; fresh: true; onFired: function(l) { wp.open = !wp.open } }

    // ---------- the wallpapers ----------
    property var all: []
    property string listText: ""
    property string current: ""
    property string now: ""                           // its picture (of a live one: a frame)
    property int dirs: 1
    property bool loaded: false
    property string query: ""
    property string kind: "all"                       // all | pics | live | favs | net | shop
    // V10: another tab: what is there goes out to one side, the new ones come from the other, one after the other. `want` is the
    // tab you chose (its sign is lit at once), `kind` the one that is shown
    property string want: "all"
    readonly property var tabs: ["all", "pics", "live", "favs", "net", "shop"]
    property int dir: 0                               // 1: the new ones come from the right, -1: from the left, 0: from below
    property real leave: 0                            // 0 there .. 1 gone
    NumberAnimation { id: leaveA; target: wp; property: "leave"; to: 1; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.away
        onFinished: { wp.leave = 0; if (wp.kind === wp.want) ftA.restart(); else wp.kind = wp.want } }
    function turn(k) {
        if (k === want || tabs.indexOf(k) < 0) return
        Sfx.play("click")
        dir = tabs.indexOf(k) > tabs.indexOf(want) ? 1 : -1; want = k; more = ""
        if (leaveA.running) return
        leaveA.duration = Look.ms(shown.length > 0 ? 210 : 60); leaveA.restart()
    }
    function step(by) { turn(tabs[(tabs.indexOf(want) + by + tabs.length) % tabs.length]) }
    // how far the parts beside the cards are in (all about it, the strip, the line below)
    readonly property real tk: open ? ease(ft / 0.7) * (1 - leave) : 1
    readonly property real tx: open ? dir * 90 * (1 - ease(ft / 0.7)) - dir * 90 * leave : 0
    // V6.55: the view, and your favourites (paths)
    property string view: "gallery"                   // gallery | stage | grid | carousel | coverflow
    readonly property var views: ["gallery", "stage", "grid", "carousel", "coverflow"]
    readonly property bool gallery: view === "gallery"
    readonly property bool flow: view === "coverflow" || gallery
    readonly property bool stage: view === "stage"
    readonly property bool grid: view === "grid"
    // the second row under the toolbar: "" | view | hue
    property string more: ""
    property string hue: ""
    readonly property var hues: ["red", "orange", "yellow", "green", "teal", "blue", "purple", "pink", "grey"]
    readonly property var hueColor: ({ red: "#ef5350", orange: "#ffa04d", yellow: "#ffd54f", green: "#66bb6a", teal: "#4db6ac", blue: "#5c9dff", purple: "#a67cf0", pink: "#f48fb1", grey: "#9aa0a6" })
    readonly property var hueHave: { const o = {}; for (const w of all) for (const h of (w.hues || [])) o[h] = (o[h] || 0) + 1; return o }
    property var favs: []
    function isFav(path) { return favs.indexOf(path) >= 0 }
    function keep(file, text) { Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.config/rice\" && printf '%s\\n' \"$2\" > \"$HOME/.config/rice/$1\"", "_", file, text]) }
    function toggleFav(path) {
        if (!path || path.indexOf("net:") === 0 || path.indexOf("shop:") === 0) return
        favs = isFav(path) ? favs.filter(function(x) { return x !== path }) : favs.concat([path])
        keep("walls-favs.json", JSON.stringify(favs))
        Sfx.play("click")
        starPop.restart()
    }
    function setView(v) { if (v === view || views.indexOf(v) < 0) return; dir = 0; view = v; keep("walls-view", v); go(sel, true); ftA.restart() }
    function setHue(h) { dir = 0; hue = hue === h ? "" : h; centered = false; center(); centered = true; ftA.restart() }
    Process {
        id: prefsP
        command: ["bash", "-c", "cat \"$HOME/.config/rice/walls-view\" 2>/dev/null; echo; cat \"$HOME/.config/rice/walls-favs.json\" 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n")
            const v = (l[0] || "").trim()
            wp.view = wp.views.indexOf(v) >= 0 ? v : "gallery"
            try { const f = JSON.parse(l.slice(1).join("\n").trim() || "[]"); if (Array.isArray(f)) wp.favs = f.filter(function(x) { return typeof x === "string" }) } catch (e) { }
        } }
    }
    // ---------- V10: the Workshop: what Steam brought to this computer, or (shopFind) what there is to find ----------
    readonly property bool shop: kind === "shop"
    property bool shopFind: false
    property var shopHave: ({ steam: true, engine: true, player: true, hidden: 0, items: [] })
    property var shopItems: []
    property var shopThumbs: ({})
    property bool shopMore: false
    property string shopWhy: ""
    property int shopPage: 0
    property string shopAsked: "-"
    readonly property string shopBin: Quickshell.env("HOME") + "/.local/bin/rice-workshop"
    Process { id: haveP; command: [wp.shopBin, "list"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); if (JSON.stringify(j) !== JSON.stringify(wp.shopHave)) wp.shopHave = j } catch (e) { } } } }
    // Steam puts a new one there while you wait
    Timer { interval: 6000; running: wp.open && wp.shop; repeat: true; triggeredOnStart: true; onTriggered: if (!haveP.running) haveP.running = true }
    Process { id: shopP
        property bool first: true
        stdout: SplitParser { onRead: function(line) {
            let j; try { j = JSON.parse(line) } catch (e) { return }
            if (j.thumb) { const n = Object.assign({}, wp.shopThumbs); n[j.thumb] = j.file; wp.shopThumbs = n; return }
            if (!j.items) return
            wp.shopWhy = j.why || ""; wp.shopMore = j.more === true
            const seen = {}, old = shopP.first ? [] : wp.shopItems; for (const o of old) seen[o.id] = true
            wp.shopItems = old.concat(j.items.filter(function(x) { return !seen[x.id] }))
            if (shopP.first) { wp.go(0, true); ftA.restart() }
        } }
        onExited: wp.shopLook() }
    function shopAsk(page) {
        const q = query.trim()
        if (page === 1 && q === shopAsked && shopWhy === "") return
        if (shopP.running) { if (page === 1) shopT.restart(); return }
        if (page === 1) { shopAsked = q; shopWhy = "" }
        shopPage = page; shopP.first = page === 1
        shopP.command = [shopBin, "search", String(page)].concat(q === "" ? [] : [q]); shopP.running = true
    }
    function shopLook() { if (shop && shopFind && open && shopMore && shopItems.length > 0 && sel > shopItems.length - 8) shopAsk(shopPage + 1) }
    Timer { id: shopT; interval: 650; onTriggered: if (wp.shop && wp.shopFind && wp.open) wp.shopAsk(1) }
    onShopFindChanged: { go(0, true); ftA.restart(); if (shopFind) shopAsk(1) }
    function steam(id) { Sfx.play("click"); Quickshell.execDetached([shopBin, "open"].concat(id ? [id] : [])) }

    readonly property int nLive: all.filter(function(w) { return w.live === true }).length
    // V9.5.0: your screens [{name, label, main, own, current}], and the one the next wallpaper is for ("" = all of them)
    property var screens: []
    readonly property bool many: screens.length > 1
    property string target: ""
    function aim(n) { target = n; mark(); setB.pop() }
    // the wallpaper that counts as "In use" (the check): the one of the screen you chose
    function mark() {
        const s = screens.find(function(x) { return x.name === wp.target })
        current = !many ? mainNow : s ? s.current : screens.some(function(x) { return x.own }) ? "" : mainNow
    }
    property string mainNow: ""
    readonly property string targetName: { const s = screens.find(function(x) { return x.name === wp.target }); return s ? s.label || s.name : "" }
    // V9.1.8: the tab Internet (rice-wallnet): what you type is asked there, a found one is fetched when you set it
    readonly property bool net: kind === "net"
    property string netSrc: "wallhaven"
    property var netSrcs: [{ id: "wallhaven", name: "Wallhaven", key: false, needs: false }]
    property var netItems: []                         // {key, name, by, w, h, src}
    property var netThumbs: ({})
    property int netPage: 0
    property bool netMore: false
    property string netWhy: ""
    property string netKey: ""                        // the one that is being fetched
    property real netPart: 0
    property string netAsked: "-"
    Process { id: srcP; command: [Quickshell.env("HOME") + "/.local/bin/rice-wallnet", "sources"]; stdout: StdioCollector { onStreamFinished: { try { wp.netSrcs = JSON.parse(text) } catch (e) { } } } }
    Process { id: netP
        property bool first: true
        stdout: SplitParser { onRead: function(line) {
            let j; try { j = JSON.parse(line) } catch (e) { return }
            if (j.thumb) { const n = Object.assign({}, wp.netThumbs); n[j.thumb] = j.file; wp.netThumbs = n; return }
            if (!j.items) return
            wp.netWhy = j.why || ""; wp.netMore = j.more === true
            const seen = {}; const old = netP.first ? [] : wp.netItems; for (const o of old) seen[o.key] = true
            wp.netItems = old.concat(j.items.filter(function(x) { return !seen[x.key] }))
            if (netP.first) { wp.go(0, true); ftA.restart() }
        } }
        onExited: wp.netLook()
    }
    property bool netAgain: false
    function netAsk(page) {
        const w = netSrc + " " + query.trim()
        if (page === 1) { if (w === netAsked && netWhy === "") return; netAsked = w; netWhy = "" }
        if (netP.running) { if (page > 1) return; netAgain = true; netP.running = false; return }
        netPage = page; netP.first = page === 1
        netP.command = [Quickshell.env("HOME") + "/.local/bin/rice-wallnet", "search", netSrc, String(page)].concat(query.trim() === "" ? [] : [query.trim()]); netP.running = true
    }
    // the one that was asked while another answer was still coming in; the next page when you come near the end
    function netLook() { if (netAgain) { netAgain = false; netAsked = "-"; netAsk(1) } else if (net && open && netMore && netItems.length > 0 && sel > netItems.length - 9) netAsk(netPage + 1) }
    onSelChanged: if (net) netLook(); else if (shop) shopLook()
    onNetSrcChanged: if (net) { netItems = []; netAsk(1) }
    Timer { id: netT; interval: 650; onTriggered: if (wp.net && wp.open) wp.netAsk(1) }
    Process { id: getP
        stdout: SplitParser { onRead: function(line) {
            let j; try { j = JSON.parse(line) } catch (e) { return }
            if (j.part !== undefined) wp.netPart = j.part
            if (j.path) { wp.netPart = 1; if (wp.open || wp.t > 0) wp.apply(j.path); list.running = true }
            if (j.why) wp.netWhy = "get"
        } }
        onExited: wp.netKey = "" }
    function fetch(w) { if (getP.running) return; netKey = w.net.key; netPart = 0; if (netWhy === "get") netWhy = ""; Sfx.play("click"); getP.command = [Quickshell.env("HOME") + "/.local/bin/rice-wallnet", "get", w.net.key]; getP.running = true }
    // Enter, a click on the big one, the button
    function isNow(w) { return w.net ? current.indexOf("/" + w.net.key + ".") >= 0 : w.path === current }
    function take(w) { if (!w) return; if (w.shop) steam(w.shop.id); else if (w.net) fetch(w); else apply(w.path) }
    readonly property var shown: {
        if (wp.net) return netItems.map(function(x) { const f = wp.netThumbs[x.key] || ""; return { path: "net:" + x.key, name: x.by && x.by !== "Wallhaven" ? x.by + "  ·  " + x.w + " × " + x.h : x.w + " × " + x.h, thumb: f, live: false, net: x } })
        const q = query.toLowerCase()
        if (wp.shop) return wp.shopFind ? shopItems.map(function(x) { return { path: "shop:" + x.id, name: x.name, thumb: wp.shopThumbs[x.id] || "", live: true, shop: x } })
            : shopHave.items.filter(function(x) { return q === "" || x.name.toLowerCase().indexOf(q) >= 0 || x.tags.join(" ").toLowerCase().indexOf(q) >= 0 }).map(function(x) { return { path: x.path, name: x.name, thumb: x.thumb, live: true, mine: x } })
        return all.filter(function(w) {
            if (wp.kind === "pics" && w.live === true) return false
            if (wp.kind === "live" && w.live !== true) return false
            if (wp.kind === "favs" && wp.favs.indexOf(w.path) < 0) return false
            if (wp.hue !== "" && (w.hues || []).indexOf(wp.hue) < 0) return false
            return q === "" || w.name.toLowerCase().indexOf(q) >= 0
        })
    }
    property int sel: 0
    // where the carousel is (it glides to `sel`); `snap` puts it there at once (opening, a new search)
    property real pos: 0
    property bool snap: true
    Behavior on pos { enabled: !wp.snap; NumberAnimation { duration: 460; easing.type: Easing.OutQuint } }
    property int way: 1                                // where you went last, for the stage
    function go(i, now) {
        if (shown.length === 0) { sel = 0; return }
        const n = shown.length
        const to = loop ? ((i % n) + n) % n : Math.max(0, Math.min(n - 1, i))
        // in a ring the short way round
        let by = loop && !now ? to - ((goal % n) + n) % n : to - goal
        if (loop && !now) by = by > n / 2 ? by - n : by < -n / 2 ? by + n : by
        if (by !== 0) way = by > 0 ? 1 : -1
        sel = to
        snap = !!now; goal = now ? to : goal + by; pos = goal; snap = false
    }
    // V9.1.9: enough of them to fill both sides: after the last one comes the first
    readonly property bool loop: !grid && !net && !shop && shown.length > 2 * reach + 1
    property int goal: 0
    function nth(i) { const n = shown.length; return n === 0 ? null : loop ? shown[((i % n) + n) % n] : i >= 0 && i < n ? shown[i] : null }
    property bool centered: false
    function center() {
        for (let i = 0; i < shown.length; i++) if (shown[i].path === current) { go(i, true); return }
        go(0, true)
    }
    onShownChanged: { if (centered && !net && !shop) go(Math.min(sel, shown.length - 1), true) }
    onQueryChanged: if (open) { if (net) netT.restart(); else if (shop && shopFind) shopT.restart(); else { dir = 0; go(0, true); ftA.restart() } }
    onKindChanged: if (open && kind === "net") { srcP.running = true; go(0, true); ftA.restart(); netAsk(1) } else if (open) { centered = false; center(); centered = true; ftA.restart() }
    // the list changed (you typed, another chip): the cards come in again
    property real ft: 1
    NumberAnimation { id: ftA; target: wp; property: "ft"; from: 0; to: 1; duration: Look.ms(wp.dir !== 0 ? 700 : 480); easing.type: Easing.Linear }

    Process {
        id: list
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-walls\" list"]
        stdout: StdioCollector { onStreamFinished: {
            // only when something changed: a new list makes every card load its picture again
            if (text !== wp.listText) {
                try {
                    const j = JSON.parse(text)
                    wp.listText = text
                    wp.all = j.walls || []; wp.mainNow = j.current || ""; wp.screens = j.screens || []
                    // some screen has its own: the main one is chosen, so nothing changes on the others by mistake
                    if (!wp.centered) { const m = wp.screens.find(function(x) { return x.main }); wp.target = wp.many && m && wp.screens.some(function(x) { return x.own }) ? m.name : "" }
                    if (!wp.screens.some(function(x) { return x.name === wp.target })) wp.target = ""
                    wp.mark(); wp.now = j.still || ""; wp.dirs = (j.dirs || []).length
                } catch (e) { }
            }
            wp.loaded = true
            if (!wp.centered) { wp.center(); wp.centered = true }
        } }
    }
    // previews and colors are made in the background the first time: look again a bit later (only while some are missing)
    readonly property bool missing: all.some(function(w) { return !w.thumb || w.thumb === w.path || w.cols === undefined })
    property int tries: 0
    Timer { interval: wp.tries < 5 ? 1500 : 4000; running: wp.open && wp.missing && wp.tries < 60; repeat: true; onTriggered: { wp.tries++; if (!list.running) list.running = true } }
    function apply(path) {
        current = path
        Sfx.play("click")
        pulse.restart()
        if (many) {
            // what is on which screen now, told right away (the list is read again when the picker opens)
            const all_ = target === ""
            screens = screens.map(function(x) { return all_ ? Object.assign({}, x, { current: path, own: false }) : Object.assign({}, x, { own: !x.main, current: x.name === wp.target ? path : x.current }) })
            const m = screens.find(function(x) { return x.main }); if (m) mainNow = m.current
            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-walls", "set", path, "--on", all_ ? "all" : target])
        } else Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-dashboard\" wall \"$1\"", "_", path])
        listText = ""
    }
    function shuffle() { if (shown.length > 1) { let i = sel; while (i === sel) i = Math.floor(Math.random() * shown.length); go(i); take(shown[i]) } }
    Timer { id: focusT; interval: 60; onTriggered: search.forceActiveFocus() }
    // the wheel: one wallpaper per notch; a touchpad adds up until it is one
    property real wheelAcc: 0
    function wheel(dx) {
        wheelAcc += dx
        while (Math.abs(wheelAcc) >= 120) { const s = wheelAcc > 0 ? 1 : -1; go(sel + s); wheelAcc -= 120 * s }
    }

    // ---------- the scrim: a click outside closes ----------
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.5 * wp.et)
        MouseArea { anchors.fill: parent; onClicked: wp.open = false
            onWheel: function(e) { wp.wheel(-(e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x)) } }
    }

    // the wallpaper itself is read when you stay on it, not for every one you pass: a big one held up the previews
    property bool still: false
    readonly property bool at: open && Math.abs(pos - goal) < 0.01
    onAtChanged: if (at) stillT.restart(); else { stillT.stop(); still = false }
    Timer { id: stillT; interval: 140; onTriggered: wp.still = wp.at }

    // ---------- the carousel ----------
    // hero card H wide; the next ones L1, then thin strips S (all as tall as the hero, a little shorter farther out)
    // (the stage: the same row, small, along the bottom)
    readonly property real carH: stage ? Math.max(110, Math.min(176, height * 0.155)) : gallery ? Math.min(height * 0.56, (width - side) * 0.36) : Math.min(height * 0.5, 470)
    readonly property real heroW: stage ? carH * 1.6 : Math.min(width * 0.5, carH * 1.62)
    readonly property real l1W: stage ? carH * 0.82 : heroW * 0.36
    readonly property real stripW: stage ? carH * 0.46 : Math.max(40, heroW * 0.12)
    readonly property real gap: 10
    readonly property int reach: stage ? Math.max(7, Math.min(16, Math.ceil((width / 2 - heroW / 2 - l1W) / (stripW + gap)) + 1)) : 7    // cards on each side of the focus
    // the middle of the card `a` places from the focus, and its width (between whole places: in between)
    function anchorC(a) {
        if (a <= 0) return 0
        const c1 = heroW / 2 + gap + l1W / 2
        if (a <= 1) return c1
        return c1 + l1W / 2 + gap + stripW / 2 + (a - 2) * (stripW + gap)
    }
    function anchorW(a) { return a <= 0 ? heroW : (a <= 1 ? l1W : stripW) }
    // "dark-forest" as you would write it
    function nice(w) { if (w.net) return w.name; const n = w.name.replace(/[-_]+/g, " ").trim(); return n === "" ? w.name : n[0].toUpperCase() + n.slice(1) }
    function enc(p) { return p.split("/").map(encodeURIComponent).join("/") }
    function lerp(f, a, b) { return a + (b - a) * f }
    // Coverflow (V6.55): every card as big, the side ones turned toward the middle and stacked close together
    readonly property real side: gallery ? Math.min(340, width * 0.24) + 40 : 0      // what stands on the left of the gallery
    readonly property real cfW: gallery ? carH * 1.62 : Math.min(width * 0.42, carH * 1.5)
    function cfx(d) { const ad = Math.abs(d), s = d < 0 ? -1 : 1; return s * (ad <= 1 ? ad * cfW * (gallery ? 0.74 : 0.66) : cfW * (gallery ? 0.74 : 0.66) + (ad - 1) * cfW * (gallery ? 0.24 : 0.17)) }
    function cx(d) { if (flow) return cfx(d); const ad = Math.abs(d), a = Math.floor(ad), f = ad - a; return (d < 0 ? -1 : 1) * lerp(f, anchorC(a), anchorC(a + 1)) }
    function cw(d) { if (flow) return cfW; const ad = Math.abs(d), a = Math.floor(ad), f = ad - a; return lerp(f, anchorW(a), anchorW(a + 1)) }
    function chh(d) { if (stage) return carH * (1 - 0.2 * Math.min(1, Math.abs(d))); if (flow) return carH * (1 - 0.24 * Math.min(1, Math.abs(d))); return carH * (1 - 0.1 * Math.min(1, Math.abs(d)) - 0.025 * Math.max(0, Math.min(3, Math.abs(d) - 1))) }
    function ry(d) { return flow ? -Math.max(-1, Math.min(1, d)) * (gallery ? 52 : 44) : 0 }
    function zz(d) { return flow ? 50 - Math.abs(d) * 4 : 0 }
    // opening: the hero rises first, the others follow outwards; a new list: the same, quicker
    function cin(d) { if (!wp.open) return wp.clamp01(wp.et * (1 + 0.05 * Math.min(6, Math.abs(d))) - 0.05 * Math.min(6, Math.abs(d))); const k = Math.min(Math.abs(d), 6); return Math.min(wp.ease((wp.t - k * 0.06) / 0.6), wp.ease((wp.ft - k * 0.05) / 0.55)) }
    readonly property int base: Math.round(pos)
    readonly property var slots: { const l = []; if (grid) return l; for (let k = -reach; k <= reach; k++) l.push(k); return l }

    WallStage {
        id: stg
        anchors.fill: parent
        dpr: Math.max(1, wp.screen ? wp.screen.devicePixelRatio : 1)
        dir: wp.way
        zoom: 1 + 0.06 * (1 - wp.et)
        readonly property var w: wp.stage && wp.shown.length > 0 ? wp.shown[Math.min(wp.sel, wp.shown.length - 1)] : null
        // the one you stay on (a video: one picture of it; one from the internet: its preview)
        // nothing found: what stays there, or the wallpaper you have
        readonly property string pic: w === null ? (wp.stage && wp.loaded && !ready ? wp.now : "") : w.live === true || w.net ? w.thumb : w.path
        readonly property string aim: wp.stage && wp.open && (wp.still || w === null) && pic !== "" ? "file://" + wp.enc(pic) : ""
        // (the same one as before the picker was closed, or another view: it was let go meanwhile, so it is read again)
        onAimChanged: if (aim !== "") { if (want === aim) look(); else want = aim }
        opacity: there * wp.seen
        visible: opacity > 0.004
        property real there: wp.stage && ready ? 1 : 0
        Behavior on there { NumberAnimation { duration: Look.ms(360); easing.type: Easing.OutCubic } }
    }
    Connections { target: wp; function onVisibleChanged() { if (!wp.visible) stg.drop() } function onStageChanged() { if (!wp.stage) stg.drop() } }

    // many at once
    Loader {
        id: gridL
        active: wp.grid
        readonly property real from: bar.height + 28 + 22
        width: Math.min(parent.width - 96, 1480); height: Math.max(200, parent.height - from - foot.height - 28 - 34)
        x: (parent.width - width) / 2 + wp.tx; y: from + (1 - wp.et) * 50
        opacity: wp.seen * (1 - wp.leave)
        sourceComponent: WallGrid { picker: wp; colors: pal }
    }

    Item {
        id: car
        visible: !wp.grid
        x: wp.side; width: parent.width - wp.side; height: wp.carH
        y: wp.stage ? parent.height - height - Math.round(parent.height * 0.04) : (parent.height - height) / 2 + (wp.gallery ? -14 : 10)
        opacity: wp.open ? Math.min(1, wp.et * 1.6) : wp.seen

        // what sits on the cards: the one you have, LIVE, the name, the pointer
        Repeater {
            model: wp.slots
            delegate: Item {
                id: card
                readonly property int idx: wp.base + modelData
                readonly property var w: wp.nth(idx)
                readonly property real d: idx - wp.pos
                readonly property real it: wp.cin(d)
                readonly property bool focus0: idx === wp.goal
                readonly property bool cur: w !== null && wp.isNow(w)
                readonly property real rad: Math.min(width / 2, wp.lerp(Math.min(1, Math.abs(d)), wp.stage ? 24 : 30, 22))
                visible: w !== null && Math.abs(d) <= wp.reach + 0.5
                width: wp.cw(d); height: wp.chh(d)
                // another tab: out to one side, in from the other, the ones on that side first
                readonly property real nth: Math.max(0, Math.min(8, 4 + d * wp.dir))
                readonly property real tin: wp.dir === 0 || !wp.open ? 1 : wp.ease((wp.ft - nth * 0.045) / 0.6)
                readonly property real tout: wp.leave === 0 ? 0 : wp.clamp01(wp.leave * 1.6 - nth * 0.075)
                x: car.width / 2 + wp.cx(d) - width / 2 + wp.dir * ((1 - tin) * (260 + 40 * nth) - tout * (200 + 20 * nth))
                y: (wp.stage ? car.height - height : (car.height - height) / 2) + (1 - it) * (wp.dir !== 0 && wp.t > 0.99 ? 0 : 70) - lift
                property real lift: wp.stage && cm.containsMouse && !focus0 ? 10 : 0
                Behavior on lift { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                z: wp.zz(d)
                transform: Rotation { origin.x: card.width / 2; origin.y: card.height / 2; axis.x: 0; axis.y: 1; axis.z: 0; angle: wp.ry(card.d) }
                opacity: Math.min(it, tin * 1.4) * (1 - tout) * (1 - wp.clamp01((Math.abs(d) - wp.reach + 1.5) / 2))

                // the small preview; one without it yet is read small (never at full size). The far ones fade into the dark
                WallCardPic {
                    anchors.fill: parent
                    readW: card.w && card.w.net ? 1400 : 640; readH: card.w && card.w.net ? 900 : 400
                    file: card.w && card.w.thumb ? "file://" + wp.enc(card.w.thumb) : ""
                    base: pal.card
                    rad: Look.sq ? 0 : Look.rk * card.rad
                    dim: (wp.stage ? 0.24 : 0.38) * wp.clamp01(Math.abs(card.d) - 0.6)
                }
                // the big one, sharp: the wallpaper itself (a picture), once you stay on it
                Loader {
                    anchors.fill: parent
                    active: card.focus0 && wp.still && !wp.stage && card.w !== null && card.w.live !== true && !card.w.net
                    sourceComponent: WallCardPic { readW: 1400; readH: 900; file: "file://" + wp.enc(card.w ? card.w.path : ""); rad: Look.sq ? 0 : Look.rk * card.rad; opacity: show }
                }
                // picking it: a flash of your key color
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (card.rad); color: pal.primary; opacity: card.focus0 ? flashS.v : 0 }
                // a soft light while the pointer is on a card that is not in focus
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (card.rad); color: "white"; opacity: cm.containsMouse && !card.focus0 ? 0.1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } } }
                // the one you have: your key color around it
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (card.rad); color: "transparent"; border.width: 3; border.color: pal.primary
                    opacity: card.cur && !wp.stage ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
                // the stage: a ring a little away from the one you look at
                Rectangle { visible: wp.stage; anchors.fill: parent; anchors.margins: -6; radius: Look.sq ? 0 : Look.rk * (card.rad + 6); color: "transparent"; border.width: 3; border.color: pal.primary
                    opacity: 1 - wp.clamp01(Math.abs(card.d) * 2.2) }
                // a video without its preview yet
                MIcon { anchors.centerIn: parent; visible: card.w !== null && card.w.live === true && !card.w.thumb && card.width > 60
                    size: 30; filled: true; name: "movie"; glyph: ""; color: pal.dim }
                // LIVE
                Loader {
                    active: card.w !== null && card.w.live === true
                    visible: card.width > 110
                    anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 14
                    sourceComponent: Rectangle {
                    width: lvT.implicitWidth + 30; height: 26; radius: Look.sq ? 0 : Look.rk * (13); color: Qt.rgba(0, 0, 0, 0.58)
                    Rectangle { x: 11; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: Look.sq ? 0 : Look.rk * (3.5); color: "#ff5a5a"
                        SequentialAnimation on opacity { running: wp.open && card.focus0; loops: Animation.Infinite
                            NumberAnimation { to: 0.25; duration: 700 } NumberAnimation { to: 1; duration: 700 } } }
                    Text { id: lvT; x: 23; anchors.verticalCenter: parent.verticalCenter; text: "LIVE"; color: "white"
                        font.family: Fonts.main; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1 }
                }
                }
                // the one you have: a check in your shape, it spins in
                Item {
                    visible: scale > 0.01 && card.width > 70
                    width: 34; height: 34; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                    scale: card.cur ? 1 : 0; rotation: card.cur ? 0 : -120
                    Behavior on scale { NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 2 } }
                    Behavior on rotation { NumberAnimation { duration: 460; easing.type: Easing.OutCubic } }
                    Loader { anchors.fill: parent; active: card.cur || parent.scale > 0.01; sourceComponent: Blob { kind: Look.shape; color: pal.primary } }
                    MIcon { anchors.centerIn: parent; size: 18; filled: true; name: "check"; glyph: ""; color: pal.inkPrimary }
                }
                // V6.55: a favourite: a star; on the big one you can click it
                Rectangle {
                    id: starB
                    readonly property bool fav: card.w !== null && wp.isFav(card.w.path)
                    visible: !wp.stage && card.width > 90 && (card.focus0 || fav) && !(card.w && card.w.net)
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 14
                    width: 40; height: 40; radius: Look.sq ? 0 : Look.rk * (stM.containsMouse ? 14 : 20)
                    color: fav ? pal.primary : Qt.rgba(0, 0, 0, 0.5)
                    Behavior on radius { NumberAnimation { duration: 200 } }
                    Behavior on color { ColorAnimation { duration: 200 } }
                    scale: card.focus0 ? 1 + 0.25 * starS.v : 1
                    MIcon { anchors.centerIn: parent; size: 20; filled: starB.fav; name: "star"; glyph: ""; color: starB.fav ? pal.inkPrimary : "white" }
                    MouseArea { id: stM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: card.focus0
                        onClicked: if (card.w) wp.toggleFav(card.w.path) }
                }
                // the name, on the big one
                Rectangle {
                    anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 14
                    width: Math.min(parent.width - 28, nmT.implicitWidth + 26); height: 30; radius: Look.sq ? 0 : Look.rk * (15)
                    color: Qt.rgba(0, 0, 0, 0.5)
                    opacity: !wp.stage && card.focus0 && Math.abs(card.d) < 0.3 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Text { id: nmT; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 26); elide: Text.ElideRight
                        text: card.w ? wp.nice(card.w) : ""; color: "white"; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
                }
                MouseArea {
                    id: cm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { if (card.focus0) wp.take(card.w); else wp.go(card.idx) }
                    onWheel: function(e) { wp.wheel(-(e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x)) }
                }
            }
        }
    }
    // nothing to show (on the stage: on a card of its own, the picture behind it can be bright)
    Rectangle { anchors.fill: none_; anchors.margins: -26; visible: none_.visible && wp.stage; opacity: wp.et; radius: Look.sq ? 0 : Look.rk * 32; color: Qt.rgba(pal.surface.r, pal.surface.g, pal.surface.b, 0.94) }
    Column {
        id: none_
        anchors.centerIn: parent; anchors.horizontalCenterOffset: wp.side / 2 + wp.tx
        spacing: 12
        visible: wp.shown.length === 0 && wp.loaded && !(wp.net && netP.running) && !(wp.shop && wp.shopFind && shopP.running)
        opacity: wp.et * wp.tk
        Item { width: 72; height: 72; anchors.horizontalCenter: parent.horizontalCenter
            Blob { anchors.fill: parent; kind: Look.shape; color: pal.container }
            MIcon { anchors.centerIn: parent; size: 32; filled: true; name: wp.net ? (wp.netWhy === "key" ? "vpn_key" : wp.netWhy === "" ? "search_off" : "cloud_off") : wp.all.length === 0 ? "wallpaper" : "search_off"; glyph: ""; color: pal.inkContainer } }
        Text { anchors.horizontalCenter: parent.horizontalCenter
            text: wp.shop ? (wp.shopFind ? (wp.shopWhy === "net" ? Tr.t("No answer (offline?)") : Tr.t("Nothing matches")) : wp.query !== "" ? Tr.t("Nothing matches") : !wp.shopHave.steam ? Tr.t("Steam is not on this computer") : !wp.shopHave.engine && wp.shopHave.items.length === 0 ? Tr.t("The Workshop is for people who own Wallpaper Engine (on Steam)") : Tr.t("Nothing from the Workshop yet: + finds some, Subscribe in Steam brings them here")) : wp.net ? (wp.netWhy === "key" ? Tr.t("It needs your own free key: Settings > System > Extras") : wp.netWhy === "wait" ? Tr.t("Too many questions, wait a minute") : wp.netWhy !== "" ? Tr.t("No answer (offline?)") : Tr.t("Nothing matches")) : wp.all.length === 0 ? Tr.t("No wallpapers yet") : (wp.kind === "live" && wp.nLive === 0 ? Tr.t("No live wallpapers: put videos in a wallpaper folder")
                : (wp.kind === "favs" && wp.favs.length === 0 ? Tr.t("No favourites yet: the star on a wallpaper (or Ctrl+S) keeps it here") : Tr.t("Nothing matches")))
            color: "white"; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.Medium }
    }
    Rectangle {
        visible: none_.visible && wp.shop && wp.query === ""
        anchors.horizontalCenter: none_.horizontalCenter; y: none_.y + none_.height + 20; opacity: wp.et * wp.tk
        width: stT.implicitWidth + 44; height: 46; radius: Look.sq ? 0 : Look.rk * (stM.pressed ? 14 : 23); color: pal.primary
        Behavior on radius { NumberAnimation { duration: 180 } }
        Text { id: stT; anchors.centerIn: parent; text: wp.shopFind || !wp.shopHave.steam || !wp.shopHave.engine ? Tr.t("Open the Workshop") : Tr.t("Find some"); color: pal.inkPrimary; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
        MouseArea { id: stM; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (wp.shopFind || !wp.shopHave.steam || !wp.shopHave.engine) wp.steam(""); else wp.shopFind = true }
    }
    // V10, the gallery: all about the one you look at, and a strip of every one
    Loader {
        active: wp.gallery && wp.visible
        x: 28 - (1 - wp.et) * 60 + wp.tx * 0.4; y: Math.max(bar.y + bar.height + 24, car.y + (car.height - height) / 2)
        opacity: wp.seen * wp.tk; z: 60
        sourceComponent: WallInfo { picker: wp; colors: pal; width: wp.side - 40 }
    }
    Loader {
        active: wp.gallery && wp.visible
        anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - height - 28 + (1 - wp.et) * 60 + (1 - wp.tk) * 26
        opacity: wp.seen * wp.tk; z: 60
        sourceComponent: WallStrip { picker: wp; colors: pal; width: Math.min(wp.width - 56, implicitWidth) }
    }
    // still reading the list: three soft cards breathe
    Row {
        id: waitRow
        anchors.centerIn: parent; anchors.horizontalCenterOffset: wp.side / 2 + wp.tx
        spacing: wp.gap
        // (not for a list that is there in a moment: they flashed up before the pictures did)
        property bool slow: false
        Timer { interval: 350; running: wp.open && !wp.loaded; onRunningChanged: if (!wp.open) parent.slow = false; onTriggered: parent.slow = true }
        opacity: wp.et * wp.tk
        visible: (!wp.loaded && slow) || (wp.net && wp.shown.length === 0 && netP.running) || (wp.shop && wp.shopFind && wp.shown.length === 0 && shopP.running)
        Repeater { model: [0.36, 1, 0.36]
            Rectangle { width: wp.heroW * modelData; height: wp.carH * (modelData === 1 ? 1 : 0.9); anchors.verticalCenter: parent.verticalCenter
                radius: Look.sq ? 0 : Look.rk * (26); color: pal.card
                SequentialAnimation on opacity { running: (!wp.loaded || (wp.net && netP.running) || (wp.shop && shopP.running)) && wp.open; loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: 650 } NumberAnimation { to: 1; duration: 650 } } } }
    }
    Waiting { anchors.centerIn: waitRow; width: 96; height: 96; color: pal.inkContainer; back: pal.container; visible: waitRow.visible; opacity: waitRow.opacity; scale: 0.7 + 0.3 * wp.tk }
    // a found one on its way: a line under the big card
    Rectangle { visible: wp.netKey !== ""; x: (parent.width - width) / 2; y: car.y + car.height + 8; width: wp.heroW * 0.6; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.2)
        Rectangle { height: 6; radius: 3; color: pal.primary; width: Math.max(6, parent.width * wp.netPart); Behavior on width { NumberAnimation { duration: 160 } } } }
    // picking one: a flash of your key color on the big card
    QtObject { id: flashS; property real v: 0 }
    QtObject { id: starS; property real v: 0 }
    SequentialAnimation {
        id: starPop
        NumberAnimation { target: starS; property: "v"; to: 1; duration: 120; easing.type: Easing.OutQuad }
        NumberAnimation { target: starS; property: "v"; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
    }
    SequentialAnimation {
        id: pulse
        NumberAnimation { target: flashS; property: "v"; to: 0.42; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: flashS; property: "v"; to: 0; duration: 620; easing.type: Easing.OutCubic }
    }

    // ---------- the toolbar above: search, All / Pictures / Live, shuffle, close ----------
    Shadow { anchors.fill: bar; radius: Look.sq ? 0 : (bar.radius); on: Look.shadows && Look.shadowPanels; opacity: bar.opacity; size: Look.shadowSize; strength: Look.shadowStrength }
    Rectangle {
        id: bar
        Frame { }      // V4.98 Minimal mode
        width: barRow.implicitWidth + 16; height: 60
        radius: Look.sq ? 0 : Look.rk * (30)
        anchors.horizontalCenter: parent.horizontalCenter
        y: (wp.stage || wp.grid || wp.gallery ? 28 : car.y - height - 34) - (1 - wp.et) * 40
        scale: Math.min(1, (parent.width - 24) / width)
        z: 5
        color: pal.surface
        opacity: wp.seen
        MouseArea { anchors.fill: parent }
        Row {
            id: barRow
            anchors.centerIn: parent
            spacing: 8
            // search
            Rectangle {
                width: 260; height: 44; radius: Look.sq ? 0 : Look.rk * (22); color: pal.card
                border.width: search.activeFocus && search.text !== "" ? 2 : 0; border.color: pal.primary
                MIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 18; name: "search"; glyph: ""; color: pal.dim }
                TextInput {
                    id: search
                    x: 42; width: parent.width - 56; anchors.verticalCenter: parent.verticalCenter
                    color: pal.fg; font.family: Fonts.main; font.pixelSize: 14; clip: true
                    selectionColor: pal.primary; selectedTextColor: pal.inkPrimary
                    onTextChanged: wp.query = text
                    Text { visible: search.text === ""; text: Tr.t("Search wallpapers"); color: pal.dim; font: search.font }
                    Keys.onPressed: function(e) {
                        const k = e.key
                        if (k === Qt.Key_Escape) { if (wp.more !== "") wp.more = ""; else if (search.text !== "") search.text = ""; else wp.open = false }
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter) wp.take(wp.shown[wp.sel])
                        else if ((e.modifiers & Qt.ControlModifier) && k >= Qt.Key_1 && k <= Qt.Key_5) wp.setView(wp.views[k - Qt.Key_1])
                        else if (k === Qt.Key_Down && wp.grid && gridL.item) gridL.item.row(1)
                        else if (k === Qt.Key_Up && wp.grid && gridL.item) gridL.item.row(-1)
                        else if (k === Qt.Key_Right || k === Qt.Key_Down) wp.go(wp.sel + 1)
                        else if (k === Qt.Key_Left || k === Qt.Key_Up) wp.go(wp.sel - 1)
                        else if (k === Qt.Key_PageDown) wp.go(wp.sel + 5)
                        else if (k === Qt.Key_PageUp) wp.go(wp.sel - 5)
                        else if (k === Qt.Key_Home && search.text === "") wp.go(0)
                        else if (k === Qt.Key_End && search.text === "") wp.go(wp.shown.length - 1)
                        else if (k === Qt.Key_S && (e.modifiers & Qt.ControlModifier)) { if (wp.shown[wp.sel]) wp.toggleFav(wp.shown[wp.sel].path) }
                        else if (k === Qt.Key_Tab) wp.step(1)
                        else if (k === Qt.Key_Backtab) wp.step(-1)
                        else return
                        e.accepted = true
                    }
                }
            }
            // All / Pictures / Live ...: one group, and a pill that runs to the one you choose: the front edge first
            Rectangle {
                id: chips
                anchors.verticalCenter: parent.verticalCenter
                width: chipsR.width; height: 44; radius: Look.sq ? 0 : Look.rk * 22; color: pal.card
                property Item cur: null
                property real x0: 0
                property real x1: 0
                readonly property real goA: cur ? cur.x : 0
                readonly property real goB: cur ? cur.x + cur.width : 0
                function run(now) {
                    pA.stop(); pB.stop()
                    if (now || !wp.open || x1 <= 0) { x0 = goA; x1 = goB; return }
                    const right = goA > x0
                    pA.to = goA; pB.to = goB; pA.duration = Look.ms(right ? 480 : 300); pB.duration = Look.ms(right ? 300 : 480); pA.start(); pB.start()
                }
                onGoAChanged: Qt.callLater(run, false)
                onGoBChanged: Qt.callLater(run, false)
                NumberAnimation { id: pA; target: chips; property: "x0"; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial }
                NumberAnimation { id: pB; target: chips; property: "x1"; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial }
                Rectangle { x: chips.x0; width: Math.max(20, chips.x1 - chips.x0); height: 44; radius: Look.sq ? 0 : Look.rk * 22; color: pal.primary }
                Row { id: chipsR
                Repeater {
                    model: [{ k: "all", n: Tr.t("All"), i: "apps" }, { k: "pics", n: Tr.t("Pictures"), i: "image" }, { k: "live", n: Tr.t("Live"), i: "play_circle" }, { k: "favs", n: Tr.t("Favourites"), i: "star" }, { k: "net", n: Tr.t("Internet"), i: "travel_explore" }, { k: "shop", n: Tr.t("Workshop"), i: "storefront" }]
                    delegate: Item {
                        id: ch
                        readonly property bool on: wp.want === modelData.k
                        onOnChanged: if (on) chips.cur = ch
                        Component.onCompleted: if (on) chips.cur = ch
                        width: chRow.implicitWidth + 28; height: 44
                        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 22; color: pal.fg; opacity: chM.containsMouse && !ch.on ? 0.08 : 0; Behavior on opacity { NumberAnimation { duration: 160 } } }
                        Row {
                            id: chRow
                            anchors.centerIn: parent
                            spacing: 6
                            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; filled: ch.on; name: modelData.i; glyph: ""; color: ch.on ? pal.inkPrimary : pal.fg; Behavior on color { ColorAnimation { duration: 200 } } }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.n; color: ch.on ? pal.inkPrimary : pal.fg; Behavior on color { ColorAnimation { duration: 200 } }
                                font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                        }
                        scale: chM.pressed ? 0.94 : 1
                        Behavior on scale { NumberAnimation { duration: 160 } }
                        MouseArea { id: chM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wp.turn(modelData.k) }
                    }
                }
                }
            }
            // where to look (a click: the next one)
            Rectangle { visible: wp.net; anchors.verticalCenter: parent.verticalCenter; width: srcT.implicitWidth + 32; height: 44; radius: Look.sq ? 0 : Look.rk * (srcM.pressed ? 12 : 22); color: srcM.containsMouse ? pal.cardHi : pal.card
                Behavior on radius { NumberAnimation { duration: 180 } }
                Text { id: srcT; anchors.centerIn: parent; text: { for (const s of wp.netSrcs) if (s.id === wp.netSrc) return s.name; return wp.netSrc } color: pal.primary; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Bold }
                MouseArea { id: srcM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); const l = wp.netSrcs; let i = 0; for (let k = 0; k < l.length; k++) if (l[k].id === wp.netSrc) i = k; wp.netSrc = l[(i + 1) % l.length].id } } }
            // V10: the Workshop: yours, or everything there is
            IconBtn { visible: wp.shop; icon: wp.shopFind ? "download_done" : "add"; on: wp.shopFind; onHit: { Sfx.play("click"); wp.shopFind = !wp.shopFind } }
            // the colors right here, when there is room for them
            Row { visible: wp.dots; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Repeater { model: wp.dots ? wp.hues.filter(function(h) { return (wp.hueHave[h] || 0) > 0 }) : []
                    delegate: Item { id: dt; readonly property bool on: wp.hue === modelData; width: 28; height: 44
                        Rectangle { anchors.centerIn: parent; width: dt.on ? 28 : 21; height: width; radius: Look.sq ? 0 : Look.rk * (dt.on ? 10 : width / 2); color: wp.hueColor[modelData]; scale: dtM.containsMouse && !dt.on ? 1.15 : 1
                            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } Behavior on radius { NumberAnimation { duration: 240 } } Behavior on scale { NumberAnimation { duration: 140 } } }
                        MIcon { anchors.centerIn: parent; visible: dt.on; size: 16; name: "check"; glyph: ""; color: "#16171a" }
                        MouseArea { id: dtM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); wp.setHue(modelData) } } } } }
            IconBtn { visible: !wp.net && !wp.shop && !wp.dots; icon: "palette"; on: wp.more === "hue" || wp.hue !== ""; dot: wp.hue !== "" ? wp.hueColor[wp.hue] : ""; onHit: wp.more = wp.more === "hue" ? "" : "hue" }
            IconBtn { icon: wp.viewIcon(wp.view); on: wp.more === "view"; onHit: wp.more = wp.more === "view" ? "" : "view" }
            // V9.5.0: with two screens or more: which one it is for
            IconBtn { visible: wp.many; icon: wp.target === "" ? "devices" : "monitor"; on: wp.more === "screen" || wp.target !== ""; onHit: wp.more = wp.more === "screen" ? "" : "screen" }
            IconBtn { icon: "shuffle"; onHit: wp.shuffle() }
            IconBtn { icon: "close"; onHit: wp.open = false }
        }
    }

    readonly property bool dots: width >= 1500 && !net && !shop
    function viewIcon(v) { return ({ gallery: "auto_awesome_motion", stage: "wallpaper", grid: "grid_view", carousel: "view_carousel", coverflow: "view_array" })[v] }
    function viewName(v) { return v === "gallery" ? Tr.t("Gallery") : v === "stage" ? Tr.t("Stage") : v === "grid" ? Tr.t("Grid") : v === "carousel" ? Tr.t("Carousel") : Tr.t("Coverflow") }

    // ---------- the second row: the colors, or the ways to look. It slides out from under the toolbar ----------
    Rectangle {
        id: sub
        property string what: ""
        property real o: wp.more !== "" ? 1 : 0
        Connections { target: wp; function onMoreChanged() { if (wp.more !== "") sub.what = wp.more } }
        Behavior on o { NumberAnimation { duration: Look.ms(260); easing.type: Easing.OutCubic } }
        visible: o > 0.01
        width: (what === "hue" ? hueRow.implicitWidth : what === "screen" ? scrRow.implicitWidth : viewRow.implicitWidth) + 16; height: 56
        Behavior on width { enabled: sub.o > 0.9; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter
        y: bar.y + bar.height + 10 - (1 - o) * 26
        z: 4
        opacity: o * bar.opacity
        radius: Look.sq ? 0 : Look.rk * 28
        color: Qt.rgba(pal.surface.r, pal.surface.g, pal.surface.b, Math.max(0.94, pal.surface.a))
        Frame { }
        MouseArea { anchors.fill: parent }
        Row {
            id: hueRow
            visible: sub.what === "hue"
            anchors.centerIn: parent; spacing: 6
            Repeater {
                model: wp.hues.filter(function(h) { return (wp.hueHave[h] || 0) > 0 })
                delegate: Item {
                    id: hu
                    readonly property bool on: wp.hue === modelData
                    width: 40; height: 40
                    Rectangle { anchors.centerIn: parent; width: hu.on ? 40 : 30; height: width; radius: Look.sq ? 0 : Look.rk * (hu.on ? 13 : width / 2); color: wp.hueColor[modelData]
                        scale: huM.pressed ? 0.9 : huM.containsMouse && !hu.on ? 1.12 : 1
                        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        Behavior on radius { NumberAnimation { duration: 260 } }
                        Behavior on scale { NumberAnimation { duration: 140 } } }
                    MIcon { anchors.centerIn: parent; visible: hu.on; size: 20; filled: true; name: "check"; glyph: ""; color: "#16171a" }
                    MouseArea { id: huM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); wp.setHue(modelData) } }
                }
            }
            Text { visible: Object.keys(wp.hueHave).length === 0; anchors.verticalCenter: parent.verticalCenter; leftPadding: 14; rightPadding: 14; text: Tr.t("The colors are being read ..."); color: pal.dim; font.family: Fonts.main; font.pixelSize: 13 }
        }
        Row {
            id: scrRow
            visible: sub.what === "screen"
            anchors.centerIn: parent; spacing: 4
            Repeater {
                model: [{ name: "", label: Tr.t("All screens") }].concat(wp.screens)
                delegate: Rectangle {
                    id: si
                    required property var modelData
                    readonly property bool on: wp.target === modelData.name
                    width: siR.implicitWidth + 28; height: 40; radius: Look.sq ? 0 : Look.rk * (on ? 20 : 12)
                    color: on ? pal.primary : siM.containsMouse ? pal.cardHi : pal.card
                    Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Row { id: siR; anchors.centerIn: parent; spacing: 7
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; filled: si.on; name: si.modelData.name === "" ? "devices" : "monitor"; glyph: "\uf108"; color: si.on ? pal.inkPrimary : pal.fg }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: (si.modelData.label || si.modelData.name) + (si.modelData.main ? " · " + Tr.t("main") : ""); color: si.on ? pal.inkPrimary : pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
                    MouseArea { id: siM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); wp.aim(si.modelData.name) } }
                }
            }
        }
        Row {
            id: viewRow
            visible: sub.what === "view"
            anchors.centerIn: parent; spacing: 4
            Repeater {
                model: wp.views
                delegate: Rectangle {
                    id: vi
                    readonly property bool on: wp.view === modelData
                    width: viR.implicitWidth + 28; height: 40; radius: Look.sq ? 0 : Look.rk * (on ? 20 : 12)
                    color: on ? pal.primary : viM.containsMouse ? pal.cardHi : pal.card
                    Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Row { id: viR; anchors.centerIn: parent; spacing: 7
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; filled: vi.on; name: wp.viewIcon(modelData); glyph: ""; color: vi.on ? pal.inkPrimary : pal.fg }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: wp.viewName(modelData); color: vi.on ? pal.inkPrimary : pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
                    MouseArea { id: viM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); wp.setView(modelData) } }
                }
            }
        }
    }

    // ---------- under the carousel (on the stage: above the rail): where you are, and Set ----------
    Item {
        id: foot
        readonly property var w: wp.shown.length > 0 ? wp.shown[Math.min(wp.sel, wp.shown.length - 1)] : null
        width: wp.stage ? parent.width - 2 * Math.round(parent.width * 0.045) : wp.grid ? gridL.width - 16 : Math.max(wp.heroW, 420); height: wp.stage ? 88 : 56
        anchors.horizontalCenter: parent.horizontalCenter
        y: (wp.stage ? car.y - height - 34 : wp.grid ? gridL.y + gridL.height + 16 : car.y + car.height + 26) + (1 - wp.et) * 30
        opacity: wp.clamp01((wp.et - 0.3) * 1.6)
        visible: wp.shown.length > 0 && !wp.gallery
        // the stage: its name, big, and what it is. A new one slides in from where you go
        Column {
            id: about
            visible: wp.stage
            property real k: 1
            property var it: null
            anchors.left: parent.left; anchors.bottom: parent.bottom
            anchors.leftMargin: (1 - k) * 46 * wp.way
            opacity: k
            spacing: 4
            width: parent.width - acts.width - 40
            readonly property string want: foot.w ? foot.w.path + "|" + (foot.w.w || 0) : ""
            onWantChanged: { it = foot.w; if (wp.et > 0.9 && wp.snap === false) nameA.restart() }
            NumberAnimation { id: nameA; target: about; property: "k"; from: 0; to: 1; duration: Look.ms(420); easing.type: Easing.OutCubic }
            Text { width: parent.width; elide: Text.ElideRight; text: about.it ? wp.nice(about.it) : ""; color: "white"; font.family: Fonts.title; font.pixelSize: 44; font.weight: Font.Bold }
            Row {
                spacing: 8
                component Fact: Rectangle {
                    property alias text: fT.text
                    property string icon: ""
                    visible: text !== ""
                    width: fT.implicitWidth + 24 + (icon !== "" ? 22 : 0); height: 28; radius: Look.sq ? 0 : Look.rk * 14; color: Qt.rgba(1, 1, 1, 0.14)
                    MIcon { visible: parent.icon !== ""; x: 10; anchors.verticalCenter: parent.verticalCenter; size: 15; filled: true; name: parent.icon; glyph: ""; color: "white" }
                    Text { id: fT; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; color: "white"; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                }
                Fact { text: (wp.sel + 1) + " / " + wp.shown.length + (wp.net && wp.netMore ? "+" : "") }
                Fact { text: about.it && about.it.w > 0 ? about.it.w + " × " + about.it.h : "" }
                Fact { icon: "play_circle"; text: about.it && about.it.live === true ? Tr.t("Live") : "" }
                // it is smaller than your screen: it will look soft
                Fact { icon: "blur_on"; text: about.it && about.it.w > 0 && about.it.live !== true && about.it.w < wp.width * stg.dpr * 0.9 ? Tr.t("Smaller than your screen") : "" }
            }
        }
        Column {
            visible: !wp.stage
            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text { text: (wp.grid && foot.w ? wp.nice(foot.w) + "  ·  " : "") + (wp.sel + 1) + " / " + wp.shown.length + (wp.net ? (wp.netMore ? "+" : "") : wp.dirs > 1 ? "  ·  " + wp.dirs + Tr.t(" folders") : "")
                color: "white"; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            Text { text: wp.net ? (wp.netWhy === "get" ? Tr.t("The picture did not arrive, try again") : Tr.t("Enter fetches it in full and sets it. It stays in your wallpaper folder")) : Tr.t("Enter sets it  ·  Ctrl+S: favourite  ·  Ctrl+1 to 4: the view"); color: Qt.rgba(1, 1, 1, 0.6); font.family: Fonts.main; font.pixelSize: 11 }
        }
        // the stage: its colors, and the star
        Row {
            id: acts
            anchors.right: setB.left; anchors.rightMargin: 12; anchors.verticalCenter: setB.verticalCenter
            spacing: 12
            visible: wp.stage
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: -10
                opacity: about.k
                Repeater {
                    model: about.it && about.it.cols ? about.it.cols : []
                    Rectangle { width: 36; height: 36; radius: Look.sq ? 0 : Look.rk * 18; color: modelData; border.width: 2; border.color: Qt.rgba(1, 1, 1, 0.85); z: index
                        scale: wp.clamp01(about.k * 2.2 - index * 0.24) }
                }
            }
            Rectangle {
                id: starC
                readonly property bool fav: foot.w !== null && wp.isFav(foot.w.path)
                visible: !wp.net
                width: 52; height: 52; radius: Look.sq ? 0 : Look.rk * (scM.pressed ? 14 : 26)
                color: fav ? pal.primary : scM.containsMouse ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(1, 1, 1, 0.16)
                Behavior on radius { NumberAnimation { duration: 200 } }
                Behavior on color { ColorAnimation { duration: 180 } }
                scale: 1 + 0.2 * starS.v
                MIcon { anchors.centerIn: parent; size: 24; filled: starC.fav; name: "star"; glyph: ""; color: starC.fav ? pal.inkPrimary : "white" }
                MouseArea { id: scM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (foot.w) wp.toggleFav(foot.w.path) }
            }
        }
        // Set as wallpaper, or "In use" when it is the one you have (the button turns into a pill with a check)
        Rectangle {
            id: setB
            function pop() { popA.restart() }
            SequentialAnimation { id: popA; NumberAnimation { target: setB; property: "scale"; to: 1.05; duration: 110; easing.type: Easing.OutCubic } NumberAnimation { target: setB; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack } }
            readonly property bool inUse: wp.shown[wp.sel] !== undefined && wp.isNow(wp.shown[wp.sel])
            anchors.right: parent.right; y: wp.stage ? parent.height - height : (parent.height - height) / 2
            width: setRow.implicitWidth + 40; height: 52
            radius: Look.sq ? 0 : Look.rk * (setM.pressed ? 14 : 26)
            color: inUse ? pal.container : pal.primary
            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            Behavior on color { ColorAnimation { duration: 220 } }
            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Row {
                id: setRow
                anchors.centerIn: parent
                spacing: 8
                MIcon { anchors.verticalCenter: parent.verticalCenter; size: 20; filled: true; name: setB.inUse ? "check_circle" : "wallpaper"; glyph: ""
                    color: setB.inUse ? pal.inkContainer : pal.inkPrimary }
                Text { anchors.verticalCenter: parent.verticalCenter; text: setB.inUse ? Tr.t("In use") : (wp.net ? (wp.netKey !== "" ? Tr.t("Fetching ...") + " " + Math.round(wp.netPart * 100) + "%" : Tr.t("Fetch and set")) : wp.many && wp.target !== "" ? Tr.t("Set on") + " " + wp.targetName : Tr.t("Set as wallpaper"))
                    color: setB.inUse ? pal.inkContainer : pal.inkPrimary; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            }
            MouseArea { id: setM; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: if (wp.shown[wp.sel] && !setB.inUse) wp.take(wp.shown[wp.sel]) }
        }
    }

    component IconBtn: Item {
        id: ib
        property string icon: ""
        property bool on: false
        property string dot: ""
        signal hit()
        width: 44; height: 44
        Rectangle { visible: ib.dot !== ""; z: 1; x: 30; y: 2; width: 12; height: 12; radius: 6; color: ib.dot !== "" ? ib.dot : "transparent"; border.width: 2; border.color: pal.card }
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (ibm.pressed || ib.on ? 14 : 22); color: ib.on ? pal.container : ibm.containsMouse ? pal.cardHi : pal.card
            Behavior on radius { NumberAnimation { duration: 200 } } }
        MIcon { anchors.centerIn: parent; size: 20; filled: true; name: ib.icon; glyph: ""; color: pal.fg }
        MouseArea { id: ibm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.hit() }
    }
}
