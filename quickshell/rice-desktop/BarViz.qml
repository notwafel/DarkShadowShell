import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick

// The visualizer on the bar (Settings > Bar > Modules: Visualizer): a few soft pills in your theme's color that move with the
// music your speakers play (rice-cava), Material 3: flat, round, no glow. It only listens while music plays; quiet, it rests as
// a row of dots. (V9.4.0: one look. The glowing strings, the liquid and the dots are gone.)
// vertical: for a bar on the left or right edge (the pills grow sideways from the middle).
Item {
    id: bv
    property bool active: true
    property bool vertical: false
    property color color: "#F6F5F4"
    property int count: 12
    property real thick: 22              // the room across the bar the pills may use
    readonly property int pw: 4
    readonly property int step: 7
    property var levels: []
    readonly property bool listening: active && visible && !Look.locked
        && !(ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen)
        && Mpris.players.values.some(function(p) { return p.isPlaying })
    implicitWidth: vertical ? thick : count * step - (step - pw)
    implicitHeight: vertical ? count * step - (step - pw) : thick

    property double renderedAt: 0
    onListeningChanged: if (!listening) { levels = []; renderedAt = 0 }
    CavaUser { active: bv.listening }
    Connections {
        target: CavaFeed
        enabled: bv.listening
        function onFrame() {
            const now = Date.now()
            if (now - bv.renderedAt < 55) return
            bv.renderedAt = now
            const p = CavaFeed.bands
            if (p.length < 8) return
            // the 64 bands folded into a few: the low ones count most, the very high ones are left out
            const n = bv.count, use = Math.floor(p.length * 0.75), out = [], was = bv.levels
            const span = Math.max(1, Math.round(bv.thick - bv.pw))
            for (let i = 0; i < n; i++) {
                // V6.10: more room for the low notes, so every pill moves
                const a = Math.floor(use * Math.pow(i / n, 1.5)), b = Math.max(a + 1, Math.floor(use * Math.pow((i + 1) / n, 1.5)))
                let s = 0
                for (let j = a; j < b; j++) s += p[j]
                const v = Math.min(1, s / (b - a) / 100 * 1.25), o = was[i] || 0
                // up at once, down softly
                out.push(Math.round(span * (v >= o ? v : o * 0.55 + v * 0.45)) / span)
            }
            // A pause or two identical pixel snapshots need no repaint.
            if (out.some((v, i) => v !== (was[i] || 0))) bv.levels = out
        }
    }
    Repeater {
        model: bv.count
        delegate: Rectangle {
            required property int index
            readonly property real v: bv.levels[index] !== undefined ? bv.levels[index] : 0
            readonly property real len: bv.pw + Math.max(0, bv.thick - bv.pw) * v
            // (V9.1.2: no animation between two levels: discrete steps are enough at this size, and an animation redrew the
            // whole bar on every frame of the screen, 144 or 240 times a second on a fast one)
            // centred across the bar, so they grow both ways from the middle
            x: bv.vertical ? (bv.thick - len) / 2 : index * bv.step
            y: bv.vertical ? index * bv.step : (bv.thick - len) / 2
            width: bv.vertical ? len : bv.pw
            height: bv.vertical ? bv.pw : len
            radius: Look.sq ? 0 : bv.pw / 2
            color: bv.color
            opacity: bv.levels.length ? 0.7 + 0.3 * v : 0.45
        }
    }
}
