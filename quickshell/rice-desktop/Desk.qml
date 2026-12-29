pragma Singleton
import Quickshell
import QtQuick
import "widget-coverage.js" as Coverage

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
    property var targetRects: []
    property var paintedRects: []
    property var receding: []
    property double motionAt: 0

    onWindowRectsChanged: {
        if (Coverage.sameRects(targetRects, windowRects)) return
        targetRects = windowRects
        receding = Coverage.recedingEdges(paintedRects, windowRects)
        motionAt = Date.now()
        paintedRects = Coverage.sample(receding, 0)
        reveal.running = receding.some(edge => edge.moves)
    }
    FrameAnimation {
        id: reveal
        onTriggered: {
            const elapsed = Date.now() - dk.motionAt
            const progress = elapsed < 0 ? 1 : Math.min(1, elapsed / 32)
            dk.paintedRects = Coverage.sample(dk.receding, progress)
            if (progress === 1) running = false
        }
    }
    // Subtract the union of the windows, keeping the exposed pieces in widget-local coordinates.
    // null means fully exposed, so the widget can draw directly without a mask texture.
    function visibleParts(x, y, w, h, scale) {
        let parts = null
        for (const window of paintedRects) {
            const l = (window[0] - x) / scale, t = (window[1] - y) / scale
            const r = l + window[2] / scale, b = t + window[3] / scale
            if (l >= w || t >= h || r <= 0 || b <= 0) continue
            const next = []
            for (const p of parts || [Qt.rect(0, 0, w, h)]) {
                const px = p.x + p.width, py = p.y + p.height
                const left = Math.max(l, p.x), top = Math.max(t, p.y)
                const right = Math.min(r, px), bottom = Math.min(b, py)
                if (right <= left || bottom <= top) {
                    next.push(p)
                    continue
                }
                if (top > p.y) next.push(Qt.rect(p.x, p.y, p.width, top - p.y))
                if (bottom < py) next.push(Qt.rect(p.x, bottom, p.width, py - bottom))
                if (left > p.x) next.push(Qt.rect(p.x, top, left - p.x, bottom - top))
                if (right < px) next.push(Qt.rect(right, top, px - right, bottom - top))
            }
            parts = next
            if (parts.length === 0) break
        }
        return parts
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
    Timer { id: cool; interval: 2500; onTriggered: dk.warm = false }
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
