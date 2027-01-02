import Quickshell
import QtQuick

// Blur behind parts of a window on niri (26.04 and newer): the window asks niri to blur exactly behind `items`, through
// Quickshell's BackgroundEffect (ext-background-effect, Quickshell 0.3 and newer). Put it straight into the window.
// DriftWM knows the same words, but it makes a picture of everything behind the whole window for it, not only behind the part you
// name: for a bar that is the top half of the screen, again at every step of the canvas. There the panels are solid. Hyprland blurs the shell's layers with its own rules, so this does nothing there; an older Quickshell has no
// BackgroundEffect: then there is simply no blur, nothing breaks.
//   NiriBlur { win: myWindow; items: [card] }
//
// V9.2.9: the blur is there from the first moment a part can be seen, and it moves with it: every frame it is where the part
// is drawn (its scale and its way in included). Before, it waited until everything had settled, so each panel opened grey and
// turned to glass half a second later. The corners are cut to the pixel; they were six steps, which looked jagged.
//   - a Rectangle: its own corners (each one of the four); anything else: `radii[i]`, or `radius`
//   - an Ear (the soft inward corners by the bar): that shape
//   - an item with a `skin` (a list of items): those instead of it
// Something that is (nearly) invisible gets no blur. `on` is only for what you do not want blurred at all.
Item {
    id: nb
    property var win: null
    property var items: []
    property real radius: 0
    property var radii: []
    property bool on: true
    property bool fixed: false                 // keep the items' box (the blur does not scale or slide with them)
    readonly property bool here: Wm.niri
    readonly property bool want: here && on && !Look.flat && win !== null && !!items && items.length > 0
    x: 0; y: 0; width: 0; height: 0
    enabled: false

    property var real: null
    property int used: 0
    property string last: ""

    readonly property var parts: {
        const l = []
        const it = items || []
        for (let i = 0; i < it.length; i++) {
            if (!it[i]) continue
            const r = radii && radii.length > i ? radii[i] : radius
            if (it[i].skin !== undefined) { for (const s of it[i].skin) if (s) l.push([s, r]) }
            else l.push([it[i], r])
        }
        return l
    }

    // looks at every part once: is it seen, how big is it drawn. True when something is not where it was
    function look() {
        if (!real) return false
        const n = want ? Math.min(24, parts.length) : 0
        if (n > 0) real.grow(n)
        let now = ""
        for (let i = 0; i < Math.max(n, used); i++) {
            const it = i < n ? parts[i][0] : null
            let k = 0, a = 1
            if (it && it.visible && it.width > 0.5 && it.height > 0.5) {
                k = 1
                for (let p = it; p; p = p.parent) { if (p !== it || it.blurRadius === undefined) a *= p.opacity; if (!fixed) k *= p.scale }
                if (a < 0.05 || (it.color !== undefined && it.color.a < 0.04 && it.blurThrough !== true)) k = 0
            }
            if (k <= 0) { real.put(i, null, null, 0, 0, 0, 0); now += "-"; continue }
            if (it.ball !== undefined) real.put(i, it, it.ball, 0, 0, 0, 0)
            else if (it.topLeftRadius !== undefined && !Look.sq) {
                const m = Math.min(it.width, it.height) / 2
                const c = function(v) { return Math.round(Math.max(0, Math.min(m * 2, v)) * k) }
                const corners = [c(it.topLeftRadius), c(it.topRightRadius), c(it.bottomLeftRadius), c(it.bottomRightRadius)]
                real.put(i, it, null, ...corners)
                now += corners.join(",") + ":"
            } else {
                const r = Look.sq ? 0 : Math.round(Math.min(it.width / 2, it.height / 2, parts[i][1]) * k * Look.rk)
                real.put(i, it, null, r, r, r, r)
            }
            const p0 = it.mapToItem(null, 0, 0), p1 = it.mapToItem(null, it.width, it.height)
            now += p0.x.toFixed(1) + "," + p0.y.toFixed(1) + "," + p1.x.toFixed(1) + "," + p1.y.toFixed(1) + ";"
        }
        used = n
        if (now === last) return false
        last = now
        real.poke()
        return true
    }
    // Every frame this window draws: did something move? (nothing is drawn while nothing changes, so this costs nothing then)
    readonly property var qwin: nb.Window.window
    Connections {
        target: nb.here && nb.real ? nb.qwin : null
        ignoreUnknownSignals: true
        function onAfterAnimating() { if (nb.look()) nb.chase(12) }
    }
    // While it moves the blur is read again in the very frame that is drawn (one frame late showed as a seam at the edge)
    FrameAnimation {
        id: follow
        property int togo: 0
        running: false
        onTriggered: { if (nb.look()) togo = Math.max(togo, 12); if (--togo <= 0) running = false }
    }
    function chase(n) { if (!real) return; follow.togo = Math.max(follow.togo, n); follow.running = true }
    onPartsChanged: Qt.callLater(look)
    onWantChanged: { if (want && !real) make(); Qt.callLater(look) }

    property bool cannot: false
    function make() {
        if (real || cannot || !here || win === null) return
        const c = Qt.createComponent("NiriBlurReal.qml")
        if (c.status !== Component.Ready) { cannot = true; return }       // this Quickshell cannot blur
        const o = c.createObject(nb, { win: win })
        try { o.tell() } catch (e) { cannot = true; o.destroy(); return }
        real = o
        last = ""
    }
    // a window that was hidden is a new surface for niri when it shows again: it is told again
    Connections {
        target: nb.win
        ignoreUnknownSignals: true
        function onVisibleChanged() { if (nb.win && nb.win.visible && nb.real) { nb.last = ""; nb.look(); nb.chase(20) } }
    }
    Component.onCompleted: { if (want) make(); Qt.callLater(look) }
    Component.onDestruction: if (real) { try { real.clear() } catch (e) { } }
}
