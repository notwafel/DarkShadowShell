pragma Singleton
import Quickshell
import "Skins.js" as Skins
import QtQuick

// How see-through the desktop widgets are, and what colors they take. shell.qml fills this in from desktop.json and rice-effects.
Singleton {
    id: look
    // blurred wallpaper behind the cards (Settings > Widgets > Blur)
    property bool blur: true
    // V9.7.1: the wallpaper of the widgets' screen (MangoWM: their glass is made from it), and: the window manager blurs
    // wherever a panel draws anything at all (MangoWM), so a soft shadow around it would turn into a blurred edge
    property string wallPath: ""
    property bool blursAll: false
    // how strong the widget cards are, for all widgets (Settings > Widgets > Transparency): 1 solid .. 0.2 see-through
    property real widgetAlpha: 1
    // Edit mode: every widget is drawn inside the editor's own window (EditorWindow.qml) while you edit. Before, each one
    // had a window as big as the screen, and the compositor blended and blurred all of them on every frame
    property Item editHost: null
    // V8.40: the wallpaper, small and soft, for the glass of the widgets in Edit mode (one window: no compositor blurs in it)
    property Item editSoft: null
    property real editSoftK: 1                     // its size : the screen's
    // V8.20 glass (Settings > Appearance > Glass & blur; rice-glass): how solid the menus and panels are that have no slider of
    // their own (the clipboard, the keys, the Task view, the volume pill ...). Without blur they stay nearly solid
    property real glass: 0.76
    property bool wantBlur: true                // Settings > Blur
    readonly property bool glassBlur: wantBlur && (!cannotBlur || fogged)
    property bool cannotBlur: false             // plain sway and DriftWM: the panels are solid there (shell.qml says it)
    // V10: our own glass where it cannot: a soft piece of the wallpaper under every panel, widget and see-through window (Fog.qml)
    readonly property bool fogged: cannotBlur && wantBlur && !flat && !Ease.contrast
    // where a window of the shell stands on its screen (what it holds on to says it)
    function spotOf(w) {
        if (!w || !w.anchors || !w.screen) return Qt.point(0, 0)
        const a = w.anchors, m = w.margins || ({}), s = w.screen
        return Qt.point(a.left ? (m.left || 0) : a.right ? s.width - w.width - (m.right || 0) : (s.width - w.width) / 2,
                        a.top ? (m.top || 0) : a.bottom ? s.height - w.height - (m.bottom || 0) : (s.height - w.height) / 2)
    }
    // how solid something really gets: see-through without blur behind it, the wallpaper stood between the letters (less than half: you want it clear)
    function firm(a) { return cannotBlur && !fogged && a > 0.5 ? Math.max(0.97, a) : a }
    readonly property real panel: Ease.contrast ? 1 : glassBlur ? glass : Math.max(0.97, glass)
    readonly property real tiles: glassBlur && !flat && !Ease.contrast ? (sk && sk.glass ? 0.52 : 0.7) : 1          // the cards that lie on them
    // V9.1.7: this is the lock screen: its widgets may show things and play music, but change no setting
    property bool locked: false
    // V10: the apps pinned to the dock and how their icons look (the widget Apps)
    property var pins: []
    property string iconLook: "original"
    property string iconShape: ""
    // the edge of the screen the bar is on ("" : none), and how much of it it takes (shell.qml): the visualizer can start after it
    property string barEdge: ""
    property real barRoom: 0
    // no blur and no transparency at all (gaming mode, or Minimal mode with solid windows)
    property bool flat: false
    // windows cover the desktop (rice-busy): the widgets' decorative motion pauses (nobody sees it, and the
    // compositor does not have to redraw the desktop under the windows)
    property bool covered: false
    // V9.1.2: a menu, a card or a notification is on its way in or out: for that half second everything that only
    // decorates (the visualizer, the waves, a song title that runs by, turning shapes) holds still. Every window of the
    // shell shares one thread, so each of them took frames away from the one you are looking at
    property bool calm: false
    function hush(ms) { calmT.interval = Math.max(ms, calmT.running ? 120 : 0); calm = true; calmT.restart() }
    Timer { id: calmT; onTriggered: look.calm = false }
    // V9.1.4: the motion style (Settings > Motion) is the shell's too: how much its cards give when they land, how wide they
    // are when they start (0: as narrow as they get, 1: all of their width) and how long they take
    property string chosen: "material"
    // V9.1.5: on battery (shell.qml; Settings > System > Care > Lighter on battery): no visualizer, less blur. V10: the motion
    // stays the one you chose; only "Less motion" (Ease.qml) makes it Feather
    property bool eco: false
    readonly property string motion: Ease.calm ? "feather" : chosen
    property real motionPct: 100
    readonly property var feel: ({ material: [1.1, 0, 1.08], stream: [1, 0, 1], drop: [1.5, 0, 1.05], bloom: [0.5, 0.85, 1.05], comet: [0.2, 0.3, 0.72], jelly: [1.9, 0, 1.12], feather: [0, 0.9, 0.55] })[motion] || [1, 0, 1]
    readonly property real give: feel[0]
    readonly property real broad: feel[1]
    function ms(n) { return Math.max(1, Math.round((Ease.calm ? Math.min(n, 160) : n) * feel[2] * 100 / motionPct)) }
    // what stands in hypr.json (shell.qml reads it)
    function moveLike(t) {
        try {
            const a = JSON.parse(t).anim || {}, old = { calm: "stream", emphasized: "stream", fluid: "stream", expressive: "jelly", pop: "jelly", bouncy: "jelly", lively: "jelly", glide: "comet", snappy: "comet", minimal: "feather" }
            chosen = old[a.style] || a.style || "material"
            motionPct = a.enabled === false ? 5000 : Math.max(50, Math.min(200, Number(a.speed) || 100))       // off: everything is there at once
        } catch (e) { }
    }
    // V4.98 Minimal mode (Settings > Look & Feel; rice-minimal): square corners everywhere and plain frames.
    // sq: every corner square. frame: "double" (a color frame with a dark line outside), "single", "thin" (one quiet line)
    property bool sqOn: false
    // V10.02: how round everything is (Settings > Bar > Roundness): 100 as it was drawn, 0 square. rk: every corner times this.
    // boxed: Minimal mode or a style with square corners; they have frames of their own, a round 0 has none
    property real round: 100
    readonly property real rk: Math.max(0, Math.min(1, round / 100))
    readonly property bool boxed: sqOn || Skins.square(skin)
    readonly property bool sq: boxed || rk < 0.01
    property string frame: "double"
    // the frames of panels, menus, the bar, the dock and widgets (Frame.qml): the dark outer line and the color one
    readonly property real frameOut: boxed && frame === "double" ? 1 : 0
    readonly property real frameIn: boxed ? (frame === "thin" ? 1 : 2) : 0
    readonly property color frameColor: frame === "thin" ? veil(0.16) : Qt.rgba(accentHi.r, accentHi.g, accentHi.b, 0.85)
    // widget style (Settings > Widgets > Theme): shadow (DarkShadow's Shell), google, outline
    property string theme: "google"
    // text and cards turn light or dark with the wallpaper behind each widget (Settings > Widgets)
    property bool adapt: true
    // shell shadows (Settings > Desktop > Windows; rice-shadows): shell.qml fills these in from shadows.json
    property bool shadowsAll: true
    property bool shadowBar: true
    property bool shadowPanels: true
    property bool shadowWidgets: true
    property bool shadowNotif: true
    property real shadowSize: 18
    property real shadowStrength: 0.45
    readonly property bool shadows: shadowsAll && !flat && !boxed && skin !== "manga" && skin !== "terminal"      // V4.98: none in Minimal mode
    // your shape (the theme; settings-app.json): icons, loaders and highlights take it
    property string shape: "verysunny"
    // V10: the style of everything (Skins.js, Skin.qml), its colors (null: from the wallpaper), and the wallpaper itself when it is a
    // picture (the glass of Liquid Glass bends it)
    property string skin: "material"
    property bool skinWall: false       // the style in the colors of the wallpaper
    property string seed: "#9ec9bd"     // the color the wallpaper gave (Follow.qml), for the style that is made from it
    readonly property var skTo: skinWall ? null : Skins.of(skin, light, seed)
    // Dynamic: another wallpaper, or the light side: the colors of everything flow over
    property var skWas: null
    property var skLast: null
    property int skStep: 16
    onSkToChanged: { if (accentReady && skTo && skTo.glass && skLast && skLast.glass) { skWas = skLast; skA.restart() } skLast = skTo }
    NumberAnimation { id: skA; target: look; property: "skStep"; from: 0; to: 16; duration: 420 }
    readonly property var sk: skStep >= 16 || !skWas || !skTo || !skTo.glass ? skTo : Skins.blend(skWas, skTo, skStep / 16)
    readonly property bool clear: skin === "liquid" && !flat && !Ease.contrast
    property string wall: ""
    // progress lines and rings: wavy or flat, and how thick (the theme; settings-app.json)
    property bool wavy: true
    property real waveThick: 4
    // Material 3 motion curves for the panels: in on emphasized-decelerate, out on emphasized-accelerate
    readonly property var decel: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property var accel: [0.3, 0, 0.8, 0.15, 1, 1]
    readonly property var emph: [0.2, 0, 0, 1, 1, 1]
    // V10: Material 3 Expressive: `spatial` for what moves or grows (a little past its place, and back), `quick` for small things
    // under the pointer, `effects` for colors and what fades. A style that does not give (Comet, Feather) has none of the first two
    readonly property var spatial: give > 0.4 ? [0.38, 1.21, 0.22, 1, 1, 1] : emph
    readonly property var quick: give > 0.4 ? [0.42, 1.67, 0.21, 0.9, 1, 1] : emph
    readonly property var away: [0.35, 0.05, 0.65, 0.55, 1, 1]           // something big on its way out: seen leaving, not gone at once
    readonly property var effects: [0.34, 0.8, 0.34, 1, 1, 1]
    // the accent color of your theme (~/.config/rice/colors.css), used by the Google style and the visualizer
    property bool watched: false           // a changed file told us by itself (Trigger.qml)
    property color accent: "#9ec9bd"
    // V4.92: a new wallpaper's colors flow in over 0.7 s (not on the first read at start)
    property bool accentReady: false
    Behavior on accent { enabled: look.accentReady; ColorAnimation { duration: 700; easing.type: Easing.InOutCubic } }
    // frames a second for the moving parts of the widgets (turning shapes, the visualizer): Settings > Desktop >
    // Frame rate. 0 = as fast as the screen (180 Hz: 180)
    property int fps: 60
    // the same color made bright enough to stand out on the dark menus (a dark wallpaper gives a dark accent,
    // which looked muddy on switches and sliders): the hue stays, it gets light and a little colorful
    readonly property color accentHi: light ? deep(accent.hslHue < 0 ? 0 : accent.hslHue, accent.hslSaturation < 0.08 ? accent.hslSaturation : Math.max(0.42, Math.min(0.85, accent.hslSaturation))) : Qt.hsla(accent.hslHue < 0 ? 0 : accent.hslHue,
        accent.hslSaturation < 0.08 ? accent.hslSaturation : Math.max(0.42, Math.min(0.85, accent.hslSaturation)),
        Math.max(0.7, Math.min(0.82, accent.hslLightness)), 1)

    // V9.2.2: the whole desktop light or dark (Settings > Appearance > Color theme; rice-tone). shell.qml fills it in; the lock
    // screen stays dark (it stands on your wallpaper). day goes from 0 to 1, so every surface glides over
    property bool light: false
    // a thin layer over a surface: a hover, a track, a line. mist: text on a bar without a palette. bad: something is wrong
    function veil(a) { return light ? Qt.rgba(0, 0, 0, a * 0.8) : Qt.rgba(1, 1, 1, a) }
    function mist(a) { return light ? Qt.rgba(0.09, 0.09, 0.1, a) : Qt.rgba(0.965, 0.961, 0.957, a) }
    // the key color on a light surface: as light as it may be and still be read (yellow and green have to be darker than blue)
    function deepL(h, s) {
        const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        for (let l = 0.4; l > 0.14; l -= 0.02) { const c = Qt.hsla(h, s, l, 1); if (0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b) < 0.115) return l }
        return 0.14
    }
    function deep(h, s) { return Qt.hsla(h, s, deepL(h, s), 1) }
    readonly property color bad: light ? "#BA1A1A" : "#FFB4AB"

    // brightness of the wallpaper (LumGrid.qml reads it): lumW x lumH cells, each 0 (black) .. 1 (white)
    property var lumGrid: []
    property int lumW: 64
    property int lumH: 36
    // average brightness of a rectangle of the screen (x, y, w, h in screen pixels); 0.3 until the wallpaper is read
    // how far a wheel event moves a slider (the volume ...), in mouse-wheel notches: one notch of a mouse is 1,
    // a touchpad gives its distance (about 50 px of finger = 1), so a swipe no longer jumps a whole step per event
    function notches(e) {
        if (e.pixelDelta && e.pixelDelta.y !== 0) return e.pixelDelta.y / 50
        return e.angleDelta.y / 120
    }
    function lumAt(x, y, w, h, sw, sh) {
        const g = lumGrid
        if (!g || g.length < lumW * lumH || sw <= 0 || sh <= 0) return 0.3
        const x0 = Math.max(0, Math.min(lumW - 1, Math.floor(x / sw * lumW)))
        const x1 = Math.max(x0, Math.min(lumW - 1, Math.floor((x + w) / sw * lumW)))
        const y0 = Math.max(0, Math.min(lumH - 1, Math.floor(y / sh * lumH)))
        const y1 = Math.max(y0, Math.min(lumH - 1, Math.floor((y + h) / sh * lumH)))
        let s = 0, n = 0
        for (let j = y0; j <= y1; j++)
            for (let i = x0; i <= x1; i++) { s += g[j * lumW + i]; n++ }
        return n > 0 ? s / n : 0.3
    }
}
