pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

// The screen the shell lives on: the bar, the island, the dock, the menus (Settings > System > Monitors > Main
// screen; ~/.config/rice/screens.json "main"), and the screen of the desktop widgets ("widgets", the main one when
// not chosen). With no choice, or when that screen is not plugged in: always the same one (the first by its
// connector name, DP-1 before HDMI-A-1), never "whichever came first" (that changed from boot to boot).
Singleton {
    id: mon
    property string want: ""
    property string wantWidgets: ""
    // Settings > System > Monitors > Bar on every screen (screens.json "bar_all"): a copy of the bar on each other screen
    property bool everywhere: false
    readonly property var others: {
        const o = [], l = Quickshell.screens
        for (let i = 0; i < l.length; i++) if (l[i] !== screen) o.push(l[i])
        return o
    }
    readonly property var screen: pick(Quickshell.screens, want)
    readonly property var widgetScreen: wantWidgets !== "" ? pick(Quickshell.screens, wantWidgets) : screen
    // V8.50: a screen that goes away (a pulled HDMI cable, a dock, a screen that sleeps) takes the shell's windows with it
    // and they never came back, not even when the screen did. Now the shell is built again, in place, on the screen there
    // is; and once more when your main screen returns
    property var home: null
    property var homeW: null
    property bool lost: false
    function has(o) { const l = Quickshell.screens; for (let i = 0; i < l.length; i++) if (l[i] === o) return true; return false }
    // V9.8.2 (#105): the screen you are working on (the one with the focus): the launcher opens there
    function here() {
        const n = Wm.told ? Wm.focusedOutput : (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""), l = Quickshell.screens
        for (let i = 0; i < l.length; i++) if (l[i].name === n) return l[i]
        return screen
    }
    Component.onCompleted: { readConfig(); home = screen; homeW = widgetScreen }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if ((mon.home && !mon.has(mon.home)) || (mon.homeW && !mon.has(mon.homeW)) || !mon.home) mon.lost = true
            if (mon.lost) again.restart()
        }
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
    }
    onScreenChanged: if (screen && !lost && home && has(home)) home = screen
    onWidgetScreenChanged: if (widgetScreen && !lost && homeW && has(homeW)) homeW = widgetScreen
    // (a moment later: a screen often comes and goes a few times while it wakes up)
    Timer { id: again; interval: 900; onTriggered: if (mon.lost && mon.screen && mon.screen.name !== "") { console.info("the screens changed: the shell is built again on " + mon.screen.name); Quickshell.reload(true) } }
    function pick(l, n) {
        if (!l || l.length === 0) return null
        if (n !== "") for (let i = 0; i < l.length; i++) if (l[i].name === n) return l[i]
        let best = l[0]
        for (let i = 1; i < l.length; i++) if (String(l[i].name) < String(best.name)) best = l[i]
        return best
    }
    function readConfig() {
        let config = {}
        try { config = JSON.parse(configFile.text()) || {} } catch (e) {}
        want = config.main || ""
        wantWidgets = config.widgets || ""
        everywhere = config.bar_all === true
    }
    FileView {
        id: configFile
        path: Quickshell.env("HOME") + "/.config/rice/screens.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: mon.readConfig()
        onLoadFailed: { mon.want = ""; mon.wantWidgets = ""; mon.everywhere = false }
    }
}
