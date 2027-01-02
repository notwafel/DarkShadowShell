import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import QtQuick.Shapes

// The DarkShadow bar: the bar of this shell, made in Quickshell (Settings > Bar).
// Styles: flow (V8.10: one calm bar along the whole edge with round corners under its ends), floating (the same bar, a
// rounded card a little below the edge), notch (V9.1.7: every part grows out of the edge: one in each corner, one in the middle),
// dynamic (Material 3: tonal pills in your theme color), islands (a quiet pill for each side). V10: one, capsule, drops, wings.
// V9.1.7: in every style the cards pour out of the part of the bar you clicked and are one piece with it (Joint.qml); a notch opens
// as wide as its card. The island in the middle grows into the player, the volume, the workspace, notifications and recording
// (DynIsland.qml). Auto-hide: it slides away and a thin strip at the edge brings it back.
// What sits where comes from ~/.config/rice/bar.json (layout: left, center, right).
PanelWindow {
    id: bar
    // the main bar lives on the main screen; Bar on every screen (Mon.everywhere) makes a copy for each other screen.
    // A copy shows the same, but commands from scripts (open the island, the calendar ...) go to the main bar only
    property var scr: null
    readonly property bool extra: scr !== null
    screen: scr ? scr : Mon.screen
    // one rice-services and one rice-weather for every bar (BarSvc.qml): a copy for another screen only reads them
    onOnChanged: if (!bar.extra) BarSvc.shown = bar.on || bar.ghostOnly
    onGhostOnlyChanged: if (!bar.extra) BarSvc.shown = bar.on || bar.ghostOnly
    Component.onCompleted: if (!bar.extra) BarSvc.shown = bar.on || bar.ghostOnly

    // ---------- settings (~/.config/rice/bar.json) ----------
    property var bc: ({})
    // no bar.json yet (a fresh install or an update) = on. On the left or right edge VBar.qml is the bar instead
    readonly property bool vertical: bc.position === "left" || bc.position === "right"
    readonly property bool on: bc.enabled !== false && !vertical
    // the bar on the left or right edge (VBar.qml): this window stays for the island's cards only (the clock on the
    // side bar opens the island's Today card here, at the top), without the bar itself
    readonly property bool ghostOnly: bc.enabled !== false && vertical
    // the bar itself: 1 shown .. 0 gone (it fades when the bar moves to a side edge, and back)
    property real barK: on ? 1 : 0
    Behavior on barK { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    // the style asked for; the bar fades and settles into it (sty follows want once the old look has gone)
    readonly property string want: bc.style === undefined || bc.style === "" ? "flow"
        : (bc.style === "google" ? "dynamic" : (bc.style === "flat" ? "flow" : bc.style === "pills" ? "islands" : bc.style === "notch" && bc.notch_all === true ? "one"
        : ["flow", "islands", "notch", "floating", "one", "capsule", "drops", "wings"].indexOf(bc.style) >= 0 ? bc.style : "dynamic"))
    property string sty: "dynamic"
    property real swap: 0                       // 0 shown .. 1 gone (while the style changes)
    property bool styReady: false
    onWantChanged: {
        if (!styReady) { sty = want; return }
        if (want !== sty) styAnim.restart()
    }
    // top or bottom: a move to the other edge plays out the same way (it goes, moves, comes back)
    readonly property bool wantBottom: bc.position === "bottom"
    onWantBottomChanged: {
        if (!styReady) { atBottom = wantBottom; return }
        if (wantBottom !== atBottom) styAnim.restart()
    }
    Timer { running: true; interval: 1200; onTriggered: { bar.sty = bar.want; bar.atBottom = bar.wantBottom; bar.styReady = true } }
    SequentialAnimation {
        id: styAnim
        NumberAnimation { target: bar; property: "swap"; to: 1; duration: 170; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.accel }
        ScriptAction { script: { bar.sty = bar.want; bar.atBottom = bar.wantBottom } }
        PauseAnimation { duration: 60 }
        NumberAnimation { target: bar; property: "swap"; to: 0; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.decel }
    }
    // V9.1.2: behind the lock screen it is up and gone, and comes down when you are back (Arrive.qml)
    function hideAway() { styAnim.stop(); backA.stop(); swap = 1 }
    function comeBack() { backA.restart() }
    SequentialAnimation { id: backA; PauseAnimation { duration: 160 } NumberAnimation { target: bar; property: "swap"; to: 0; duration: 760; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.decel } }
    // the styles that are parts hanging from the edge. V10: one (a single island with everything on it, long slopes at its sides),
    // drops (three of them, away from the corners), wings (one in each corner, the middle of the screen is free) and capsule
    // (one island a little below the edge)
    readonly property bool notch: ["notch", "one", "capsule", "drops", "wings"].indexOf(sty) >= 0
    readonly property bool notchAll: sty === "one" || sty === "capsule"
    readonly property bool lifted: sty === "capsule"
    readonly property bool drops: sty === "drops"
    readonly property bool sloped: sty === "one" || drops
    readonly property bool notchSides: notch && !notchAll
    // the atom and the moon logo move while the pointer is on them (Settings > Bar > Logo moves all the time:
    // on, as before; it redraws the bar every frame of the screen)
    readonly property bool logoMove: bc.logo_move === true
    // V9.6.1: the atom lives with the computer (AtomLife.qml): on unless you turned it off
    readonly property bool logoLive: bc.logo_live !== false && !Look.flat
    // floating = the Flow bar as a rounded card below the edge (V9.1.7: without darker pills on it)
    readonly property bool card: sty === "floating"
    // flow: the colors and the state layers of the Dynamic style on one solid bar without pills
    readonly property bool flow: sty === "flow"
    readonly property real flowR: (flow || notch) && !Look.sq ? 20 * Look.rk : 0
    readonly property color flowFill: liftSurface(gp.surface)
    readonly property bool goo: sty !== "islands"     // the Material 3 look of the Dynamic style
    // the launcher and the game hub pour out of these too (Pour.qml, Launcher.qml)
    readonly property bool roots: flow || card || notch
    readonly property real pourEdge: barH + gap
    property var pourer: null                                     // the one that stands on the bar now (Pourer.qml)
    property var nf: null                                         // Notifs.qml, for the island
    property var controlCenter: null
    readonly property Item controlCard: barPop
    function toggleControlCard(x) { barPop.fromW = 32; barPop.toggle("control", x) }
    readonly property real controlOrigin: {
        const bell = slots.find(s => s && s.visible && s.shown && s.mod === "notifications")
        return bell ? bell.hx + bell.hw / 2 : hasIsland ? pourFromOf(islHost) : body.width / 2
    }
    signal toggleControl(real x)
    readonly property bool cardOpen: barPop.open || barPop.t > 0 || pourer !== null || popNext !== null
    readonly property bool centerCardOpen: ((barPop.t > 0.01 || barPop.open) && barPop.host === islHost)
        || (isl.cardShown && (isl.cardMode === "media" || isl.cardMode === "panel"))
    property bool notificationTarget: !extra
    readonly property bool islandNotifs: hasIsland && bc.island_dynamic !== false && bc.island_notifs !== false
    readonly property bool islandVolume: hasIsland && bc.island_dynamic !== false && bc.island_volume !== false
    // the Google style's colors: tonal, made from your theme color (the same as the control center)
    // (the bar's Transparency is its own now: before V4.83 it was made 0.14 more solid here, so with the default the
    // bar was nearly solid and its blur could hardly be seen)
    NPal { id: gp; theme: "shell"; alpha: bar.alpha }
    readonly property var gpal: gp
    // the colors of the cards: what lies on them lets a little of the blur through too (V8.20)
    NPal { id: cp; theme: "shell"; alpha: bar.alpha; cardAlpha: Look.tiles }
    readonly property bool hideOn: bc.autohide === true
    readonly property bool shadowOn: bc.shadow !== false && Look.shadows && Look.shadowBar
    // auto-hide: shown while the pointer is on it (and a moment after it leaves)
    property bool peek: false
    readonly property bool shownBar: (!hideOn || peek || !on || sticky || pourer !== null || isl.note !== null)       // (a notification brings a hidden bar with it)
    Timer { id: leaveT; interval: 700; onTriggered: bar.peek = false }
    readonly property bool floating: !flow && (!notch || lifted)
    // V3.36: the island is the clock (an old "clock" in the layout is the island now)
    function noClock(l) { return (l || []).map(function(m) { return m === "clock" ? "island" : m }) }
    readonly property var layRaw: bc.layout ? ({ left: noClock(bc.layout.left), center: noClock(bc.layout.center), right: noClock(bc.layout.right) })
        : ({ left: ["launcher", "workspaces", "title"], center: ["island"], right: ["music", "tray", "volume", "bluetooth", "network", "battery", "notifications", "power"] })
    function laid(l, k) { return (l.left || []).indexOf(k) >= 0 || (l.center || []).indexOf(k) >= 0 || (l.right || []).indexOf(k) >= 0 }
    // the island is a module of the layout ("island", any zone, any style, with modules beside it). Taken out in
    // Settings > Bar > Modules (island_off) the bar has no island, only its cards (clock card, volume, notifications) stay.
    // A layout from before that (no island in it, no island_off) still gets the island in the middle of the
    // middle zone, and the modules that were in the middle stay (they were lost: the zone became just the island)
    function withIsland(c) { const a = (c || []).slice(); a.splice(Math.floor(a.length / 2), 0, "island"); return a }
    readonly property var lay: sty === "wings" ? ({ left: (layAll.left || []).concat(layAll.center || []), center: [], right: layAll.right || [] }) : layAll
    readonly property var layAll: goo && bc.island_off !== true && !laid(layRaw, "island")
        ? ({ left: layRaw.left || [], center: withIsland(layRaw.center), right: layRaw.right || [] }) : layRaw
    readonly property bool hasIsland: on && laid(lay, "island")
    property Item islSlot: null                 // where the island sits in its zone
    // V10, Dynamic: what belongs together has a pill of its own: the logo and the workspaces, the music, the tray, the bell ...
    readonly property bool split: sty === "dynamic"
    readonly property var kin: ({ launcher: "a", workspaces: "a", title: "t", music: "m", visualizer: "m", tray: "y", weather: "w", sysmon: "w", island: "i", notifications: "n", volume: "q", network: "q", bluetooth: "q", battery: "q", quick: "q", power: "q" })
    property var pills: []
    readonly property bool islAlone: split || ["left", "center", "right"].some(function(z) { const m = lay[z] || []; return m.length === 1 && m[0] === "island" })
    property bool atBottom: false
    readonly property int barH: bc.height ? bc.height : 38
    // tray icons: Settings > Bar > Tray icon size (never taller than the bar)
    readonly property int traySize: Math.min(barH - 8, bc.tray_size ? bc.tray_size : 18)
    readonly property int nws: bc.workspaces ? bc.workspaces : 5
    readonly property string wsStyle: ["pacman", "letters", "numbers", "lines", "squares", "rings", "bubbles", "numpills"].indexOf(bc.ws_style) >= 0 ? bc.ws_style : "dots"
    // V6.60: how the workspaces move when you switch (Settings > Bar > Animation): bouncy (as before), smooth,
    // snappy
    readonly property string wsAnim: ["smooth", "snappy"].indexOf(bc.ws_anim) >= 0 ? bc.ws_anim : "bouncy"
    readonly property int wsEase: wsAnim === "bouncy" ? Easing.OutBack : (wsAnim === "snappy" ? Easing.OutQuint : Easing.OutCubic)
    readonly property int wsDur: wsAnim === "snappy" ? 150 : (wsAnim === "smooth" ? 340 : 260)
    // the launcher button: a distro logo (Nerd Font) or the app grid (Settings > Bar > Launcher icon)
    readonly property var logos: ({
        tux: 0xF17C, arch: 0xF303, gentoo: 0xF30D, fedora: 0xF30A, debian: 0xF306, ubuntu: 0xF31B, nixos: 0xF313,
        cachyos: 0xF385, endeavouros: 0xF322, manjaro: 0xF312, linuxmint: 0xF30E, opensuse: 0xF314, void: 0xF32E,
        alpine: 0xF300, pop: 0xF32A, kali: 0xF327, centos: 0xF304, raspbian: 0xF315, elementary: 0xF309, zorin: 0xF32F,
        nobara: 0xF380, artix: 0xF31F, slackware: 0xF318, garuda: 0xF303, mageia: 0xF310, rocky: 0xF32B
    })
    // the colors of the atom / moon on the launcher button (Settings > Bar > Launcher icon)
    readonly property string logoColor: bc.logo_color || "default"
    function logoPal(kind) {
        const k = logoColor, a = gp.primary
        const P = {
            white: ["#ffffff", "#e6e6ec", "#9c9caa", "#d8d8e0"],
            gold: ["#fff6e4", "#ffb35c", "#ff8a3d", "#ff9d4d"],
            ice: ["#f2fbff", "#7fd0ff", "#3d6bff", "#6fbfff"],
            rose: ["#fff0f5", "#ff7aa8", "#8a3dff", "#ff6f9f"],
            violet: ["#f6f0ff", "#b58cff", "#5b3dff", "#9d7bff"]
        }
        if (k === "theme") return [Qt.lighter(a, 1.5), a, Qt.darker(a, 1.7), a]
        if (P[k]) return P[k]
        return kind === "moon" ? ["#ffffff", "#b9bfd8", "#8a93d8", "#cfd6ff"] : ["#e9f2ff", "#8fb4ff", "#6b7dff", "#7d9dff"]
    }
    property var osIds: []
    Process {
        id: osProc
        running: true
        command: ["bash", "-c", ". /etc/os-release 2>/dev/null; echo \"$ID $ID_LIKE\""]
        stdout: StdioCollector { onStreamFinished: bar.osIds = text.trim().toLowerCase().split(/\s+/) }
    }
    readonly property string logoKey: {
        const k = bc.logo || "auto"
        if (k === "apps" || k === "atom" || k === "moon") return k
        if (k !== "auto") return logos[k] !== undefined ? k : "apps"
        for (let i = 0; i < osIds.length; i++) {
            const id = osIds[i] === "opensuse-tumbleweed" || osIds[i] === "opensuse-leap" ? "opensuse" : osIds[i]
            if (logos[id] !== undefined) return id
        }
        return "tux"
    }
    readonly property color fg: goo ? gp.fg : Look.light ? "#16171a" : "#F6F5F4"
    readonly property color dim: goo ? gp.dim : Look.mist(0.66)
    readonly property color line: goo ? "transparent" : Look.veil(0.09)
    readonly property real alpha: Look.flat ? 1 : Look.firm(bc.opacity !== undefined ? bc.opacity : 0.72)
    readonly property color bg: liftSurface(Look.boxed || goo ? gp.surface : (Look.light ? Qt.rgba(0.965, 0.965, 0.97, alpha) : Qt.rgba(0.05, 0.05, 0.05, alpha)))
    function liftSurface(c) {
        const lift = Look.light ? 0.22 : 0.045
        return Qt.rgba(c.r + (1 - c.r) * lift, c.g + (1 - c.g) * lift, c.b + (1 - c.b) * lift, c.a)
    }
    readonly property real gap: floating ? 8 : 0
    property string cfgText: ""
    property bool cfgReady: false
    readonly property string home: Quickshell.env("HOME")

    Trigger {
        path: bar.home + "/.config/rice/bar.json"
        every: 2000
        onContent: function(t) {
            const x = t.trim()
            if (x === bar.cfgText && bar.cfgReady) return
            bar.cfgText = x
            try { bar.bc = x === "" ? ({}) : JSON.parse(x) } catch (e) { }
            bar.cfgReady = true
        }
    }

    // ---------- the window ----------
    visible: on || ghostOnly || barK > 0.01
    color: "transparent"
    anchors { top: !atBottom; bottom: atBottom; left: true; right: true }
    // A bar and its attached cards blur on the same surface to avoid a seam.
    readonly property bool unifiedCards: on && !vertical && (roots || joinSpan > 0)
    property var gamePanel: null
    readonly property bool gamePanelActive: !!gamePanel && gamePanel.hug && (gamePanel.pre || gamePanel.showing)
    readonly property var gameCard: gamePanelActive && gamePanel.joined ? gamePanel : null
    // Keep the layer size after the first game panel so closing cannot flash a new buffer.
    property real reservedGameRoom: 0
    readonly property real fullH: barH + gap * 2 + Math.max(460, reservedGameRoom)
    implicitHeight: unifiedCards ? fullH : barH + gap * 2 + 64
    readonly property real slideOffset: barSlide.y
    readonly property var panelPalette: cp
    readonly property Item islandGlass: unifiedCards ? joinedGlass : null
    readonly property Item cardRoot: unifiedCards ? joinedCards : holder
    readonly property Item cardKeys: unifiedCards ? joinedKeys : keyCatch
    Item {
        id: joinedCards
        x: body.x; y: body.y
        width: body.width; height: body.height
        opacity: body.opacity
        z: 2
        Item { id: joinedKeys; Keys.onPressed: event => bar.dismissOnKey(event) }
    }
    PanelWindow {
        id: cw
        screen: bar.screen
        visible: bar.visible && (!bar.unifiedCards && (bar.sticky || barPop.t > 0 || isl.cardShown))
        color: "transparent"
        anchors { top: !bar.atBottom; bottom: bar.atBottom; left: true; right: true }
        implicitHeight: bar.fullH
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "rice-bar"
        WlrLayershell.keyboardFocus: bar.sticky ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        mask: Region { item: cwPop; Region { item: cwIsl } }
        // stands where the bar does, so everything in it is placed as if it lay in the bar
        Item {
            id: holder
            x: bar.gap; y: bar.atBottom ? cw.height - bar.barH - bar.gap : bar.gap
            width: parent.width - 2 * bar.gap; height: bar.barH
            opacity: body.opacity
        }
        Item { id: cwPop; x: holder.x + barPop.x; y: holder.y + barPop.y; width: barPop.visible ? barPop.width : 0; height: barPop.height }
        Item { id: cwIsl; x: holder.x + isl.x + isl.cardItem.x; y: holder.y + isl.y + isl.cardItem.y; width: isl.cardShown && bar.shownBar ? isl.cardItem.width : 0; height: isl.cardItem.height }
        Item { id: keyCatch; focus: true; Keys.onPressed: event => bar.dismissOnKey(event) }
        // (a bar that hides stays while you are on its card)
        HoverHandler { enabled: bar.hideOn; onHoveredChanged: bar.near(hovered) }
        NiriBlur {
            win: cw; radius: 24
            items: [barPop.look, isl.joint]
        }
    }
    function near(yes) { if (yes) { leaveT.stop(); peek = true } else leaveT.restart() }
    // V6.80: with the frame the bar takes the whole edge, ignoring the room the frame keeps at the sides (its
    // strips were placed first, so the bar was 8 px short at both ends and the wallpaper showed in its corners);
    // the frame keeps the bar's room for it instead (ScreenFrame.qml).
    // V6.82: that is exclusiveZone -1 itself. Quickshell turns the mode back to Normal whenever exclusiveZone is
    // set, so "Ignore" with a zone of 0 became "Normal, 0": the bar then kept clear of the frame's strip for it and
    // sat a whole bar higher, with the wallpaper under it
    readonly property bool ignoreZone: !cfgReady || hideOn || !on
    exclusionMode: ignoreZone ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: ignoreZone ? -1 : barH + gap * 2 + (Fest.lights !== "" ? 6 : 0)          // (Christmas: a little room for the lights)
    // only the bar (and the recording island) take the pointer; auto-hide: only a thin strip at the edge
    mask: Region {
        item: !bar.on ? hitNone : (bar.shownBar ? hitBar : hitStrip)
        Region { item: bar.unifiedCards ? hitNone : hitPop; intersection: Intersection.Subtract }
        Region { item: bar.unifiedCards ? hitPop : hitNone }
        Region { item: bar.unifiedCards ? hitIsl : hitNone }
        Region { item: hitRec }
        Region { item: hitControlShelf }
        Region { item: hitGame }
    }
    Item {
        id: hitGame
        readonly property Item card: bar.gameCard ? bar.gameCard.card : null
        x: card ? body.x + card.x : 0; y: card ? body.y + card.y : 0
        width: card && card.visible ? card.width : 0; height: card ? card.height : 0
    }
    Item { id: hitPop; x: body.x + barPop.x; y: body.y + barPop.y; width: barPop.visible ? barPop.width : 0; height: barPop.height }
    Item {
        id: hitControlShelf
        readonly property rect area: bar.controlCenter ? bar.controlCenter.shelfRect : Qt.rect(0, 0, 0, 0)
        x: body.x + area.x; y: body.y + area.y
        width: area.width; height: area.height
    }
    // a card of the island or the tray menu is open: Esc, a click on the desktop (shell.qml) or another window closes it
    readonly property bool sticky: popNext !== null || isl.sticky || barPop.open || (gameCard !== null && gameCard.pre)
    function closeCards() {
        popNext = null
        if (gamePanelActive && gamePanel.pre) gamePanel.hide()
        isl.closeCards(); barPop.close()
    }
    property var outsideCatcher: null
    onOutsideCatcherChanged: if (outsideCatcher && sticky) cardKeys.forceActiveFocus()
    function dismissOnKey(event) {
        if (!sticky || (event.key !== Qt.Key_Escape && !outsideCatcher)) return
        event.accepted = true
        dismissCards()
    }
    function dismissCards() {
        if (controlCenter && controlCenter.edit) controlCenter.away()
        else closeCards()
    }
    // the bar moves or changes its style: what is open belongs to the old one
    onVerticalChanged: closeCards()
    onAtBottomChanged: closeCards()
    onStyChanged: closeCards()
    onStickyChanged: if (sticky) cardKeys.forceActiveFocus()
    WlrLayershell.keyboardFocus: unifiedCards && sticky ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Item {
        id: hitIsl
        x: body.x + isl.x + isl.cardRect.x; y: body.y + isl.y + isl.cardRect.y
        width: isl.cardShown && bar.shownBar ? isl.cardRect.width : 0
        height: isl.cardRect.height
    }
    MouseArea {
        anchors.fill: hitBar
        z: -1
        enabled: bar.on && bar.shownBar && (bar.sticky || isl.cardShown)
        onClicked: bar.dismissCards()
    }
    Item { id: hitBar; width: parent.width; height: bar.barH + bar.gap * 2; y: bar.atBottom ? parent.height - height : 0 }
    Item {
        id: hitRec
        x: body.x + recIsland.x; width: recIsland.width
        height: bar.recOn && bar.shownBar ? 54 : 0
        y: bar.atBottom ? body.y - height : bar.barH + bar.gap * 2
    }
    Item { id: hitAll; anchors.fill: parent }
    Item { id: hitNone; width: 0; height: 0 }
    Item { id: hitStrip; width: parent.width; height: 3; y: bar.atBottom ? parent.height - 3 : 0 }
    // niri: blur behind whatever the bar is made of in this style (Hyprland: a layer rule)
    readonly property var glassParts: {
        const l = [recIsland]
        if (flow || card) l.push(bodyBg, footL, footR)
        else if (notch) l.push(footL, footR, nl, nc, nr)
        else if (split) l.push(...pills)
        else l.push(zl, zc, zr)
        if (!roots) l.push(isl.shell)
        return l
    }
    NiriBlur {
        win: bar; radius: 23
        items: bar.unifiedCards ? bar.glassParts.concat(bar.gameCard ? [bar.gameCard.card] : [barPop.look, isl.joint]) : bar.glassParts
    }
    HoverHandler {
        enabled: bar.hideOn
        onHoveredChanged: bar.near(hovered)
    }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "rice-bar"

    // ---------- screen recording (rice-hotcorner record): the island under the bar ----------
    readonly property bool recOn: BarSvc.recOn
    readonly property real recStart: BarSvc.recStart
    readonly property bool micMuted: BarSvc.micMuted
    property real nowS: Date.now() / 1000
    readonly property string recTime: {
        const t = Math.max(0, Math.floor(nowS - recStart))
        return two(Math.floor(t / 3600)) + ":" + two(Math.floor(t / 60) % 60) + ":" + two(t % 60)
    }
    Trigger {
        path: bar.home + "/.cache/rice/record.json"
        every: 2500
        onContent: function(t) {
            let j = null
            try { j = t.trim() !== "" ? JSON.parse(t) : null } catch (e) { j = null }
            BarSvc.recOn = j !== null
            if (j) {
                BarSvc.recStart = j.start || Date.now() / 1000
                if (!bar.extra) { recCheck.running = true; micProc.running = true }
            }
        }
    }
    Timer { interval: 1000; running: bar.recOn; repeat: true; onTriggered: bar.nowS = Date.now() / 1000 }
    // a recorder that quit on its own leaves its files behind: check now and then that it still runs
    Timer { interval: 5000; running: bar.recOn && !bar.extra; repeat: true; onTriggered: { if (!recCheck.running) recCheck.running = true; if (!micProc.running) micProc.running = true } }
    Process {
        id: recCheck
        command: ["bash", "-c", "p=$(cat \"$HOME/.cache/rice/record.pid\" 2>/dev/null); [ -n \"$p\" ] && kill -0 \"$p\" 2>/dev/null && echo 1 || { rm -f \"$HOME/.cache/rice/record.pid\" \"$HOME/.cache/rice/record.json\"; echo 0; }"]
        stdout: StdioCollector { onStreamFinished: if (text.trim() === "0") BarSvc.recOn = false }
    }
    Process {
        id: micProc
        command: ["bash", "-c", "wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: BarSvc.micMuted = text.indexOf("MUTED") >= 0 }
    }

    // ---------- the things the bar shows ----------
    // the tray, without the network and Bluetooth applets when the bar shows Wi-Fi and Bluetooth itself (niri and
    // some distros start nm-applet and blueman on their own: a second Wi-Fi icon next to the battery)
    function hasMod(n) { const l = bar.lay || {}; return [].concat(l.left || [], l.center || [], l.right || []).indexOf(n) >= 0 }
    readonly property var trayItems: {
        const all = SystemTray.items.values || []
        const net = hasMod("network"), bt = hasMod("bluetooth")
        return all.filter(function(it) {
            const k = (it.id || "").toLowerCase()
            if (net && /nm-applet|networkmanager|network manager|nm-tray|connman/.test(k)) return false
            if (bt && /blueman|bluetooth/.test(k)) return false
            return true
        })
    }
    // workspaces: Hyprland or niri (Wm.qml)
    readonly property string outputName: screen ? screen.name : ""
    readonly property int focusedId: Wm.activeId(outputName)
    function occupied(id) { return Wm.occupied(id, outputName) }
    function maxWs() { return Wm.maxWs(bar.nws, outputName) }
    // ws-go: Hyprland (its Lua dispatchers) or niri (focus-workspace)
    function goWs(id) { Wm.goWs(id) }
    function run(cmd) { Quickshell.execDetached(["bash", "-c", cmd]) }

    function pickPlayer() {
        const l = Mpris.players.values
        for (let i = 0; i < l.length; i++) if (l[i].isPlaying) return l[i]
        return null
    }
    readonly property var player: pickPlayer()
    readonly property string track: player ? ((player.trackArtist ? player.trackArtist + " - " : "") + (player.trackTitle || "")) : ""

    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [bar.sink] }
    readonly property real vol: Vol.of(sink)
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false

    readonly property var batt: UPower.displayDevice
    readonly property bool hasBatt: batt && batt.isPresent && batt.isLaptopBattery
    readonly property real battPct: batt ? Math.round(batt.percentage * 100) : 0
    readonly property bool charging: batt && (batt.state === UPowerDeviceState.Charging || batt.state === UPowerDeviceState.FullyCharged)
    readonly property bool plugged: hasBatt && !UPower.onBattery

    readonly property var svc: BarSvc.state

    property var now: new Date()
    Timer {
        interval: bc.seconds === true ? 1000 : 15000
        running: bar.visible && bar.shownBar && (bar.on || bar.ghostOnly) && !Look.locked
        repeat: true
        triggeredOnStart: true
        onTriggered: bar.now = new Date()
    }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    readonly property string days: "SunMonTueWedThuFriSat"
    readonly property string months: "JanFebMarAprMayJunJulAugSepOctNovDec"
    // 24 or 12 hour clock: Settings > Sound & language > Language & region (rice-region)
    property bool h12: false
    Trigger {
        path: bar.home + "/.config/rice/region.json"
        every: 5000
        onContent: function(t) { bar.h12 = /"clock": *"12"/.test(t) }
    }
    readonly property string timeText: (h12 ? ((now.getHours() + 11) % 12 + 1) : two(now.getHours())) + ":" + two(now.getMinutes())
                                       + (bc.seconds === true ? ":" + two(now.getSeconds()) : "") + (h12 ? (now.getHours() < 12 ? " AM" : " PM") : "")
    readonly property string dateText: days.substr(now.getDay() * 3, 3) + " " + now.getDate() + " " + months.substr(now.getMonth() * 3, 3)

    // ---------- the modules ----------
    function compFor(n) {
        switch (n) {
        case "launcher": return mLauncher
        case "workspaces": return mWorkspaces
        case "title": return mTitle
        case "clock": return mClock
        case "tray": return mTray
        case "volume": return mVolume
        case "network": return mNetwork
        case "bluetooth": return mBluetooth
        case "battery": return mBattery
        case "notifications": return mNotify
        case "power": return mPower
        case "island": return mIsland
        case "visualizer": return mViz
        case "weather": return mWeather
        case "sysmon": return mSysmon
        case "music": return split ? mSong : mMusic
        case "quick": return mQuick
        }
        return null
    }

    // Keep fast foreground updates off the blurred buffer when the bar is settled.
    component BarForeground: Item {
        id: foreground
        property int padding: 0
        property bool stayWithCards: false
        readonly property alias paintItem: ink
        readonly property rect bounds: {
            if (!Wm.hypr || !bar.screen || !bar.on || !bar.visible || !visible || !bar.shownBar
                    || Look.locked || bar.swap !== 0 || bar.slideOffset !== 0
                    || (!stayWithCards && bar.joinedVisible)
                    || width <= 0 || height <= 0) return Qt.rect(0, 0, 0, 0)
            let x = 0, y = 0
            for (let item = foreground; item; item = item.parent) {
                if (item.scale !== 1 || item.opacity !== 1 || item.clip) return Qt.rect(0, 0, 0, 0)
                x += item.x
                y += item.y
            }
            const edgeY = bar.atBottom ? y - bar.height + bar.screen.height : y
            return Qt.rect(x - padding, edgeY - padding, width + 2 * padding, height + 2 * padding)
        }
        Item {
            id: ink
            parent: surface.visible ? surface.contentItem : foreground
            x: surface.visible ? foreground.bounds.x - Math.floor(foreground.bounds.x) + foreground.padding : 0
            y: surface.visible ? foreground.bounds.y - Math.floor(foreground.bounds.y) + foreground.padding : 0
            width: foreground.width
            height: foreground.height
        }
        PanelWindow {
            id: surface
            readonly property rect box: foreground.bounds
            screen: bar.screen
            visible: !!screen && box.width > 0 && box.x >= 0 && box.y >= 0
                && box.x + box.width <= screen.width && box.y + box.height <= screen.height
            color: "transparent"
            anchors { left: true; top: !bar.atBottom; bottom: bar.atBottom }
            implicitWidth: Math.max(1, Math.ceil(box.x + box.width) - Math.floor(box.x))
            implicitHeight: Math.max(1, Math.ceil(box.y + box.height) - Math.floor(box.y))
            margins {
                left: surface.visible ? Math.floor(surface.box.x) : 0
                top: surface.visible && !bar.atBottom ? Math.floor(surface.box.y) : 0
                bottom: surface.visible && bar.atBottom ? screen.height - Math.ceil(surface.box.y + surface.box.height) : 0
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "rice-bar-foreground"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}
        }
    }

    Component { id: mLauncher
        Item { property bool shown: true; width: bar.goo ? bar.barH - 8 : (bar.logoKey === "atom" ? 34 : bar.logoKey === "moon" ? 28 : 22); height: bar.barH
            // Google: the launcher sits in a circle of your key color
            Rectangle { visible: bar.goo; anchors.centerIn: parent; width: parent.width; height: width; radius: Look.sq ? 0 : Look.rk * (lm.pressed ? width * 0.3 : width / 2)
                // grey colors (a black or white wallpaper): a dark circle with a light icon, it fits the bar
                color: gp.mono ? gp.container : gp.primary; scale: lm.containsMouse ? 1.06 : 1
                Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } } }
            MIcon { visible: bar.logoKey === "apps"; anchors.centerIn: parent; name: "apps"; glyph: String.fromCodePoint(0xF003B); size: 18; color: bar.goo ? (gp.mono ? gp.inkContainer : gp.inkPrimary) : (lm.containsMouse ? bar.fg : bar.dim)
                scale: lm.containsMouse ? 1.12 : 1; Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } } }
            // DarkShadow's own logos: the atom (its electrons run) or the moon
            BarForeground {
                id: atomSurface
                visible: bar.logoKey === "atom"
                anchors.centerIn: parent
                width: atom.size; height: width
                padding: 6
                AtomMark {
                    id: atom
                    parent: atomSurface.paintItem
                    visible: atomSurface.visible
                    size: bar.goo ? bar.barH - 12 : 32
                    extras: false
                    // on the launcher's circle it takes the ink of the circle, unless you picked colors for it
                    readonly property color ink: gp.mono ? gp.inkContainer : gp.inkPrimary
                    readonly property var pl: bar.goo && bar.logoColor === "default" ? [ink, ink, ink, ink] : bar.logoPal("atom"); hot: pl[0]; warm: pl[1]; cool: pl[2]; glowColor: pl[3]
                    // (pointed at, it runs as before)
                    live: bar.logoLive && !lm.containsMouse && !bar.logoMove; load: AtomLife.load; beat: AtomLife.beat
                    running: visible && bar.shownBar && (lm.containsMouse || bar.logoMove || bar.logoLive) && !Look.covered && !Look.locked; scale: lm.containsMouse ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                }
            }
            AtomHold { on: atom.running && atom.live }
            MoonMark { visible: bar.logoKey === "moon"; anchors.centerIn: parent; size: bar.goo ? bar.barH - 8 : 28; extras: false
                readonly property var pl: bar.logoPal("moon"); moonTop: pl[0]; moonBottom: pl[1]; glowColor: pl[3]
                running: visible && (lm.containsMouse || bar.logoMove); scale: lm.containsMouse ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } } }
            Text { visible: bar.logoKey !== "apps" && bar.logoKey !== "atom" && bar.logoKey !== "moon"; anchors.centerIn: parent; anchors.horizontalCenterOffset: 1
                text: bar.logos[bar.logoKey] !== undefined ? String.fromCodePoint(bar.logos[bar.logoKey]) : ""
                font.family: Fonts.icons; font.pixelSize: bar.goo ? 17 : 18; color: bar.goo ? (gp.mono ? gp.inkContainer : gp.inkPrimary) : bar.fg
                scale: lm.containsMouse ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } } }
            Loader { active: Fest.hats; sourceComponent: Hat { size: bar.barH - 8; y: -3 } }
            MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); bar.run("\"$HOME/.local/bin/rice-launch\"") } }
        }
    }

    Component { id: mWorkspaces
        WsStrip { host: bar }
    }

    // the window's title, then its app's icon at the end.
    // The icon is found as a file (Icons.qml) and drawn by a plain Image that loads in the background.
    // V4.02 and before drew it through the icon theme (Quickshell.iconPath + IconImage) right when the window
    // changed: Qt 6.12's SVG icon engine can crash there, and it took the bar and the widgets down with it.
    Component { id: mTitle
        Item {
            id: tt
            readonly property var tl: ToplevelManager.activeToplevel
            readonly property string title: tl ? (tl.title || "") : ""
            // the app's icon name, worked out a moment after the window changes (never inside that change)
            property string appId: ""
            Timer { id: idT; interval: 120; onTriggered: tt.appId = tt.tl ? Icons.appKey(tt.tl.appId, tt.tl.title) : "" }
            onTlChanged: idT.restart()
            Connections { target: tt.tl; ignoreUnknownSignals: true; function onAppIdChanged() { idT.restart() } function onTitleChanged() { idT.restart() } }
            Component.onCompleted: idT.restart()
            readonly property string iconName: {
                if (appId === "") return ""
                const e = DesktopEntries.heuristicLookup(appId)
                return e && e.icon ? e.icon : appId.toLowerCase()
            }
            readonly property string appIcon: Icons.get(iconName)
            readonly property bool shown: title !== ""
            // Settings > Bar > App icon by the title: left, right (default) or off
            readonly property string side: bar.bc.title_icon === "left" || bar.bc.title_icon === "off" ? bar.bc.title_icon : "right"
            height: bar.barH
            width: Math.min(tTxt.implicitWidth, Math.max(120, bar.width * 0.2)) + (ic.visible ? 24 : 0)
            Text { id: tTxt; anchors.verticalCenter: parent.verticalCenter
                x: ic.visible && tt.side === "left" ? 24 : 0
                width: Math.min(implicitWidth, Math.max(120, bar.width * 0.2)); elide: Text.ElideRight
                text: tt.title; color: bar.dim; font.family: Fonts.main; font.pixelSize: 12 }
            Image { id: ic; visible: tt.appIcon !== "" && tt.side !== "off" && status === Image.Ready
                anchors.verticalCenter: parent.verticalCenter
                x: tt.side === "left" ? 0 : tTxt.width + 8; width: 16; height: 16
                sourceSize.width: 32; sourceSize.height: 32
                asynchronous: true; cache: true; smooth: true; mipmap: true; fillMode: Image.PreserveAspectFit
                source: tt.appIcon
                opacity: visible ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
        }
    }

    Component { id: mClock
        Item { property bool shown: true; height: bar.barH
            width: bar.goo ? gRow.width + 8 : Math.max(ct.implicitWidth, cd.implicitWidth) + 12
            // Google: the time, then the date, side by side
            Row { id: gRow; visible: bar.goo; anchors.centerIn: parent; spacing: 8
                Text { anchors.verticalCenter: parent.verticalCenter; text: bar.timeText; color: gp.inkContainer
                    font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.DemiBold }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 4; height: 4; radius: Look.sq ? 0 : Look.rk * (2); color: gp.inkContainer; opacity: 0.5 }
                Text { anchors.verticalCenter: parent.verticalCenter; text: bar.dateText; color: gp.inkContainer; opacity: 0.8
                    font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium } }
            Text { id: ct; visible: !bar.goo; anchors.centerIn: parent; text: bar.timeText; color: bar.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.Medium
                opacity: cm.containsMouse ? 0 : 1; scale: cm.containsMouse ? 0.9 : 1
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } } }
            Text { id: cd; visible: !bar.goo; anchors.centerIn: parent; text: bar.dateText; color: bar.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.Medium
                opacity: cm.containsMouse ? 1 : 0; scale: cm.containsMouse ? 1 : 1.1
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } } }
            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { Sfx.play("click"); bar.run("\"$HOME/.local/bin/rice-dashboard\" open") } }
        }
    }

    Component { id: mTray
        Item {
            readonly property bool shown: bar.trayItems.length > 0
            width: trayRow.width
            height: bar.barH
            BarForeground {
                id: traySurface
                stayWithCards: true
                anchors.centerIn: parent
                width: parent.width
                height: bar.traySize
            }
            Row {
                id: trayRow
                height: parent.height
                spacing: 10
                Repeater {
                    model: bar.trayItems
                    delegate: Item {
                        id: ti
                        width: bar.traySize; height: bar.barH
                        required property var modelData
                        required property int index
                        readonly property string wantedIcon: bar.shownBar ? Icons.src(modelData.icon) : ""
                        Component.onCompleted: trayIcon.source = wantedIcon
                        // Coalesce bursts from status icons before replacing the image.
                        onWantedIconChanged: if (!iconTick.running) iconTick.start()
                        Timer { id: iconTick; interval: 125; onTriggered: trayIcon.source = ti.wantedIcon }
                        Image {
                            id: trayIcon
                            parent: traySurface.paintItem
                            x: ti.x
                            width: bar.traySize; height: width
                            sourceSize.width: Math.ceil(width * (Screen.devicePixelRatio || 1))
                            sourceSize.height: sourceSize.width
                            asynchronous: true
                            retainWhileLoading: true
                            cache: false
                        }
                        MouseArea {
                            id: tm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            // left: the app, right: its menu in the shell's look (with Close app), middle: its second action
                            onClicked: function(m) {
                                if (m.button === Qt.RightButton || modelData.onlyMenu) {
                                    const p = ti.mapToItem(body, ti.width / 2, 0)
                                    bar.toggleTray(modelData, p.x, ti.index === 0)
                                } else if (m.button === Qt.MiddleButton) modelData.secondaryActivate()
                                else modelData.activate()
                            }
                        }
                    }
                }
            }
        }
    }

    Component { id: mVolume
        Item { property bool shown: true; width: 24; height: bar.barH
            MIcon { anchors.centerIn: parent; size: 22; color: bar.muted ? bar.dim : bar.fg
                name: bar.muted ? "volume_off" : (bar.vol < 0.34 ? "volume_mute" : (bar.vol < 0.67 ? "volume_down" : "volume_up"))
                glyph: String.fromCodePoint(bar.muted ? 0xF0581 : (bar.vol < 0.34 ? 0xF057F : (bar.vol < 0.67 ? 0xF0580 : 0xF057E))) }
            MouseArea { id: vm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(m) {
                    // left: the sound menu, right: mute
                    if (m.button === Qt.LeftButton) { Sfx.play("click"); bar.popAt(parent, "sound"); return }
                    if (bar.sink && bar.sink.audio) bar.sink.audio.muted = !bar.sink.audio.muted
                }
                onWheel: function(e) { Vol.nudge(bar.sink, Look.notches(e) * 0.04) } }
            HoverLine { on: vm.containsMouse && !bar.cardOpen; full: 16 * Math.min(1, bar.vol); color: bar.fg }   // how loud, as a line under the icon
        }
    }

    Component { id: mNetwork
        Item { property bool shown: true; width: 22; height: bar.barH
            MIcon { anchors.centerIn: parent; size: 18; color: bar.svc.network ? bar.fg : bar.dim
                name: bar.svc.network ? "wifi" : "wifi_off"
                glyph: String.fromCodePoint(bar.svc.network ? 0xF05A9 : 0xF05AA) }
            MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(m) {
                    Sfx.play("click"); bar.popAt(parent, "wifi")
                } }
            HoverLine { on: nm.containsMouse && !bar.cardOpen; color: bar.fg }
        }
    }

    // V10: Wi-Fi and volume in one pill, which opens the quick panel (CardQuick.qml). The wheel: louder, quieter; the right button: mute
    Component { id: mQuick
        Item { property bool shown: true; width: qp.width + 4; height: bar.barH
            Rectangle {
                id: qp
                readonly property bool up: barPop.open && barPop.kind === "quick"
                anchors.centerIn: parent; height: Math.min(30, bar.barH - 8); width: qr.implicitWidth + (up || qm.containsMouse ? 30 : 24)
                radius: Look.sq ? 0 : Look.rk * (qm.pressed || up ? 10 : height / 2); color: up || qm.containsMouse ? gp.primary : gp.container
                Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                readonly property color ink: up || qm.containsMouse ? gp.inkPrimary : gp.inkContainer
                Row { id: qr; anchors.centerIn: parent; spacing: 8
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; color: qp.ink; name: bar.muted ? "volume_off" : (bar.vol < 0.34 ? "volume_mute" : (bar.vol < 0.67 ? "volume_down" : "volume_up"))
                        glyph: String.fromCodePoint(bar.muted ? 0xF0581 : (bar.vol < 0.34 ? 0xF057F : (bar.vol < 0.67 ? 0xF0580 : 0xF057E))) }
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; color: qp.ink; opacity: bar.svc.network ? 1 : 0.6; name: bar.svc.network ? "wifi" : "wifi_off"; glyph: String.fromCodePoint(bar.svc.network ? 0xF05A9 : 0xF05AA) } }
            }
            MouseArea { id: qm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(m) { if (m.button === Qt.LeftButton) { Sfx.play("click"); bar.popAt(parent, "quick") } else if (bar.sink && bar.sink.audio) bar.sink.audio.muted = !bar.sink.audio.muted }
                onWheel: function(e) { Vol.nudge(bar.sink, Look.notches(e) * 0.04) } }
        }
    }

    Component { id: mBluetooth
        Item { property bool shown: true; width: 22; height: bar.barH
            MIcon { anchors.centerIn: parent; size: 18; color: bar.svc.bluetooth ? bar.fg : bar.dim
                name: bar.svc.bluetooth ? "bluetooth" : "bluetooth_disabled"
                glyph: String.fromCodePoint(bar.svc.bluetooth ? 0xF00AF : 0xF00B2) }
            MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(m) {
                    Sfx.play("click"); bar.popAt(parent, "bluetooth")
                } }
            HoverLine { on: bm.containsMouse && !bar.cardOpen; color: bar.fg }
        }
    }

    // how it looks: Settings > Bar > Battery (BattIcon.qml); a click opens its card (CardBattery.qml)
    readonly property bool saver: UPower.onBattery && PowerProfiles.profile === PowerProfile.PowerSaver
    Component { id: mBattery
        Item { readonly property bool shown: bar.hasBatt; width: bt.width + 6; height: bar.barH
            BattIcon { id: bt; anchors.centerIn: parent
                kind: bar.bc.batt_style || "pixel"; s: Math.round(bar.barH * 0.48)
                pct: bar.battPct; charging: bar.charging; saver: bar.saver
                fg: bar.fg; accent: bar.bc.batt_tint === "white" ? bar.fg : gp.primary; signs: bar.bc.batt_tint === "signs"; family: Fonts.main }
            MouseArea { id: btm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { Sfx.play("click"); bar.popAt(parent, "battery") } }
            HoverLine { on: btm.containsMouse && !bar.cardOpen; full: bt.width * 0.7; color: bar.fg }
        }
    }

    Component { id: mNotify
        Item { property bool shown: true; width: 22; height: bar.barH
            MIcon { anchors.centerIn: parent; size: 18; color: bar.svc.dnd ? bar.dim : bar.fg
                name: bar.svc.dnd ? "notifications_off" : "notifications"
                glyph: String.fromCodePoint(bar.svc.dnd ? 0xF009B : 0xF009A) }
            MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                onClicked: function(m) {
                    if (m.button === Qt.RightButton) {
                        bar.run("\"$HOME/.local/bin/rice-cc\" dnd toggle")
                        BarSvc.refreshSoon()
                    } else bar.toggleControl(parent.mapToItem(body, parent.width / 2, 0).x)
                } }
            HoverLine { on: dm.containsMouse && !bar.cardOpen; color: bar.fg }
        }
    }

    // the island's place in its zone: as wide as the island at rest; the island itself floats on top (it grows
    // out of the bar), centred on this place
    Component { id: mIsland
        Item {
            id: ip
            property bool shown: true
            width: Math.round(isl.restW); height: bar.barH
            Behavior on width { NumberAnimation { duration: Look.ms(300); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            // where it is in the bar (follows the slot, the row and the zone as they move)
            readonly property real bx: parent && parent.parent && parent.parent.parent && parent.parent.parent.parent
                ? x + parent.x + parent.parent.x + parent.parent.parent.x + parent.parent.parent.parent.x : 0
            // where it is inside its zone (without the zone's own place, so the notch can centre on it)
            readonly property real inZone: parent && parent.parent && parent.parent.parent
                ? x + parent.x + parent.parent.x + parent.parent.parent.x : 0
            Component.onCompleted: bar.islSlot = ip
            Component.onDestruction: if (bar.islSlot === ip) bar.islSlot = null
        }
    }

    // the music, as a few moving bars (Settings > Bar > Modules: Visualizer)
    Component { id: mViz
        Item { property bool shown: true; width: vz.implicitWidth + 8; height: bar.barH
            BarForeground {
                id: vizSurface
                anchors.centerIn: parent
                width: vz.implicitWidth; height: vz.implicitHeight
                BarViz {
                    id: vz
                    parent: vizSurface.paintItem
                    active: bar.on && vizSurface.visible && bar.shownBar
                    thick: bar.barH - 8
                    color: gp.primary
                }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (bar.player) bar.player.togglePlaying() }
        }
    }

    // ---------- Weather, System, Date: small modules that open a card under them (BarPop.qml) ----------
    readonly property var wx: BarSvc.wx
    // every 30 minutes, as before; the process itself is shared (BarSvc.qml) and refuses to run twice
    Timer { interval: 1800000; running: (bar.on || bar.ghostOnly) && (bar.hasMod("weather") || isl.panelKind === "weather" || barPop.open); repeat: true; triggeredOnStart: true; onTriggered: BarSvc.refreshWx() }
    // one rice-stats for the whole shell (Stats.qml)
    readonly property var st: Stats.st
    StatsHold { on: bar.on && bar.visible && bar.shownBar && !Look.locked && bar.hasMod("sysmon") }
    // a side bar (VBar.qml) opens these cards too: "TIME KIND [X [TAB]]" in ~/.cache/rice/barpop-open
    Trigger {
        name: bar.extra ? "" : "barpop-open"
        onFired: function(o) {
            const p = o.trim().split(" "), kind = p[1] || "calendar"
            if (!bar.takesCards) { bar.askCard(kind, p[3] !== undefined ? parseFloat(p[3]) : -1); return }
            if (p[3] !== undefined) barPop.setTab(kind, parseInt(p[3]) || 0)
            bar.toggleBarPop(kind, p[2] !== undefined ? parseFloat(p[2]) : 200, barPop.fromW)
        }
    }
    property var popNext: null
    readonly property bool cardSwitchBlocked: popNext !== null && (
        (popNext.target !== barPop && (barPop.open || barPop.t > 0))
        || (popNext.target !== isl && isl.cardShown)
        || (popNext.target !== gamePanel && gamePanelActive))
    onCardSwitchBlockedChanged: if (!cardSwitchBlocked) Qt.callLater(bar.finishCardSwitch)
    function finishCardSwitch() {
        if (!popNext || cardSwitchBlocked) return
        const next = popNext
        popNext = null
        next.start()
    }
    function switchCard(target, key, start) {
        if (popNext && popNext.target === target && popNext.key === key) { popNext = null; return }
        popNext = { target, key, start }
        if (target !== barPop) barPop.close()
        if (target !== isl) { isl.closeCards(); isl.note = null }
        if (target !== gamePanel && gamePanelActive && gamePanel.pre) gamePanel.hide()
        finishCardSwitch()
    }
    function toggleTray(item, x, first) {
        switchCard(barPop, item, function() {
            if (!item) return
            barPop.fromW = bar.traySize
            barPop.toggle("tray", x, item, first)
        })
    }
    function toggleBarPop(kind, x, fromW) {
        switchCard(barPop, kind, function() {
            barPop.fromW = fromW
            barPop.toggle(kind, x)
        })
    }
    function popAt(it, k) {
        const x = it.mapToItem(body, it.width / 2, 0).x, w = it === isl ? it.width : it.width + 16
        if (it === isl && joinSpan > 0) switchCard(isl, k, function() { isl.togglePanel(k) })
        else toggleBarPop(k, x, w)
    }
    // ---------- V9.1.7: the part of the bar a card comes out of ----------
    readonly property color skin: flow || card || notch ? flowFill : bg
    readonly property bool cardGrows: notch
    readonly property real joinSpan: sty === "dynamic" || sty === "islands" ? 0.22 : 0
    // Use the surface that actually draws behind the island: a notch, a shared zone, or the island's own pill.
    readonly property var islHost: notch ? (hostAt(isl.cx) || whole)
        : (roots || isl.ghost ? whole : (isl.flatRest && isl.zone && isl.zone.any ? isl.zone : isl))
    function pourHostFor(x) { return x === isl ? islHost : (x === islHost ? islHost : hostAt(x)) }
    function pourFromOf(h) {
        if (h === isl || h === islHost) return isl.partMid < 0 ? isl.x + isl.width / 2 : isl.partMid
        return h ? h.hx + h.hw / 2 : NaN
    }
    property var slots: []                       // the modules
    QtObject { id: whole; readonly property real hx: 0; readonly property real hw: body.width; readonly property real hr: bar.card ? 18 * Look.rk : 0 }
    readonly property var pourHost: !roots ? null : (notch ? nc : whole)
    readonly property var gameHost: takesCards && shownBar ? (hasIsland ? islHost : pourHost) : null
    function hostAt(x) {
        if (vertical || !on) return null
        if (flow || card) return whole
        const l = []
        if (notch) { for (const n of [nl, nc, nr]) if (n.there) l.push(n) }
        else if (split) { for (const p of pills) if (p && p.any) l.push(p); if (isl.width > 0 && !isl.ghost) l.push(isl) }
        else for (const z of [zl, zc, zr]) if (z.any) l.push(z.onlyIsland ? isl : z)
        let best = null, d = 1e9
        for (const h of l) { const e = x < h.hx ? h.hx - x : Math.max(0, x - h.hx - h.hw); if (e < d) { d = e; best = h } }
        return best
    }
    // A card uses the same fill as the surface its Joint attaches to.
    function fillOf(h) { return h && h.pillFill !== undefined ? h.pillFill : skin }
    // how round a host may still be at the side its card comes out of (right: its right corner)
    function open1(c, h, right, r) {
        if (!c || c.host !== h || c.k <= 0) return r
        return Math.min(r, right ? c.outR : c.outL)
    }
    function outOf(h, right) {
        let r = h.hr
        for (const joint of [pourer, isl.joint, barPop.joint])
            r = open1(joint, h, right, r)
        return r
    }
    function heldBy(h) { let k = 0; for (const c of [pourer, isl.joint, barPop.joint]) if (c && c.host === h) k = Math.max(k, c.k); return k }
    readonly property real lightInset: 5
    readonly property var lightCovers: {
        const covers = []
        for (const joint of [isl.joint, barPop.joint, pourer ? pourer.joint : null]) {
            if (!joint || !joint.visible || joint.width <= 0 || joint.height <= 0.01) continue
            const y = joint.down ? barH : -joint.height
            const path = joint.paintPath
            if (joint.merged) {
                const left = Math.min(0, joint.hl), right = Math.max(joint.width, joint.hr)
                covers.push({ x: joint.at, y, path, rect: Qt.rect(joint.at + left, y, right - left, joint.height) })
                // The wire starts inside the bar. Mask the joint above the panel, leaving the rest of the host alone.
                const seam = joint.down ? barH - lightInset : 0
                covers.push({ x: joint.at, y, path, rect: Qt.rect(joint.at, seam, joint.width, lightInset) })
            } else {
                const margin = Math.max(20, joint.el, joint.er, joint.neck)
                const seam = joint.down ? -lightInset : joint.height
                const left = joint.tl, right = joint.width - joint.tr
                const lip = right > left ? `M${left},${seam} H${right} v${lightInset} H${left} Z` : ""
                covers.push({ x: joint.at, y, path: path + lip,
                    rect: Qt.rect(joint.at - margin, y - margin, joint.width + 2 * margin, joint.height + 2 * margin) })
            }
        }
        if (pourer && !pourer.joint && pourer.height > 0.01) {
            const x = pourer.at, y = atBottom ? -pourer.height : barH
            covers.push({ x, y, path: barPop.joint.skinPath(pourer.skin),
                rect: Qt.rect(x - 22, y, pourer.width + 44, pourer.height) })
        }
        return covers
    }
    // Geometry is in the body's coordinates. Sample the painted skin rather than the
    // input region, which deliberately stays at the menu's full size during its animation.
    function addShadowCuts(cuts, joint, x, y) {
        if (!joint || joint.height <= 0.01) return
        if (joint.merged) {
            const left = Math.min(0, joint.hl)
            const top = joint.down ? -joint.hostHeight : 0
            cuts.push({ x: x + left, y: y + top,
                w: Math.max(joint.width, joint.hr) - left, h: joint.height + joint.hostHeight,
                path: joint.mergedPath, dx: -left, dy: -top })
            return
        }
        for (const piece of joint.skin) {
            if (!piece.visible || piece.width <= 0.01 || piece.height <= 0.01) continue
            const r = { x: x + piece.x, y: y + piece.y, w: piece.width, h: piece.height }
            if (piece.ball !== undefined) r.turn = piece.turn
            else {
                r.tl = piece.topLeftRadius; r.tr = piece.topRightRadius
                r.bl = piece.bottomLeftRadius; r.br = piece.bottomRightRadius
            }
            cuts.push(r)
        }
    }
    readonly property var shadowCuts: {
        const cuts = []
        if (!bar.shadowOn) return cuts
        if (barPop.visible && barPop.hug) addShadowCuts(cuts, barPop.joint, barPop.rect.x, barPop.rect.y)
        if (isl.cardShown) addShadowCuts(cuts, isl.joint, isl.x + isl.cardItem.x, isl.y + isl.cardItem.y)
        if (pourer && pourer.height > 0.01) {
            const y = atBottom ? -pourer.height : barH
            if (pourer.joint) addShadowCuts(cuts, pourer.joint, pourer.at, y)
            else cuts.push({ x: pourer.at, y: y, w: pourer.width, h: pourer.height })
        }
        return cuts
    }
    function shadowCutsAt(x, y, w, h, spread) {
        const cuts = []
        for (const r of shadowCuts) {
            if (x + w + spread <= r.x || r.x + r.w <= x - spread || y + h + spread <= r.y || r.y + r.h <= y - spread) continue
            cuts.push({ x: r.x - x, y: r.y - y, w: r.w, h: r.h, path: r.path, dx: r.dx, dy: r.dy, turn: r.turn, tl: r.tl, tr: r.tr, bl: r.bl, br: r.br })
        }
        return cuts
    }
    // A host drops its outline while it shares an edge with a card.
    readonly property bool joinedVisible: cardOpen || isl.cardShown
    function hostPainted(h) {
        return [barPop ? barPop.joint : null, isl ? isl.joint : null, pourer ? pourer.joint : null]
            .some(joint => joint && joint.merged && joint.host === h)
    }
    function hostJoined(h) {
        return h && ((barPop.host === h && (barPop.open || barPop.t > 0))
            || (islHost === h && isl.cardShown) || (pourer && pourer.host === h))
    }
    // and how far a notch opens for it
    function wide1(c, h, right, v) {
        if (!c || c.host !== h || c.height <= 0.5) return v
        const k = c.open === undefined ? c.reach : c.open
        return right ? Math.max(v, h.hx + h.hw + (c.at + c.width - h.hx - h.hw) * k) : Math.min(v, h.hx - (h.hx - c.at) * k)
    }
    function wideOf(h, right) { const v = right ? h.hx + h.hw : h.hx; return wide1(pourer, h, right, wide1(isl.joint, h, right, wide1(barPop.joint, h, right, v))) }
    // the module that shows this kind of card (a key opens it there too)
    readonly property var modOf: ({ wifi: "network", sound: "volume", bluetooth: "bluetooth", battery: "battery", power: "power", weather: "weather", system: "sysmon", music: "music", calendar: "island", quick: "quick" })
    function slotOf(k) { for (const s of slots) if (s && s.visible && s.shown && s.mod === modOf[k]) return s; return null }
    // a bar on the side, or none: the card opens in a window of its own (shell.qml, BarMenus.qml)
    signal askCard(string kind, real y)
    function openCard(k) { if (!takesCards) askCard(k, -1); else if (k === "calendar" && hasIsland) popAt(isl, k); else popKind(k, body.width / 2) }
    // V8.20: the same cards from a key or a script (rice-volume menu, rice-wifi ...; shell.qml): x on the screen, 0 = by the right end
    readonly property bool takesCards: on && !vertical
    function popKind(k, x) {
        const s = slotOf(k)
        if (s) { popAt(s, k); return }
        toggleBarPop(k, isNaN(x) || x <= 0 ? body.width - 200 : x - gap, 40)
    }
    readonly property var holes: [hitBar, hitPop, gameCard ? hitGame : hitIsl, hitRec, hitControlShelf]

    Component { id: mWeather
        Item { property bool shown: true; width: wr.implicitWidth + 4; height: bar.barH
            Row { id: wr; anchors.centerIn: parent; spacing: 5
                WxIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; cond: bar.wx ? bar.wx.cond : ""; color: bar.goo ? gp.primary : bar.fg
                    night: { const h = bar.now.getHours(); return h < 6 || h >= 19 } }
                Text { anchors.verticalCenter: parent.verticalCenter; text: bar.wx ? bar.wx.temp + "°" : "--"; color: bar.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
            }
            MouseArea { id: wm2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); bar.popAt(parent, "weather") } }
            HoverLine { on: wm2.containsMouse && !bar.cardOpen; color: bar.fg }
        }
    }
    Component { id: mSysmon
        Item { property bool shown: true; width: sr.implicitWidth + 4; height: bar.barH
            Row { id: sr; anchors.centerIn: parent; spacing: 6
                Repeater {
                    // a fixed model: the rings stay and only their value moves (a model built from the numbers made
                    // all three again at every reading, so they blinked out every few seconds)
                    model: [["memory", 0xF035B, "cpu"], ["memory_alt", 0xF061A, "ram"], ["hard_drive", 0xF02CA, "disk"]]
                    delegate: Item {
                        width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                        // the use, gliding to each new reading
                        // V8.30: in steps of 2 % and quicker: the ring was drawn by the processor on every frame, half of the time
                        property real use: Math.round(Math.max(0, Math.min(100, bar.st[modelData[2]] || 0)) / 2) / 50
                        Behavior on use { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                        // a ring that fills with the use
                        Canvas {
                            anchors.fill: parent
                            readonly property real v: Math.round(parent.use * 150) / 150
                            readonly property color c: bar.goo ? gp.primary : bar.fg
                            onVChanged: requestPaint(); onCChanged: requestPaint()
                            onPaint: {
                                const g = getContext("2d"); g.reset(); g.lineWidth = 2.4; g.lineCap = "round"
                                g.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.22); g.beginPath(); g.arc(12, 12, 10, 0, Math.PI * 2); g.stroke()
                                if (v > 0.005) { g.strokeStyle = c; g.beginPath(); g.arc(12, 12, 10, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(1, v)); g.stroke() }
                            }
                        }
                        MIcon { anchors.centerIn: parent; size: 11; name: modelData[0]; glyph: String.fromCodePoint(modelData[1]); color: bar.fg }
                    }
                }
            }
            MouseArea { id: sm2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); bar.popAt(parent, "system") } }
            HoverLine { on: sm2.containsMouse && !bar.cardOpen; color: bar.fg }
        }
    }
    // Music: a note and a playback mark; a click opens the music card
    Component { id: mMusic
        Item { property bool shown: true; width: mu.width; height: bar.barH
            Rectangle {
                id: mu
                anchors.centerIn: parent
                readonly property bool playing: bar.player !== null
                // nothing plays: just the note, as narrow as the other icons; a song: a pill with the bars
                // Flow: the song's name runs by in it
                readonly property bool wide: bar.flow && playing && bar.track !== ""
                width: wide ? 190 : (playing ? 46 : 24); height: bar.barH - 12; clip: wide; radius: Look.sq ? 0 : Look.rk * (height / 2)
                Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
                color: playing ? (wide ? (mum.containsMouse ? gp.cardHi : gp.container) : bar.goo ? gp.primary : Look.veil(mum.containsMouse ? 0.16 : 0.08))
                               : (mum.containsMouse ? Look.veil(0.1) : "transparent")
                Behavior on color { ColorAnimation { duration: 200 } }
                scale: mum.pressed ? 0.92 : (mum.containsMouse ? 1.05 : 1)
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                readonly property color ic: wide ? gp.primary : (bar.goo && playing ? gp.inkPrimary : bar.fg)
                Item {
                    visible: mu.wide; x: 34; width: parent.width - 46; height: parent.height; clip: true
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        elide: Text.ElideRight
                        text: bar.track
                        color: gp.inkContainer
                        font.family: Fonts.main
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }
                Row { anchors.verticalCenter: parent.verticalCenter; x: mu.wide ? 10 : (parent.width - width) / 2; spacing: 3
                    MIcon { visible: !mu.wide; anchors.verticalCenter: parent.verticalCenter; size: 16; name: "music_note"; glyph: String.fromCodePoint(0xF075A); color: mu.ic }
                    Row { visible: mu.playing; anchors.verticalCenter: parent.verticalCenter; spacing: 2; height: 12
                        Repeater { model: [7, 12, 9]
                            Rectangle { required property int modelData; width: 3; radius: Look.sq ? 0 : Look.rk * 1.5; anchors.bottom: parent.bottom; color: mu.ic
                                height: modelData } } }
                }
            }
            MouseArea { id: mum; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); bar.popAt(parent, "music") } }
        }
    }
    // Dynamic: the cover, the song, and a button to stop it; nothing plays: nothing is there
    Component { id: mSong
        Item { property bool shown: Player.has; width: sg.width; height: bar.barH
            Row { id: sg; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Item { width: bar.barH - 12; height: width; anchors.verticalCenter: parent.verticalCenter
                    RoundImage { anchors.fill: parent; cornerRadius: Look.sq ? 0 : width / 2; source: Player.art }
                    MIcon { anchors.centerIn: parent; visible: Player.art === ""; size: 16; name: "music_note"; glyph: ""; color: bar.fg } }
                Text { id: st; anchors.verticalCenter: parent.verticalCenter; width: Math.min(190, implicitWidth); elide: Text.ElideRight; text: Player.title + (Player.artist !== "" ? " - " + Player.artist : ""); color: bar.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 32; height: bar.barH - 14; z: 2
                    radius: Look.sq ? 0 : Look.rk * (Player.playing ? 9 : height / 2); color: gp.primary; scale: pm_.pressed ? 0.9 : 1
                    Behavior on radius { NumberAnimation { duration: Look.ms(350); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
                    Behavior on scale { NumberAnimation { duration: 140 } }
                    MIcon { anchors.centerIn: parent; size: 16; name: Player.playing ? "pause" : "play_arrow"; glyph: ""; color: gp.inkPrimary }
                    MouseArea { id: pm_; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); Player.toggle() } } }
            }
            MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); bar.popAt(parent, "music") } }
        }
    }
    Component { id: mPower
        Item { property bool shown: true; width: 22; height: bar.barH
            MIcon { anchors.centerIn: parent; name: "power_settings_new"; glyph: String.fromCodePoint(0xF0425); size: 18; color: pm.containsMouse ? Look.bad : bar.dim
                Behavior on color { ColorAnimation { duration: 150 } } }
            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(m) {
                    Sfx.play("click"); bar.popAt(parent, "power")
                } }
            HoverLine { on: pm.containsMouse && !bar.cardOpen; color: Look.bad }
        }
    }

    // each workspace has its own color: your key color turned around the color wheel
    // the workspace you are on, in the bar and the island: the wallpaper's color (it used to turn a little around the
    // color wheel for every workspace, so each one had its own color)
    function wsTint(id) { return gp.primary }

    // ---------- one side of the bar: a row of modules ----------
    component Zone: Rectangle {
        id: zone
        property var mods: []
        property bool soft: false       // a pill of its own (islands), else no background
        readonly property bool any: row.width > 0
        visible: any
        // Google: the zone with the clock gets a tinted pill of its own
        readonly property bool tint: bar.goo && mods.length === 1 && mods[0] === "clock"
        readonly property bool onlyIsland: mods.length === 1 && mods[0] === "island"
        readonly property bool parts: bar.split && !onlyIsland
        // the groups, in the order of the modules: [first, last]
        readonly property var bits: {
            const l = []
            if (parts) for (let i = 0; i < mods.length; i++) {
                const g = bar.kin[mods[i]] || "q"
                if (l.length && l[l.length - 1].g === g) l[l.length - 1].b = i; else l.push({ g: g, a: i, b: i })
            }
            return l.filter(function(b) { return b.g !== "i" })
        }
        readonly property color pillFill: tint ? Qt.alpha(gp.container, bar.alpha) : bar.bg
        // the gap between modules lives inside each module, so a module that comes or goes slides the others
        readonly property real sp: bar.goo ? 2 : 14
        // a card comes out of it (hostAt)
        readonly property real hx: x
        readonly property real hw: width
        readonly property real hr: Look.sq ? 0 : Look.rk * height / 2
        readonly property real oL: soft ? bar.outOf(zone, false) : radius
        readonly property real oR: soft ? bar.outOf(zone, true) : radius
        topLeftRadius: bar.atBottom ? oL : radius; topRightRadius: bar.atBottom ? oR : radius
        bottomLeftRadius: bar.atBottom ? radius : oL; bottomRightRadius: bar.atBottom ? radius : oR
        width: Math.max(0, row.width - sp) + (soft && any && !onlyIsland ? (bar.goo ? 12 : 28) : 0)
        height: bar.barH
        radius: Look.sq ? 0 : Look.rk * (height / 2)
        readonly property bool blurThrough: bar.hostPainted(zone)
        color: soft && !onlyIsland && !parts && !blurThrough ? pillFill : "transparent"
        Fog { under: zone; r: zone.radius; on: zone.soft && !zone.onlyIsland && !zone.parts && !zone.blurThrough }
        Skin { r: zone.radius; k: zone.soft && !zone.onlyIsland && !zone.parts ? 1 : 0; edge: !bar.hostJoined(zone) }
        Frame { visible: Look.sq && Look.frameIn > 0 && zone.soft && !zone.onlyIsland && !zone.parts && !bar.hostJoined(zone) }      // V4.98 Minimal mode
        Repeater {
            model: zone.bits
            delegate: Rectangle {
                id: pill
                required property var modelData
                readonly property var mine: bar.slots.filter(function(s) { return s && s.home === zone && s.nth >= modelData.a && s.nth <= modelData.b && s.k > 0.01 })
                readonly property bool any: mine.length > 0
                readonly property bool onlyIsland: false
                readonly property real x0: { let v = 1e6; for (const s of mine) v = Math.min(v, s.x + s.lead * s.k); return any ? v + row.x - 6 : 0 }
                readonly property real x1: { let v = 0; for (const s of mine) v = Math.max(v, s.x + s.width); return any ? v + row.x + 6 - zone.sp : 0 }
                // (as a host for the cards: see hostAt)
                readonly property real hx: zone.x + x0
                readonly property real hw: Math.max(0, x1 - x0)
                readonly property real hr: Look.sq ? 0 : Look.rk * height / 2
                readonly property color pillFill: bar.bg
                readonly property bool through: bar.hostPainted(pill)
                readonly property real oL: bar.outOf(pill, false)
                readonly property real oR: bar.outOf(pill, true)
                Component.onCompleted: bar.pills = bar.pills.concat([pill])
                Component.onDestruction: if (bar) bar.pills = bar.pills.filter(function(p) { return p && p !== pill })
                visible: any && zone.soft
                x: x0; width: Math.max(hw, 0); height: bar.barH
                radius: Look.sq ? 0 : Look.rk * height / 2
                topLeftRadius: bar.atBottom ? oL : radius; topRightRadius: bar.atBottom ? oR : radius
                bottomLeftRadius: bar.atBottom ? radius : oL; bottomRightRadius: bar.atBottom ? radius : oR
                color: through ? "transparent" : pillFill
                Fog { under: pill; r: pill.radius; on: !pill.through; flatB: !bar.atBottom && pill.oL < 4 && pill.oR < 4; flatT: bar.atBottom && pill.oL < 4 && pill.oR < 4 }
                Skin { r: pill.radius; edge: !bar.hostJoined(pill) }
                Frame { visible: Look.sq && Look.frameIn > 0 && !bar.hostJoined(pill) }
            }
        }
        Row {
            id: row
            x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
            spacing: 0
            Repeater {
                model: zone.mods
                delegate: Item {
                    id: slot
                    readonly property bool shown: ld.status === Loader.Ready && ld.item && ld.item.shown !== false
                    readonly property string mod: modelData
                    readonly property bool isle: modelData === "island"
                    readonly property var home: zone
                    readonly property int nth: index
                    // the first one of a pill keeps away from the pill before it
                    readonly property real lead: zone.parts && index > 0 && bar.kin[zone.mods[index - 1]] !== bar.kin[modelData] ? 20 : 0
                    // where it is in the bar, for a card that comes out of it
                    readonly property real hw: full
                    readonly property real hx: zone.x + row.x + x + lead * k + (width - lead * k - full) / 2
                    readonly property real hr: Look.sq ? 0 : Look.rk * height / 2
                    Component.onCompleted: bar.slots = bar.slots.concat([slot])
                    Component.onDestruction: if (bar) bar.slots = bar.slots.filter(function(s) { return s && s !== slot })
                    // Google: every module has room around it and a soft state layer when you point at it
                    readonly property bool lay: bar.goo && modelData !== "launcher" && modelData !== "island" && !zone.tint
                    // it grows in when it appears (a new module, music that starts) and folds away when it goes
                    property bool born: false
                    Timer { running: true; interval: 40 + index * 45; onTriggered: slot.born = true }
                    property real k: born && shown ? 1 : 0
                    Behavior on k { NumberAnimation { duration: Look.ms(slot.born && slot.shown ? 460 : 260); easing.type: Easing.BezierSpline; easing.bezierCurve: slot.born && slot.shown ? Look.spatial : Look.emph } }
                    readonly property real full: ld.width + (lay ? 16 : (bar.goo ? 4 : 0))
                    visible: k > 0.01
                    width: (full + zone.sp + lead) * k
                    height: bar.barH
                    // a wide module (the window title) is centered in a slot that is still narrow while it grows in
                    // or folds away: it showed over the buttons beside it. Clipped while the slot is not full.
                    clip: k < 0.995
                    opacity: Math.min(1, k * 1.4)
                    scale: 0.6 + 0.4 * k
                    HoverHandler { id: sh; enabled: slot.lay }
                    // V10: its card is open: the round layer becomes a filled, squarer one (Material 3 Expressive: a shape that
                    // changes says what is on), and under the pointer it grows out of the middle
                    readonly property bool lit: lay && barPop.open && Math.abs(barPop.ax - hx - hw / 2) < Math.max(6, hw / 2)
                    Rectangle { visible: slot.lay; anchors.centerIn: parent; anchors.horizontalCenterOffset: slot.lead * slot.k / 2; height: bar.barH - 8
                        width: slot.full - (sh.hovered || slot.lit ? 0 : Math.min(slot.full * 0.35, 18))
                        radius: Look.sq ? 0 : Look.rk * (slot.lit ? Math.min(9, height / 2) : height / 2)
                        color: slot.lit ? gp.primary : bar.fg; opacity: slot.lit ? 0.26 : sh.hovered ? 0.1 : 0
                        Behavior on width { NumberAnimation { duration: Look.ms(350); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } }
                        Behavior on radius { NumberAnimation { duration: Look.ms(400); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
                        Behavior on color { ColorAnimation { duration: Look.ms(200) } }
                        Behavior on opacity { NumberAnimation { duration: Look.ms(200); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects } } }
                    Loader { id: ld; anchors.centerIn: parent; anchors.horizontalCenterOffset: slot.lead * slot.k / 2; sourceComponent: bar.compFor(modelData)
                        scale: slot.lit ? 1.06 : sh.hovered ? 1.1 : 1
                        Behavior on scale { NumberAnimation { duration: Look.ms(350); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } } }
                }
            }
        }
    }

    // ---------- V9.1.7 a notch: a part of the bar that is one piece with the edge of the screen. side: -1 in the left corner,
    // 1 in the right one, 0 between them. It opens for a card that comes out of it ----------
    component Notch: Item {
        id: nt
        property int side: 0
        property bool there: false
        property real hx: 0
        property real hw: 0
        readonly property real hr: Look.sq ? 0 : Look.rk * (bar.sloped || bar.lifted ? Math.min(24, bar.barH / 2) : 20)
        // its slopes: as tall as what its round corners leave free, and longer than that, so the side is one soft S
        readonly property real er: Look.rk * (bar.sloped ? Math.max(12, bar.barH - hr) : 14)
        readonly property real ex: bar.sloped ? er * 1.7 : er
        readonly property real lx: side < 0 ? 0 : bar.wideOf(nt, false)
        readonly property real rx: side > 0 ? body.width : bar.wideOf(nt, true)
        readonly property real oL: side < 0 ? 0 : bar.outOf(nt, false)
        readonly property real oR: side > 0 ? 0 : bar.outOf(nt, true)
        readonly property alias block: nb
        readonly property var skin: [nb, ne1, ne2]
        x: 0; y: 0; width: parent.width; height: bar.barH; opacity: bar.barK
        Rectangle {
            id: nb
            x: nt.lx; width: Math.max(0, nt.rx - nt.lx); height: parent.height; color: bar.flowFill
            topLeftRadius: bar.atBottom ? nt.oL : bar.lifted ? nt.hr : 0; topRightRadius: bar.atBottom ? nt.oR : bar.lifted ? nt.hr : 0
            bottomLeftRadius: bar.atBottom ? (bar.lifted ? nt.hr : 0) : nt.oL; bottomRightRadius: bar.atBottom ? (bar.lifted ? nt.hr : 0) : nt.oR
            Fog { under: nb; r: nt.hr; flatT: !bar.atBottom && !bar.lifted || bar.atBottom && nt.oL < 4; flatB: bar.atBottom && !bar.lifted || !bar.atBottom && nt.oL < 4; flatL: nt.side < 0; flatR: nt.side > 0 }
            Skin { r: bar.lifted ? nt.hr : 0; edge: bar.lifted && !bar.hostJoined(nt) }
            Frame { visible: Look.sq && Look.frameIn > 0 && !bar.hostJoined(nt) }
        }
        Ear { id: ne1; visible: nt.side >= 0 && !bar.lifted && !Look.sq && nb.width > 0; r: nt.er; rx: nt.ex; fill: bar.flowFill; turn: bar.atBottom ? 2 : 1; x: nb.x - rx; y: bar.atBottom ? nt.height - r : 0 }
        Ear { id: ne2; visible: nt.side <= 0 && !bar.lifted && !Look.sq && nb.width > 0; r: nt.er; rx: nt.ex; fill: bar.flowFill; turn: bar.atBottom ? 3 : 0; x: nb.x + nb.width; y: bar.atBottom ? nt.height - r : 0 }
    }

    // ---------- the bar ----------
    Item {
        id: body
        x: bar.gap; y: bar.atBottom ? parent.height - bar.barH - bar.gap : bar.gap
        width: parent.width - 2 * bar.gap
        height: bar.barH
        opacity: (bar.shownBar ? 1 : 0) * (1 - bar.swap)
        Behavior on opacity { enabled: !styAnim.running; NumberAnimation { duration: 240 } }
        transform: [Scale { origin.x: body.width / 2; origin.y: bar.atBottom ? body.height : 0; xScale: 1 - 0.035 * bar.swap; yScale: 1 - 0.2 * bar.swap },
                    Translate { y: (bar.atBottom ? 8 : -8) * bar.swap }, Translate {
            id: barSlide
            y: !bar.on && !bar.ghostOnly ? (bar.atBottom ? 12 : -12) : (bar.shownBar ? 0 : (bar.atBottom ? 1 : -1) * (bar.barH + bar.gap * 2 + 4))
            Behavior on y { NumberAnimation { duration: 360; easing.type: bar.shownBar ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.8 } }
        }]


        // a soft shadow round the parts that float. Only round them: it was filled, so every pill had a darker one inside (V9.1.7)
        Repeater {
            model: bar.shadowOn ? (bar.card || bar.flow ? [body] : (bar.split ? bar.pills : body.soft ? [zl, zc, zr] : [])) : []
            delegate: Shadow {
                required property var modelData
                on: modelData.visible !== false && modelData.width > 0 && modelData.onlyIsland !== true && bar.barK > 0.01
                outline: true
                opacity: bar.barK
                x: modelData === body ? 0 : bar.split ? modelData.hx : modelData.x; width: modelData.width; height: bar.barH
                radius: bar.card ? 18 * Look.rk : bar.flow ? bar.flowR : bar.barH / 2 * Look.rk
                offsetY: 0
                glass: modelData === body ? bodyBg : modelData
                cutouts: bar.shadowCutsAt(x, y, width, height, extent)
            }
        }

        Item { id: joinedGlass; anchors.fill: parent }

        // flow / floating: one background behind everything
        Rectangle {
            id: bodyBg
            Frame { visible: Look.sq && Look.frameIn > 0 && !bar.hostJoined(whole) }
            anchors.fill: parent
            visible: (bar.flow || bar.card) && bar.barK > 0.01
            opacity: bar.barK
            radius: bar.card && !Look.sq ? 18 * Look.rk : 0
            readonly property real oL: bar.card && !Look.sq ? bar.outOf(whole, false) : 0
            readonly property real oR: bar.card && !Look.sq ? bar.outOf(whole, true) : 0
            topLeftRadius: bar.atBottom ? oL : radius; topRightRadius: bar.atBottom ? oR : radius
            bottomLeftRadius: bar.atBottom ? radius : oL; bottomRightRadius: bar.atBottom ? radius : oR
            color: bar.flowFill
            Fog { under: bodyBg; r: bodyBg.radius }
            Skin { r: bodyBg.radius; edge: bar.card && !bar.hostJoined(whole) }
        }

        // flow: the screen looks rounded under the bar
        Ear { id: footL; opacity: bar.barK; r: bar.flowR; fill: bar.flowFill; turn: bar.atBottom ? 3 : 0; visible: (bar.flow || (nl.visible && bar.notchSides && !bar.drops)) && !Look.sq && bar.barK > 0.01 && barPop.nearL < 0.6; x: 0; y: bar.atBottom ? -r : bar.barH }
        Ear { id: footR; opacity: bar.barK; r: bar.flowR; fill: bar.flowFill; turn: bar.atBottom ? 2 : 1; visible: (bar.flow || (nr.visible && bar.notchSides && !bar.drops)) && !Look.sq && bar.barK > 0.01 && barPop.nearR < 0.6; x: body.width - r; y: bar.atBottom ? -r : bar.barH }

        readonly property bool soft: bar.sty === "islands" || bar.sty === "dynamic"
        readonly property real edge: bar.drops ? 72 : bar.roots ? 10 : 0
        // notch: every zone sits inside one notch in the middle of the edge
        readonly property real ngap: 22
        readonly property real nW: !bar.notchAll ? (zc.any ? zc.width : 0)
            : (zl.any ? zl.width : 0) + (zc.any ? zc.width : 0) + (zr.any ? zr.width : 0)
              + ngap * Math.max(0, (zl.any ? 1 : 0) + (zc.any ? 1 : 0) + (zr.any ? 1 : 0) - 1)
        // with the island in the notch, the island sits exactly in the middle of the screen and the notch
        // reaches as far to both sides (the shorter side gets a little more room)
        readonly property string islZone: !bar.notch || !bar.islSlot ? ""
            : ((bar.lay.left || []).indexOf("island") >= 0 ? "left" : ((bar.lay.center || []).indexOf("island") >= 0 ? "center"
            : ((bar.lay.right || []).indexOf("island") >= 0 ? "right" : "")))
        readonly property real islRel: islZone === "" || (bar.notchSides && islZone !== "center") ? -1
            : bar.notchSides ? bar.islSlot.inZone + bar.islSlot.width / 2
            : (islZone === "left" ? 0 : (islZone === "center" ? (zl.any ? zl.width + ngap : 0) : nW - zr.width)) + bar.islSlot.inZone + bar.islSlot.width / 2
        // (one island for everything is as wide as what is on it: with the time held in the middle it had an empty end)
        readonly property bool islMid: islRel >= 0 && !bar.notchAll
        readonly property real nX: islMid ? Math.round(width / 2 - islRel) : Math.round((width - nW) / 2)
        readonly property real nHalf: islMid ? Math.max(islRel, nW - islRel) : nW / 2

        // ---------- the notches ----------
        Notch { id: nl; side: bar.drops ? 0 : -1; there: bar.notchSides && zl.any; visible: there && bar.barK > 0.01; hx: bar.drops ? zl.x - 14 : 0; hw: zl.x + zl.width + 16 - hx }
        Notch { id: nr; side: bar.drops ? 0 : 1; there: bar.notchSides && zr.any; visible: there && bar.barK > 0.01; hx: zr.x - 16; hw: bar.drops ? zr.width + 30 : body.width - hx }
        // (with nothing in the middle it is still there for the launcher)
        Notch { id: nc; readonly property real pad: body.nW > 0 ? 18 : 0; there: bar.notch && body.nW > 0; visible: bar.notch && (there || rx - lx > 1) && bar.barK > 0.01
            hx: Math.round(body.width / 2 - body.nHalf) - pad; hw: 2 * (body.width / 2 - hx) }

        Zone { id: zl; mods: bar.lay.left || []; soft: body.soft; opacity: bar.barK; visible: any && bar.barK > 0.01
            x: bar.notchAll ? body.nX : body.edge }
        Zone { id: zc; mods: bar.lay.center || []; soft: body.soft; opacity: bar.barK; visible: any && bar.barK > 0.01
            x: Math.round(bar.notch ? body.nX + (bar.notchAll && zl.any ? zl.width + body.ngap : 0) : (body.width - width) / 2) }
        Zone { id: zr; mods: bar.lay.right || []; soft: body.soft; opacity: bar.barK; visible: any && bar.barK > 0.01
            x: bar.notchAll ? body.nX + body.nW - width : body.width - width - body.edge }

        // ---------- dynamic: the island in the middle ----------
        DynIsland {
            id: isl
            // without the island module only its cards show (the clock, SUPER + ALT + D, notifications stay pop-ups)
            visible: bar.on || bar.ghostOnly
            ghost: !bar.on || !(bar.hasIsland && bar.islSlot !== null)
            readonly property real hx: x
            readonly property real hw: width
            readonly property real hr: Look.sq ? 0 : Look.rk * height / 2
            onPinnedChanged: if (pinned) barPop.close()
            bar: bar
            pal: gp
            nf: bar.nf
            areaW: body.width
            fill: bar.fillOf(bar.islHost)
            // at rest it only casts a shadow when it stands alone (not inside the notch or a pill with modules)
            // V7.0 (issue #43): a bar that is one background (Island, Flat, Frame, Floating) holds the island like the
            // notch does: no darker pill of its own, which stood as tall as the bar and over its outline
            flatRest: bar.roots || !bar.islAlone
            readonly property real cx: bar.islSlot ? bar.islSlot.bx + bar.islSlot.width / 2 : body.width / 2
            x: Math.round(Math.max(0, Math.min(body.width - width, cx - width / 2)))
            y: bar.atBottom ? bar.barH - height : 0
            // V6.01: the part of the bar it sits in (its zone, or the zone with the island in the Edge style)
            readonly property Item part: !bar.islSlot ? null
                : ((bar.lay.left || []).indexOf("island") >= 0 ? zl : ((bar.lay.center || []).indexOf("island") >= 0 ? zc
                : ((bar.lay.right || []).indexOf("island") >= 0 ? zr : null)))
            partMid: bar.split && part && !ghost ? Math.round(cx) : part && part.any && !ghost ? (bar.notchAll ? Math.round(cx) : bar.notch && part === zc ? body.width / 2 : Math.round(part.x + part.width / 2)) : -1
        }

        // ---------- Christmas (Fest.qml): lights under the bar, or under each part of it, and snow on top of the parts that float ----------
        Loader {
            active: Fest.lights !== "" && bar.on
            visible: bar.shownBar && bar.barK > 0.01
            anchors.fill: parent; opacity: bar.barK
            sourceComponent: Item {
                Repeater {
                    model: bar.flow || bar.card ? [body] : bar.notch ? [nl.block, nc.block, nr.block] : [zl, zc.onlyIsland ? isl : zc, zr]
                    delegate: FairyLights {
                        id: strip
                        required property var modelData
                        readonly property bool whole: modelData === body
                        readonly property real pad: bar.roots ? 14 : bar.barH / 2 - 4
                        cuts: bar.lightCovers.filter(c => c.path
                            && c.rect.x < x + width && c.rect.x + c.rect.width > x
                            && c.rect.y < y + height && c.rect.y + c.rect.height > y)
                        visible: modelData.visible && modelData.width > 70
                        up: bar.atBottom
                        x: (whole ? 0 : modelData.x) + pad
                        width: Math.max(1, modelData.width - 2 * pad)
                        y: bar.atBottom ? bar.lightInset - height : bar.barH - bar.lightInset
                    }
                }
            }
        }
        Loader {
            active: Fest.caps && bar.on && !bar.flow && !bar.notch && !Look.sq && !(bar.atBottom && Fest.lights !== "")
            anchors.fill: parent; opacity: bar.barK
            sourceComponent: Item {
                Repeater {
                    model: bar.card ? [body] : [zl, zc, zr].map(zone => zone.onlyIsland ? isl : zone)
                    delegate: SnowCap { required property var modelData; size: 0.72; r: bar.card ? 18 : bar.barH / 2
                        opacity: modelData.visible ? 1 : 0
                        ridge: modelData === body ? 0 : modelData.y + (modelData === isl ? isl.snowTop : 0)
                        x: modelData === body ? 0 : modelData.x; width: modelData.width }
                }
            }
        }

        // ---------- the cards of the bar modules ----------
        BarPop {
            id: barPop
            parent: bar.cardRoot
            pal: cp; keys: bar.cardKeys; controlPage: bar.controlCenter
            down: !bar.atBottom
            areaW: body.width
            wx: bar.wx
            st: bar.st
            sink: bar.sink
            barH: bar.barH
            // the card is the same glass as the bar it pours out of (flowFill: the bar's alpha, not the other surface
            // alpha of the panels; two alphas of one color looked like two colors where they met)
            ownerBar: bar
            hug: bar.on && !bar.vertical; hugFill: bar.fillOf(host); edge: hugFill
            grows: bar.notch; wall: bar.flow || (bar.notch && !bar.lifted && !bar.drops)
            joinSpan: bar.joinSpan
            hostOf: function(x) { return bar.pourHostFor(x) }
            y: down ? bar.barH : -height
            z: 41
        }

        // ---------- the recording island: hangs under the bar while the screen is recorded ----------
        Item {
            id: recIsland
            readonly property bool on: bar.recOn && !bar.hasIsland
            width: recRow.width + 40
            height: 46
            x: body.width - width - body.edge
            y: bar.atBottom ? -height - 6 : bar.barH + 6
            opacity: on ? 1 : 0
            scale: on ? 1 : 0.85
            visible: opacity > 0.01
            transformOrigin: bar.atBottom ? Item.Bottom : Item.Top
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (height / 2); color: bar.skin }
            Row {
                id: recRow
                anchors.centerIn: parent
                spacing: 16
                // the red dot breathes while it records
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14; height: 14; radius: Look.sq ? 0 : Look.rk * (7); color: "#ff4d4d"
                    SequentialAnimation on opacity { running: recIsland.on; loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
                }
                Text { anchors.verticalCenter: parent.verticalCenter; text: bar.recTime; color: bar.fg
                    font.family: Fonts.numbers; font.pixelSize: 17; font.weight: Font.Medium }
                Item { width: 2; height: 1 }
                Item {
                    width: 26; height: 26; anchors.verticalCenter: parent.verticalCenter
                    MIcon { anchors.centerIn: parent; size: 19; name: bar.micMuted ? "mic_off" : "mic"
                        glyph: String.fromCodePoint(bar.micMuted ? 0xF036D : 0xF036C); color: bar.micMuted ? Look.bad : bar.fg }
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                        onClicked: { bar.run("\"$HOME/.local/bin/rice-volume\" mic"); BarSvc.micMuted = !BarSvc.micMuted } }
                }
                Item {
                    width: 26; height: 26; anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.centerIn: parent; width: 15; height: 15; radius: Look.sq ? 0 : Look.rk * (4); color: "transparent"; border.width: 2; border.color: Look.bad }
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                        onClicked: { BarSvc.recOn = false; bar.run("\"$HOME/.local/bin/rice-hotcorner\" record stop") } }
                }
            }
        }
    }
}
