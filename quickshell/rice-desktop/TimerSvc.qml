pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V10: the timer and the stopwatch of the tools. They run on when the panel is closed; the timer also over a restart of the shell.
Singleton {
    id: ts
    property real endAt: 0                     // ms; 0: none
    property real left: 0                      // while it is paused
    property int total: 20 * 60
    property real now: Date.now()
    readonly property bool runs: endAt > 0
    readonly property bool paused: endAt === 0 && left > 0
    readonly property real rest: runs ? Math.max(0, endAt - now) : left
    // the stopwatch
    property real swFrom: 0
    property real swGone: 0
    property var laps: []
    readonly property bool swRuns: swFrom > 0
    readonly property real sw: swGone + (swRuns ? Math.max(0, now - swFrom) : 0)
    property bool fast: false                  // it is looked at: hundredths
    Timer { interval: ts.fast && ts.swRuns ? 40 : 250; repeat: true; running: ts.runs || (ts.swRuns && ts.fast); onTriggered: { ts.now = Date.now(); if (ts.runs && ts.now >= ts.endAt) ts.ring() } }
    function start(sec) { total = Math.max(1, sec); now = Date.now(); endAt = now + total * 1000; left = 0; save() }
    function pause() { if (!runs) return; left = Math.max(1, endAt - Date.now()); endAt = 0; save() }
    function go() { if (!paused) return; now = Date.now(); endAt = now + left; left = 0; save() }
    function stop() { endAt = 0; left = 0; save() }
    function ring() {
        endAt = 0; left = 0; save()
        const m = Math.floor(total / 60), s = total % 60
        Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "DarkShadowShell Reimagined", "-i", "alarm-symbolic", Tr.t("Time is up"), (m ? m + " min " : "") + (s ? s + " s" : "")])
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-sound", "play", "marimba", "90"])
    }
    function swGo() { now = Date.now(); if (swRuns) { swGone += now - swFrom; swFrom = 0 } else swFrom = now }
    function swReset() { swFrom = 0; swGone = 0; laps = [] }
    function lap() { laps = [sw].concat(laps).slice(0, 50) }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    function clock(ms, up) { const s = up ? Math.ceil(ms / 1000) : Math.floor(ms / 1000), h = Math.floor(s / 3600); return (h ? h + ":" : "") + two(Math.floor(s / 60) % 60) + ":" + two(s % 60) }
    function save() { file.setText(JSON.stringify({ endAt: endAt, left: left, total: total }) + "\n") }
    FileView { id: file; path: Quickshell.env("HOME") + "/.cache/rice/timer.json"; printErrors: false
        onLoaded: { try { const j = JSON.parse(text()); ts.total = j.total || 1200; ts.left = j.left || 0; ts.endAt = j.endAt || 0; ts.now = Date.now() } catch (e) { } } }
}
