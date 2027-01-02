import Quickshell
import Quickshell.Hyprland
import QtQuick

// The front of the shell: the bar (on every screen), the bar on a side edge, the island, the dock, the control center, the cards of
// the bar, the notifications, the volume, the launcher, the wallpaper picker and the game panel. They belong together: a card pours
// out of the bar, a notification stands in the island.
Scope {
    id: fr
    // ---------- what it is given ----------
    property var cfg: ({})                                     // desktop.json
    readonly property var iconCfg: cfg.icons ? cfg.icons : ({})
    property bool editing: false
    property var windowRects: []
    property bool windowGeometryReady: false
    signal edit(string sec)                                    // the dock's menu: Edit mode on one of its tabs
    function startEditing(sec) { edit(sec || "") }
    // ---------- what the rest of the shell asks ----------
    readonly property var bar: mainBar
    readonly property var dock: dockObj
    function hideAway() { mainBar.hideAway() }
    function comeBack() { mainBar.comeBack() }
    // V10: Desktop mode: the dock is its taskbar then, with settings of its own; the pinned apps are the same
    Binding { target: DeskMode; property: "cfg"; value: fr.cfg.deskmode ? fr.cfg.deskmode : ({}) }
    readonly property var dockCfg: {
        const d = cfg.dock ? cfg.dock : ({})
        return DeskMode.on && cfg.deskbar ? Object.assign({}, cfg.deskbar, { apps: d.apps || [] }) : d
    }
    Variants {
        model: DeskMode.bars ? Quickshell.screens : []
        DeskWindows { required property var modelData; screen: modelData; host: fr }
    }
    Binding { target: Look; property: "pins"; value: fr.cfg.dock && Array.isArray(fr.cfg.dock.apps) ? fr.cfg.dock.apps : [] }
    Binding { target: Look; property: "iconLook"; value: dockObj ? dockObj.look : "original" }
    Binding { target: Look; property: "iconShape"; value: dockObj ? dockObj.shape : "" }

    // The launcher builds its index on demand and releases it after a short idle period.
    Panels { id: panels; bar: mainBar }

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
        notificationTarget: screen && screen.name === fr.notificationOutput
        onStickyChanged: fr.trackBarCard(mainBar)
        onToggleControl: function(x) { fr.toggleControl(mainBar, x) }
        onAskCard: function(kind, y) { fr.menu(kind, "0 " + (vertical ? 1 : Math.round((Mon.widgetScreen ? Mon.widgetScreen.width : 1920) / 2)) + " " + y) }
    }
    // the bar on the left or right edge (Settings > Bar > Position)
    // V4.96: the side bar only while the bar is on the left or right (and a moment after, for its way out)
    property bool vbAlive: false
    readonly property bool vbWant: mainBar.vertical && mainBar.bc.enabled !== false
    onVbWantChanged: { if (vbWant) { vbOff.stop(); vbAlive = true } else vbOff.restart() }
    Timer { id: vbOff; interval: 2500; onTriggered: fr.vbAlive = false }
    LazyLoader { active: fr.vbAlive; VBar { } }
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
                notificationTarget: screen && screen.name === fr.notificationOutput
                onStickyChanged: fr.trackBarCard(otherBar)
                onToggleControl: function(x) { fr.toggleControl(otherBar, x) }
            }
        }
    }
    Variants {
        model: Quickshell.screens
        DeskCatch { required property var modelData; screen: modelData; bar: fr.cardOwner }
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
    Trigger { name: "wifi-open"; onFired: function(o) { fr.menu("wifi", o) } }
    Trigger { name: "bluetooth-open"; onFired: function(o) { fr.menu("bluetooth", o) } }
    Trigger { name: "volume-open"; onFired: function(o) { fr.menu("sound", o) } }
    Trigger { name: "quick-open"; onFired: function(o) { fr.menu("quick", o) } }
    Trigger { name: "battery-open"; onFired: function(o) { fr.menu("battery", o) } }
    Trigger { name: "power-open"; onFired: function(o) { fr.menu("power", o) } }
    LazyLoader { id: menusL; active: false; BarMenus { bc: mainBar.bc } }
    Timer { id: menusT; interval: 120000; repeat: true; running: menusL.active; onTriggered: if (menusL.item && !menusL.item.visible) menusL.active = false }
    VolumeOsd { islandTakes: mainBar.islandVolume || Vol.look !== "pill" }
    LazyLoader { active: Vol.look === "columns"; VolumeColumns { } }
    LazyPanel { id: gameP; name: "gamebar-open"; keep: 20000; GamePanel { bar: mainBar; gb: fr.cfg.gamebar ? fr.cfg.gamebar : ({}) } }
    Catch { on: gameP.item !== null && gameP.item.pre && !gameP.item.joined; dim: gameP.item && !gameP.item.hug ? 0.28 : 0; hole: gameP.item ? gameP.item.spot : Qt.rect(0, 0, 0, 0); onHit: gameP.item.hide() }
    Notifs { id: notifs; islandTakes: mainBar.islandNotifs && notifs.shellMode && !Wm.fullOn(fr.noteScreen) }      // (under a window on the whole screen nobody would see it)
    readonly property var noteScreen: { const n = notificationOutput; return Quickshell.screens.find(function(s) { return s.name === n }) || mainBar.screen }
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
        onItemChanged: fr.startControlRequest()
        ControlCenter { nf: notifs; shortcutBar: mainBar }
    }
    Catch { on: ccP.item !== null && ccP.item.pre && !ccP.item.attached; dim: ccP.item && ccP.item.edit ? 0.45 : 0; hole: ccP.item ? Qt.rect(ccP.item.sw - ccP.item.implicitWidth, 0, ccP.item.implicitWidth, 9999) : Qt.rect(0, 0, 0, 0); onHit: ccP.item.away() }
    Dock { id: dockObj; windowRects: fr.windowRects; windowGeometryReady: fr.windowGeometryReady; sect: DeskMode.on ? "deskbar" : "dock"; dc: fr.dockCfg; ic: fr.iconCfg; desk: fr; editing: fr.editing }
}
