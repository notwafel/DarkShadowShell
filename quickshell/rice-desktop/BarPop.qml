import Quickshell
import QtQuick
import "pour.js" as P

// The cards that pour out of the bar under its modules (Settings > Bar > Modules: Music, Weather, System, Date). V8.10: each
// has a row of tabs at the top (the open one stretches into a pill with its name) and its pages slide beside each other
// (CardLeaf.qml). V8.40: another module nearby: the card glides there and what is in it slides over; far away: it goes back into
// the bar and pours out over there:
//   music     the player, the whole lyrics, the volume of every app, the visualizer (CardMusic.qml)
//   weather   today, the next days, the sun and the moon (CardWeather.qml)
//   system    now, the last two minutes, what works the most (CardSystem.qml)
//   calendar  the month, the holidays, the year (CardCalendar.qml)
//   sound, bluetooth, wifi, battery, power   what were menus of their own until V8.20 (CardSound.qml ...)
// hug: the card is one piece with the part of the bar it comes from (V9.1.7: in every style; Joint.qml), else it floats below it.
// It closes with Esc, a click outside or the same module again.
Item {
    id: pop
    property var ownerBar: null
    property var pal: null
    property string kind: ""
    property real ax: 0
    property bool down: true
    property real areaW: 1920
    property bool widePanels: false
    property bool open: false
    property bool hug: false
    // the surface of the panels (the control center, the clipboard, the desktop menu): the same see-through glass, with
    // the same tiles on it, everywhere the cards of the bar are made; `cp` is the palette of the bar's cards.
    // (plain properties: Bar.qml sets them per bar style; a readonly alias cannot be assigned from outside)
    property color hugFill: pal ? pal.surface : "#141414"
    property color edge: pal ? pal.line : Look.veil(0.06)
    // V9.1.7: the part of the bar it grows out of (Bar.qml: hostAt), the room between the two, a notch that opens for it, and
    // whether the ends of the bar are the edges of the screen
    property var hostOf: null
    property var host: null
    property var controlPage: null
    property real neckH: 0
    property bool wall: true
    readonly property alias joint: jt
    readonly property Item look: hug ? jt : bg          // what is drawn behind it (NiriBlur.qml)
    // the whole card at rest, in the bar's coordinates (the bar puts its blur and its holes there)
    readonly property var rect: QtObject { readonly property real x: pop.x + shape.x; readonly property real y: pop.y + shape.y; readonly property real width: shape.width; readonly property real height: shape.height }
    // where the card comes out of the bar: the part of the bar it stands on
    readonly property var hostItem: QtObject { readonly property real hx: pop.host ? pop.host.hx : pop.ax - pop.fromW / 2; readonly property real hw: pop.host ? pop.host.hw : pop.fromW; readonly property real hr: pop.host ? pop.host.hr : pop.fromW / 2 }
    property var wx: null                       // the weather (the bar fetches it)
    property var st: ({})                       // the numbers (the bar reads them)
    property var sink: null                     // the speakers
    property Item keys: null                    // takes the keyboard back after a text field (Esc closes the card)
    function grab() { if (keys) keys.forceActiveFocus() }
    // the tab every card was left on
    property var tabs: ({})
    function setTab(k, i) { const t = Object.assign({}, tabs); t[k] = i; tabs = t }
    property var memo: ({})                     // what a card asked for the last time, so it is there at once the next time
    readonly property var pages: ({
        music: [["graphic_eq", Tr.t("Player")], ["lyrics", Tr.t("Lyrics")], ["tune", Tr.t("Apps")], ["instant_mix", Tr.t("Equalizer")], ["equalizer", Tr.t("Sound")]],
        system: [["speed", Tr.t("Now")], ["monitoring", Tr.t("Graphs")], ["list", Tr.t("Processes")]],
        calendar: [["calendar_month", Tr.t("Month")], ["celebration", Tr.t("Holidays")], ["calendar_view_month", Tr.t("Year")], ["timelapse", Tr.t("Screen time")]],
        weather: [["partly_cloudy_day", Tr.t("Today")], ["date_range", Tr.t("Days")], ["wb_twilight", Tr.t("Sun and moon")]],
        sound: [["volume_up", Tr.t("Volume")], ["speaker", Tr.t("Devices")], ["tune", Tr.t("Apps")]],
        bluetooth: [["bluetooth", Tr.t("My devices")], ["bluetooth_searching", Tr.t("Nearby")]],
        wifi: [["wifi", Tr.t("Networks")], ["monitoring", Tr.t("Details")], ["vpn_key", "VPN"], ["wifi_tethering", Tr.t("Hotspot")]],
        battery: [["battery_full", Tr.t("Battery")], ["bolt", Tr.t("Power")], ["mouse", Tr.t("Devices")]],
        power: []
    })
    property var trayFilter: null
    function cardW(k, wide = false) {
        if (k === "traylist") return Math.min(wide ? 660 : 400, areaW - 16)
        if (wide) return Math.min(660, areaW - 16)
        return k === "tray" ? Math.min(264, areaW - 16) : k === "control" ? Math.min(580, areaW - 16) : k === "music" ? 420 : (k === "system" || k === "bluetooth" || k === "wifi" ? 400 : (k === "sound" ? 390 : 372))
    }

    // the two that take turns
    property Item leaf: la
    readonly property Item controlLeaf: (open || t > 0.01)
        ? (la.kind === "control" ? la : lb.kind === "control" ? lb : null) : null
    readonly property int glide: Look.ms(420)
    property var later: null                    // [kind, x, fromW, islandPanel]: it folds first and opens there
    function toggle(k, x, item, islandPanel = false) {
        const tray = k === "tray"
        if (open && (later ? later[0] : kind) === k && (!tray || leaf.trayItem === item) && (later ? later[3] : leaf.islandPanel) === islandPanel) { close(); return }
        const sharedSwitch = tray || kind === "tray" || k === "control" || kind === "control"
            || (k === "wifi" && kind === "power") || (k === "power" && kind === "wifi")
        const nextHost = hostOf ? hostOf(x) : null
        if (open && (t > 0.25 || sharedSwitch || (joinSpan > 0 && nextHost && nextHost === host))) {
            if (!sharedSwitch && (Math.abs(x - ax) > areaW * 0.4 || nextHost !== host)) {
                later = [k, x, fromW, islandPanel]; tAnim.stop(); turn(false); folding = true; fold.start(); return
            }
            const resume = folding
            later = null; fold.stop(); folding = false
            if (sharedSwitch) host = nextHost
            // the next one comes in from the side it is on
            const dir = x >= ax ? 1 : -1, was = leaf, next = leaf === la ? lb : la
            next.trayItem = tray ? item : null
            next.islandPanel = islandPanel
            next.kind = k; next.put(dir)
            leaf = next; kind = k; ax = x
            was.slide(-dir); next.slide(0)
            if (resume && t > 0) animateReveal(true)
            else revealWhenReady()
            return
        }
        start(k, x, item, islandPanel)
    }
    function start(k, x, item, islandPanel) {
        const other = leaf === la ? lb : la
        other.put(1); other.kind = ""
        moving = false
        leaf.put(0); leaf.islandPanel = islandPanel; leaf.trayItem = k === "tray" ? item : null
        leaf.kind = k; kind = k
        host = hostOf ? hostOf(x) : null
        ax = x; moving = true
        if (open) {
            tAnim.stop(); folding = false; t = 0
            revealWhenReady()
        } else open = true
    }
    property Item embeddedInto: null
    signal embeddedClosed()
    readonly property bool pageReady: leaf.ready
    function showEmbedded(k) {
        leaf.islandPanel = true
        leaf.kind = k
        kind = k
        open = true
    }
    function close() {
        if (embeddedInto) { embeddedClosed(); return }
        later = null; fold.stop(); open = false; folding = false
    }
    SampledMotion {
        id: fold
        frameInterval: 0
        target: pop
        property: "t"
        to: 0.02
        duration: Look.ms(200)
        onFinished: {
            const next = pop.later
            pop.later = null
            if (next && pop.open) {
                pop.fromW = next[2]
                pop.start(next[0], next[1], null, next[3])
            }
        }
    }

    // the module it grows out of: its width on the bar and the bar's height
    property real fromW: 60
    property real barH: 38
    property real t: 0
    property real joinSpan: 0
    readonly property bool rooted: hug && !!ownerBar && ownerBar.roots === true
    function turn(out) {
        if (joinSpan === 0 && !rooted && t > 0) t = P.turn(t, out, give)
    }
    function animateReveal(out) {
        tAnim.stop()
        if (!out && t === 0) return
        turn(out)
        tAnim.to = out ? 1 : 0
        tAnim.duration = Math.max(1, out ? Look.ms(480) * (1 - t) : Look.ms(280) * t)
        tAnim.start()
    }
    function revealWhenReady() {
        if (!embeddedInto && open && t === 0 && !tAnim.running && ((joinSpan === 0 && !rooted && kind !== "traylist") || leaf.ready))
            animateReveal(true)
    }
    onOpenChanged: {
        if (embeddedInto) return
        if (!open || t > 0) animateReveal(open)
        else revealWhenReady()
    }
    Connections {
        target: pop.leaf
        function onReadyChanged() { pop.revealWhenReady() }
    }
    SampledMotion {
        id: tAnim; target: pop; property: "t"; easing.type: Easing.Linear
        frameInterval: 0
        onFinished: if (!pop.open && pop.kind === "tray") pop.leaf.trayItem = null
    }
    visible: embeddedInto !== null || t > 0.01
    // it pours (pour.js): down out of the module and out to both sides, and it settles with a little give
    readonly property real give: Math.min(1.3, 0.8 * Look.give)
    property bool folding: false
    readonly property bool pours: open && !folding
    readonly property bool startsAtHost: joinSpan > 0 && !!host && host.hw < width
    readonly property real originW: host && (startsAtHost || !host.mods || host.mods.length <= 1) ? host.hw : fromW
    readonly property real part: joinSpan > 0 && host ? P.islandPart(width, host.hw, originW)
        : Math.min(0.97, Math.max(fromW / width, 0.38 + 0.62 * Look.broad))
    readonly property real kh: joinSpan > 0 ? P.islandHeight(t) : rooted ? P.smooth(t) : P.high(t, pours, give)
    readonly property real kw: joinSpan > 0 ? P.islandWidth(t, part) : rooted ? 1 : P.wide(t, pours, give, part)
    readonly property real fit: P.fit(kw, kh, Look.broad)
    readonly property real k1: Math.max(0, Math.min(1, t))

    readonly property int pad: 16
    readonly property int tabH: leaf.tabH
    width: cardW(kind, leaf.wide || leaf.trayExpanded)
    Behavior on width { enabled: !pop.embeddedInto && pop.t > 0.5; NumberAnimation { duration: pop.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    height: leaf.want
    Behavior on height { enabled: !pop.embeddedInto && pop.t > 0.5; NumberAnimation { duration: pop.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    // near a side of the screen a card of the Flow bar goes right to it (a narrow arch was left between its corner and
    // the bar's): that side has no corner of its own, and the screen's rounding goes on under the card
    property bool moving: true
    property real gx: ax                        // where it is on its way to
    Behavior on gx { enabled: pop.moving && pop.t > 0.25; NumberAnimation { duration: pop.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    function pull(d) { return d < 46 ? 0 : (d < 92 ? (d - 46) * 2 : d) }
    // nearly in line with its host: in line with it (no step of a few pixels between the two)
    function snap(d) { const a = Math.abs(d); return a < 26 ? 0 : (a < 52 ? (a - 26) * 2 * (d < 0 ? -1 : 1) : d) }
    readonly property real wantX: {
        const joined = joinSpan > 0
        const w = kind === "traylist" ? width : joined ? cardW(kind, leaf.wide) : width
        let l = (joined && kind !== "traylist" ? ax : gx) - w / 2
        if (!hug) return Math.max(8, Math.min(areaW - w - 8, l))
        if (host && host.hw < areaW - 1) {
            const a = l - host.hx, b = l + w - host.hx - host.hw
            l = Math.abs(a) <= Math.abs(b) ? host.hx + snap(a) : host.hx + host.hw + snap(b) - w
        }
        const r = areaW - w - l
        return l <= r ? pull(l) : areaW - w - pull(r)
    }
    x: wantX
    Behavior on x {
        enabled: pop.joinSpan > 0 && pop.kind !== "traylist" && pop.moving && pop.t > 0.25
        NumberAnimation { duration: pop.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph }
    }
    // how close the shape has come to that side while it pours out (0 .. 1)
    readonly property real nearL: hug && wall && t > 0.01 ? Math.max(0, 1 - Math.max(0, x + shape.x) / 24) : 0
    readonly property real nearR: hug && wall && t > 0.01 ? Math.max(0, 1 - Math.max(0, areaW - x - shape.x - shape.width) / 24) : 0
    readonly property color fg: pal ? pal.fg : "#ECEDEE"
    readonly property color dim: pal ? pal.dim : "#A9ADB2"
    readonly property color acc: pal ? pal.primary : "#9ec9bd"
    readonly property color ink: pal ? pal.inkPrimary : "#10201c"
    readonly property color chip: pal ? pal.card : "#2a2c30"
    readonly property color cont: pal ? pal.container : "#333333"
    readonly property color inkCont: pal ? pal.inkContainer : "#ffffff"
    function gb(v) { return v === undefined ? "?" : (v >= 100 ? Math.round(v) : Number(v).toFixed(1)) }

    property real edgeAt: NaN                   // beside a side bar: it grows out of here (within the card)
    readonly property real cx: startsAtHost ? host.hx + host.hw / 2 - x : isNaN(edgeAt) ? gx - x : edgeAt
    readonly property real w: Math.max(20, width * kw)
    readonly property real h: Math.max(0, height * kh)
    readonly property var islandBox: joinSpan <= 0 ? null
        : P.islandBox(t, width, height, areaW, x + cx, x + width / 2, part, P.joinInset(host, t, joinSpan), host ? host.hw : 0)
    Item {
        id: shape
        visible: pop.embeddedInto === null
        width: pop.islandBox ? pop.islandBox.width : pop.w
        height: pop.islandBox ? pop.islandBox.height : pop.h
        readonly property real go: Math.max(0, Math.min(1, (pop.kw - pop.part) / (1 - pop.part)))
        x: {
            if (pop.islandBox) return pop.islandBox.x - pop.x
            const left = pop.cx + (pop.width / 2 - pop.cx) * go - width / 2
            return width > pop.width ? (pop.width - width) / 2 : Math.max(0, Math.min(pop.width - width, left))
        }
        y: pop.down ? 0 : pop.height - height
        opacity: pop.hug ? 1 : Math.min(1, pop.t * 5)
        Shadow { anchors.fill: bg; radius: bg.radius; on: !pop.hug && Look.shadows && Look.shadowPanels; size: Look.shadowSize * 0.8; strength: Look.shadowStrength * pop.k1 }
        Rectangle {
            id: bg
            anchors.fill: parent
            visible: !pop.hug
            radius: Look.sq ? 0 : Math.min(height / 2, width / 2, 28)
            color: pop.hugFill
            border.width: 1; border.color: pop.edge
            Frame { visible: Look.sq && Look.frameIn > 0 }
        }
        Joint { id: jt; anchors.fill: parent;
            paintRoot: pop.ownerBar ? pop.ownerBar.islandGlass : null; hostHeight: pop.barH
            visible: pop.hug; fill: pop.hugFill; down: pop.down; at: pop.x + shape.x
            neckH: pop.neckH; wallL: pop.nearL; wallR: pop.nearR
            host: pop.hug ? pop.host : null; roundedJoin: pop.joinSpan > 0
            stitchShoulders: true
            panelShoulder: pop.kind === "traylist" ? seamRise + (30 - seamRise) * P.clamp((pop.width - 400) / 260) : (pop.leaf.wide ? 30 : seamRise)
            revealRounding: pop.joinSpan > 0 ? 1 - P.smooth(pop.t) : 0; progress: P.clamp(pop.t / (pop.joinSpan || 0.6)) }
        MouseArea { anchors.fill: parent }        // clicks inside do not fall through to the desktop
        CardReveal {
            id: reveal
            glass: jt
            settledSize: Qt.size(Math.min(pop.width, pop.areaW), pop.height)
            rounding: pop.hug && pop.joinSpan > 0 && pop.t < 0.999 && !Look.sq
            // For an island, reveal the page in its final position at natural size.
            // Only the growing viewport changes. Other bar styles keep their existing motion.
            Item {
                id: content
                parent: pop.embeddedInto || reveal.viewportItem
                x: pop.embeddedInto ? Math.round((parent.width - width) / 2)
                    : pop.joinSpan > 0 ? -shape.x : (shape.width - width) / 2
                y: pop.embeddedInto ? (pop.down ? 0 : parent.height - height)
                    : pop.down ? 0 : shape.height - height
                width: pop.width; height: pop.height
                opacity: pop.joinSpan > 0 || pop.rooted ? 1 : P.seen(pop.kw, pop.kh, pop.pours, Look.broad)
                scale: pop.joinSpan > 0 || pop.rooted ? 1 : pop.fit
                transformOrigin: pop.down ? Item.Top : Item.Bottom
                CardLeaf { id: la; pop: pop }
                CardLeaf { id: lb; pop: pop; off: 1 }
            }
        }
    }
}
