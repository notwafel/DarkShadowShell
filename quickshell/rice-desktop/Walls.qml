pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V9.5.0: what rice-walls keeps about your wallpapers that the desktop needs (~/.config/rice/wallpapers.json): what moves over
// the wallpaper (Sky.qml) and the screens that have a wallpaper of their own.
Singleton {
    id: ws
    readonly property var kinds: ["stars", "rain", "storm", "snow", "petals", "fireflies", "fireworks"]
    property string over: ""                  // "" = nothing: nothing is loaded then
    property real amount: 0.6
    property var own: ({})
    // over everything: not in gaming mode, not in Minimal mode (like the falling snow of Christmas)
    // (the first ten minutes of the year: Moments.qml)
    readonly property string sky: Look.flat ? "" : Moments.show ? "" : Moments.party ? "fireworks" : over
    readonly property real much: Moments.party ? 0.75 : amount
    function of(name) { const p = own[name]; return typeof p === "string" && /\.(png|jpe?g|webp|gif|bmp)$/i.test(p) ? p : "" }
    // V10: each wallpaper small and soft (rice-soft), for the glass where the window manager cannot blur (sway, DriftWM): Fog.qml
    property string current: ""               // the wallpaper of the screens without one of their own (shell.qml)
    property var soft: ({})
    function softOf(name) { return soft[of(name) || current] || "" }
    readonly property var need: {
        if (!Look.fogged) return []
        const l = []
        for (const s of Quickshell.screens) { const p = of(s.name) || current; if (p !== "" && l.indexOf(p) < 0) l.push(p) }
        return l
    }
    Instantiator {
        model: ws.need
        delegate: Process {
            id: sp
            required property var modelData
            running: true
            command: [Quickshell.env("HOME") + "/.local/bin/rice-soft", sp.modelData]
            stdout: StdioCollector { onStreamFinished: { const t = text.trim(); if (t === "") return; const o = Object.assign({}, ws.soft); o[sp.modelData] = t; ws.soft = o } }
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/wallpapers.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let j = {}
            try { j = JSON.parse(text()) || {} } catch (e) { return }
            const o = j.over || {}
            ws.over = ws.kinds.indexOf(o.style) >= 0 ? o.style : ""
            ws.amount = Math.max(0, Math.min(100, isNaN(Number(o.amount)) ? 60 : Number(o.amount))) / 100
            ws.own = j.screens || {}
        }
        onLoadFailed: { ws.over = ""; ws.own = {} }
    }
}
