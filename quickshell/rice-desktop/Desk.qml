pragma Singleton
import Quickshell
import QtQuick

// V8.60: how the desktop widgets come and go with the windows (shell.qml says when, WidgetWindow.qml draws it).
// One clock for all of them, `t`, in ms: it runs forward while the desktop is empty and back while windows cover it, and
// every widget reads its own place on it. So they are one wave, and turning round half way (a quick look at an empty
// workspace, then back to the browser) goes on from where they are: nothing jumps, blinks or starts again.
Singleton {
    id: dk
    // the desktop is empty: the widgets belong on it
    property bool shown: false
    // the edge the bar is on: they come from there
    property string edge: "top"

    readonly property int each: 520              // one widget's way in
    readonly property int spread: 300            // between the first and the last one
    readonly property int total: each + spread
    readonly property real back: 3.4             // how much faster they leave
    property real t: 0
    readonly property bool still: !fa.running && !lead.running

    // their surfaces stay for a while after they are gone: putting them up again takes the compositor a moment, and
    // it played its own fade on top of this one
    property bool warm: false
    // what moves in them runs on for a moment, so switching to and fro does not stop and start it all
    property bool awake: false

    // V9.1.2: the lock screen: they are gone behind it, and flow in again when you are back
    property bool held: false
    property var windowRects: []
    function overlaps(x, y, w, h) {
        return windowRects.some(r => x < r[0] + r[2] && x + w > r[0] && y < r[1] + r[3] && y + h > r[1])
    }
    function away() { held = true; lead.stop(); fa.running = false; t = 0 }
    function comeBack() { if (!held) return; held = false; if (shown) { warm = true; awake = true; backT.restart() } }
    Timer { id: backT; interval: 260; onTriggered: if (dk.shown && !dk.held) fa.running = true }
    // V9.2.9, niri: a workspace slides in with its wallpaper, so the widgets lie on it from its first moment (they came in
    // a wave after it had stopped, late and by themselves). Going to one with windows they leave once it covers them.
    // A window that opens or closes in front of you still gives the wave
    function turning() { return Wm.told && Date.now() - Wm.turnAt < 300 }
    Timer { id: later; interval: 420; onTriggered: if (!dk.shown && !dk.held) fa.running = dk.t > 0 }
    onShownChanged: {
        if (held) return
        later.stop()
        if (shown) {
            cool.stop(); rest.stop()
            warm = true; awake = true
            if (turning()) { lead.stop(); fa.running = false; t = total; return }
            // from the start: a moment first. Workspaces you only pass through show nothing, and the surfaces are there
            if (t <= 0) lead.restart(); else fa.running = true
        } else {
            lead.stop()
            if (!Wm.told) cool.restart()
            rest.restart()
            if (turning() && t >= total) { later.restart(); return }
            fa.running = t > 0
        }
    }
    Timer { id: lead; interval: 90; onTriggered: fa.running = true }
    Timer { id: rest; interval: 1200; onTriggered: dk.awake = false }
    Timer { id: cool; interval: 15000; onTriggered: dk.warm = false }
    FrameAnimation {
        id: fa
        running: false
        onTriggered: {
            // a frame that took long (the computer is busy opening something) moves it on by one step, not by a leap
            const d = Math.min(0.034, frameTime) * 1000
            const n = dk.shown ? Math.min(dk.total, dk.t + d) : Math.max(0, dk.t - d * dk.back)
            dk.t = n
            if (n === (dk.shown ? dk.total : 0)) running = false
        }
    }
    // the way in: fast, a hair too far, and softly back
    function ease(p) { const q = p - 1, c = 0.75; return p <= 0 ? 0 : (p >= 1 ? 1 : 1 + (c + 1) * q * q * q + c * q * q) }
    function soft(p) { const q = Math.max(0, Math.min(1, p)); return q * q * (3 - 2 * q) }
}
