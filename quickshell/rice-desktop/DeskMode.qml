pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V10: Desktop mode (Settings > Desktop > Desktop mode): every app opens in a window that you move with the mouse. rice-deskmode
// makes the windows float, says where they are and moves them; DeskWindows.qml draws their title bars; the taskbar is the
// dock with settings of its own (desktop.json "deskbar").
Singleton {
    id: dm
    property var cfg: ({})                                     // desktop.json "deskmode"
    readonly property bool on: cfg.enabled === true
    readonly property bool bars: on && cfg.bars !== false && !Wm.drift
    readonly property int barH: Math.max(26, Math.min(48, cfg.height || 34))
    readonly property int gap: 6                               // between a window and its title bar
    property var wins: []                                      // [id, app, title, screen, x, y, w, h, the one you are in, how it fills the screen, its width and height before], the lowest first
    property var full: []                                      // the screens with a window on the whole screen
    property var rooms: ({})
    property var ids: []                                       // a place for every window that does not change while it lives
    property var at: ({})                                      // id -> the window
    function flip() { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-deskmode", "toggle"]) }
    function say(l) { if (serve.running) serve.write(l + "\n") }
    // the room for windows on a screen: between the bar and the taskbar, with a title bar's height over it
    function room(out, l, t, r, b) {
        const bar = bars ? barH + gap : 0, s = [l, t + bar, r, b, bar].map(Math.round).join(" ")
        if (rooms[out] === s || out === "") return
        const n = Object.assign({}, rooms); n[out] = s; rooms = n
        say("room " + out + " " + s)
    }
    onCfgChanged: if (on) say("sets " + JSON.stringify(cfg))
    // a click on an app of the taskbar
    function task(app) { say("task " + app) }
    function heard(j) {
        const m = {}, l = ids.slice()
        for (const w of j.w) m[w[0]] = w
        for (let i = 0; i < l.length; i++) if (l[i] !== null && !m[l[i]]) l[i] = null
        for (const w of j.w) if (l.indexOf(w[0]) < 0) { const k = l.indexOf(null); if (k >= 0) l[k] = w[0]; else l.push(w[0]) }
        at = m
        if (JSON.stringify(l) !== JSON.stringify(ids)) ids = l
        full = j.full || []
        wins = j.w
    }
    Process {
        id: serve
        running: dm.on && !Wm.drift
        stdinEnabled: true
        command: [Quickshell.env("HOME") + "/.local/bin/rice-deskmode", "serve"]
        stdout: SplitParser { onRead: function(l) { let j; try { j = JSON.parse(l) } catch (e) { return } dm.heard(j) } }
        onStarted: { dm.say("sets " + JSON.stringify(dm.cfg)); for (const o in dm.rooms) dm.say("room " + o + " " + dm.rooms[o]) }
        onExited: { dm.heard({ w: [], full: [] }); if (dm.on) again.restart() }
    }
    Timer { id: again; interval: 1500; onTriggered: if (dm.on && !Wm.drift) serve.running = Qt.binding(function() { return dm.on && !Wm.drift }) }
}
