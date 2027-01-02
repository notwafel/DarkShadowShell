pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "Skins.js" as Skins

// The colors of Settings, in the spirit of Material 3: tonal surfaces and one key color taken from your theme
// (the accent of Theme / your wallpaper). Every part of Settings reads them from here.
Singleton {
    id: m
    property string seed: "#9ec9bd"
    // V4.98 Minimal mode (Settings > Look & Feel; rice-minimal): every corner square
    property bool sqOn: false
    // V10.02: how round everything is (Settings > Bar > Roundness): 100 as it was drawn, 0 square; rk: every corner times this
    property real round: 100
    readonly property real rk: Math.max(0, Math.min(1, round / 100))
    readonly property bool boxed: sqOn || Skins.square(Prefs.skin)
    readonly property bool sq: boxed || rk < 0.01
    property string frame: "double"
    property bool minSolid: false      // Minimal mode with Solid windows: no blur, no transparency
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/minimal.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const j = JSON.parse(text()); m.sqOn = j.on === true; m.round = typeof j.round === "number" ? j.round : 100; m.frame = j.frame || "double"; m.minSolid = j.on === true && j.solid === true && (j.v || 1) >= 2 } catch (e) { m.sqOn = false } }
        onLoadFailed: m.sqOn = false
    }
    // the accent of your theme (matugen writes it with every new wallpaper): read again whenever it changes, so
    // Settings takes the new colors while it is open (it kept the old ones, e.g. green on a black wallpaper)
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/colors.css"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const r = /@define-color accent *(#[0-9a-fA-F]{6})/.exec(text())
            if (r) m.seed = r[1]
        }
    }

    function rgb(c) { const q = Qt.color(c); return [q.r, q.g, q.b] }
    function mix(a, b, k) { const x = rgb(a), y = rgb(b); return Qt.rgba(x[0] + (y[0] - x[0]) * k, x[1] + (y[1] - x[1]) * k, x[2] + (y[2] - x[2]) * k, 1) }
    function lum(c) { const x = rgb(c); return 0.299 * x[0] + 0.587 * x[1] + 0.114 * x[2] }
    function alpha(c, a) { const x = rgb(c); return Qt.rgba(x[0], x[1], x[2], a) }
    // the key color, light enough to read on the dark surfaces
    function lift(c, target) { let k = 0; while (k < 0.9 && lum(mix(c, "#ffffff", k)) < target) k += 0.05; return mix(c, "#ffffff", k) }

    // V9.1.2: real color instead of grey with a hint of it: every surface takes the hue of your theme, each step a little lighter
    // and fuller. A grey theme (a black and white wallpaper) stays grey, its groups keep their own soft color
    readonly property color sc: Qt.color(seed)
    readonly property bool mono: sc.hslHue < 0 || sc.hslSaturation < 0.08
    readonly property real hue: mono ? 0.6 : sc.hslHue
    readonly property real sat: mono ? 0.16 : Math.max(0.34, Math.min(0.72, sc.hslSaturation * 1.1))
    function hsl(h, s, l) { return Qt.hsla(((h % 1) + 1) % 1, Math.max(0, Math.min(1, s)), l, 1) }
    // V9.2.2: dark or light (rice-tone). L: the lightness of a role, dark and light; glides over when it changes
    property bool light: false
    property real day: light ? 1 : 0
    Behavior on day { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/tone.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { m.light = JSON.parse(text()).light === true } catch (e) { } }
    }
    // V10: a style with colors of its own (Skins.js). Liquid Glass and Material take the wallpaper's
    readonly property var sk: Prefs.skinWall ? null : Skins.of(Prefs.skin, light, seed)
    readonly property bool clear: Prefs.skin === "liquid"
    readonly property color line: sk ? sk.line : outlineVariant
    readonly property int edge: ["terminal", "manga", "luxe", "paper", "aero"].indexOf(Prefs.skin) >= 0 || clear ? 1 : 0      // rows and cards with an outline
    readonly property color edgeLine: clear ? veil(0.16) : Prefs.skin === "luxe" ? alpha(primary, 0.34) : Prefs.skin === "aero" ? Qt.rgba(1, 1, 1, light ? 0.9 : 0.3) : line
    function dl(d, l) { return d + (l - d) * day }
    function role(h, sd, ld, sl, ll) { return hsl(h, dl(sd, sl), dl(ld, ll)) }
    // a thin layer over a surface (a hover, a line)
    function veil(a) { return Qt.rgba(1 - day, 1 - day, 1 - day, a) }
    // the key color on a light surface: as light as it may be and still be read (yellow and green have to be darker than blue)
    function deepL(h, s) {
        const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        for (let l = 0.4; l > 0.14; l -= 0.02) { const c = Qt.hsla(h, s, l, 1); if (0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b) < 0.115) return l }
        return 0.14
    }
    readonly property real pSat: mono ? 0.22 : Math.max(0.38, Math.min(0.85, sc.hslSaturation))
    readonly property real dSat: mono ? 0.14 : Math.max(0.42, pSat * 0.8)
    readonly property color primary: sk ? sk.key : role(hue, pSat, 0.78, dSat, deepL(hue, dSat))
    readonly property color inkPrimary: sk ? sk.ink : role(hue, sat * 0.8, 0.12, sat, 0.985)
    // V9.2.7: how much of the color goes into the surfaces (Appearance > Look of Settings). 9.1.2 to 9.2.6 it was all of it, which on
    // a blue wallpaper made everything dark blue; a hint is enough, and the containers keep some more
    property real tint: Prefs.tint / 100
    Behavior on tint { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    readonly property real tintS: tint
    readonly property real tintC: 0.3 + 0.7 * tint
    readonly property color primaryContainer: sk ? sk.soft : role(hue, (sat * 0.8) * tintC, 0.27, (sat * 1.1) * tintC, 0.85)
    readonly property color inkPrimaryC: sk ? sk.inkSoft : role(hue, sat, 0.9, sat, 0.17)
    readonly property color secondaryContainer: sk ? sk.cardHi : role(hue, (sat * 0.62) * tintC, 0.235, (sat * 0.75) * tintC, 0.86)
    readonly property color inkSecondaryC: sk ? sk.fg : role(hue, sat * 0.9, 0.91, sat * 0.8, 0.17)
    readonly property color tertiary: sk ? sk.warm : role(hue + 0.15, mono ? 0.3 : 0.58, 0.77, mono ? 0.2 : 0.45, 0.38)

    readonly property color surface: sk ? sk.surface : role(hue, sat * tintS * 0.5, 0.062, sat * tintS * 0.75, 0.94)
    readonly property color surfaceLow: sk ? mix(sk.surface, sk.card, 0.5) : role(hue, sat * tintS * 0.44, 0.092, sat * tintS * 0.8, 0.972)
    readonly property color surfaceC: sk ? sk.card : role(hue, sat * tintS * 0.44, 0.132, sat * tintS * 0.6, 0.925)
    readonly property color surfaceHigh: sk ? mix(sk.card, sk.cardHi, 0.5) : role(hue, sat * tintS * 0.42, 0.172, sat * tintS * 0.55, 0.895)
    readonly property color surfaceHighest: sk ? sk.cardHi : role(hue, sat * tintS * 0.4, 0.22, sat * tintS * 0.5, 0.855)
    readonly property color ink: sk ? sk.fg : role(hue, sat * tintS * 0.4, 0.93, sat * tintS * 0.4, 0.11)
    readonly property color inkDim: sk ? sk.dim : role(hue, sat * tintS * 0.24, 0.74, sat * tintS * 0.24, 0.34)
    readonly property color outline: sk ? mix(sk.dim, sk.surface, 0.25) : role(hue, sat * tintS * 0.18, 0.57, sat * tintS * 0.18, 0.47)
    readonly property color outlineVariant: sk ? sk.line : role(hue, sat * tintS * 0.34, 0.27, sat * tintS * 0.34, 0.79)
    readonly property color error: light ? "#BA1A1A" : "#FFB4AB"
    // more roles for tonal surfaces
    readonly property color secondary: sk ? mix(sk.key, sk.dim, 0.4) : role(hue, sat * 0.45, 0.76, sat * 0.45, 0.4)
    readonly property color tertiaryContainer: sk ? mix(sk.card, sk.warm, 0.3) : role(hue + 0.15, (mono ? 0.14 : 0.4) * tintC, 0.26, (mono ? 0.2 : 0.6) * tintC, 0.86)
    readonly property color inkTertiaryC: sk ? sk.fg : role(hue + 0.15, mono ? 0.3 : 0.6, 0.9, mono ? 0.3 : 0.6, 0.17)
    readonly property color errorContainer: light ? "#FFDAD6" : "#93000A"
    readonly property color inkErrorC: light ? "#410002" : "#FFDAD6"
    readonly property color surfaceLowest: sk ? mix(sk.surface, light ? "#ffffff" : "#000000", 0.35) : role(hue, sat * tintS * 0.5, 0.045, sat * tintS * 0.5, 0.995)
    readonly property color surfaceBright: sk ? mix(sk.cardHi, sk.fg, 0.08) : role(hue, sat * tintS * 0.38, 0.265, sat * tintS * 0.6, 0.985)
    readonly property color inverseSurface: sk ? sk.fg : role(hue, sat * tintS * 0.3, 0.9, sat * tintS * 0.3, 0.2)
    readonly property color inversePrimary: sk ? mix(sk.key, sk.surface, 0.4) : role(hue, sat, 0.36, sat, 0.8)
    // the cards of a page: as see-through as the window lets them be (shell.qml says so), so the blur is seen through them too
    property real cardA: 1
    readonly property color card: Qt.rgba(surfaceC.r, surfaceC.g, surfaceC.b, cardA)
    readonly property color cardHi: Qt.rgba(surfaceHigh.r, surfaceHigh.g, surfaceHigh.b, Math.min(1, cardA + 0.12))
    // the little stage behind live previews
    readonly property color stageTop: mix(surfaceHigh, primary, 0.14)
    readonly property color stageBottom: surfaceLow

    // the signs of the groups, the badge of a section, the open tab, the sign in the header. V9.1.3: all of them in the one color of
    // your wallpaper (every group had a hue of its own)
    property int group: 0
    readonly property var tone: ({ c: primary, ink: inkPrimary, box: primaryContainer, inkBox: inkPrimaryC })
    readonly property var tones: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17].map(function(i) { return m.tone })

    // shape: corner sizes
    readonly property real shapeK: Prefs.cornerScale
    readonly property int rS: Math.round(10 * shapeK)
    readonly property int rM: Math.round(16 * shapeK)
    readonly property int rL: Math.round(24 * shapeK)
    readonly property int rXL: Math.round(30 * shapeK)
    // Rows next to each other join into one group (Material 3 Expressive, like the settings of Android 16):
    // true when the nearest shown item before (d = -1) or after (d = 1) the host in its Column is a row too.
    // Repeaters and empty spacers are skipped; anything else (a title, a card) ends the group.
    function near(h, d) {
        if (!h || !h.parent) return false
        const p = h.parent
        if (p.spacing === undefined || p.layoutDirection !== undefined) return false
        const c = p.children
        let i = -1
        for (let k = 0; k < c.length; k++) if (c[k] === h) { i = k; break }
        if (i < 0) return false
        for (let k = i + d; k >= 0 && k < c.length; k += d) {
            const s = c[k]
            if (!s || !s.visible) continue
            if (s.joinable === true) return true
            if (s.width === 0 || s.height === 0) continue
            return false
        }
        return false
    }
    // the corners of a grouped row: round at the ends of a group, small inside it
    readonly property int rRowOut: Math.round(22 * shapeK)
    readonly property int rRowIn: Math.round(6 * shapeK)
    readonly property int rowGap: 3
    // motion: Material's emphasized curve, or a small spring (Settings > Motion)
    readonly property var emph: [0.2, 0, 0, 1, 1, 1]
    readonly property bool bouncy: Prefs.motion === "expressive"
    function d(ms) { return Math.round(ms / Prefs.motionSpeed) }
    readonly property int springy: bouncy ? Easing.OutBack : Easing.OutCubic
}
