import Quickshell
import QtQuick

// The bar as the panels in Rust see it (rust-panels.qml): it is in the other program, which writes here what it looks like
// (RustSide.qml), and is told how far the launcher has poured out of it.
Scope {
    id: bf
    property bool known: false
    property bool on: false
    property bool atBottom: false
    property bool vertical: false
    property bool roots: false
    property bool notch: false
    property bool shownBar: false
    property real pourEdge: 0
    property real gap: 0
    property color flowFill: "#141414"
    property bool eco: false
    readonly property var pourHost: null
    property var pourer: null
    Trigger { name: "bar-says"; every: 20000
        onContent: function(t) {
            let j = null
            try { j = JSON.parse(t) } catch (e) { return }
            for (const k of ["on", "atBottom", "vertical", "roots", "notch", "shownBar", "pourEdge", "gap", "flowFill", "eco"]) if (j[k] !== undefined) bf[k] = j[k]
            bf.known = true
        } }
    function say(t) { if (Quickshell.env("RICE_IN_RUST") === "1") Rust.say(t) }
    // where the card is, its size, its corners and the soft corners beside it
    readonly property string words: {
        const p = pourer
        if (!p || !(p.skin.length > 2)) return ""
        const c = p.skin[0], e = p.skin[1]
        return JSON.stringify([p.sx, p.w, p.h, c.topLeftRadius, c.bottomLeftRadius, e.visible ? e.r : 0, e.turn].map(function(v) { return Math.round(v * 100) / 100 }))
    }
    onWordsChanged: say("pour " + words)
}
