.pragma library
// V10: the styles of the whole shell (Settings > Appearance > Styles; rice-theme). "material" has no entry: it takes its colors
// from your wallpaper, and so do "liquid" and "dynamic" (mist). Every style has a dark and a light side.
//   surface, card, cardHi: what things lie on     fg, dim: text     line: thin lines     key, ink: what is on, and the text on it
//   soft, inkSoft: the quieter one     warm, inkWarm: a second color     r: how round the big cards are     a: how solid
const S = {
    fluid: {
        d: { surface: "#131632", card: "#1d2149", cardHi: "#292e62", fg: "#eceaff", dim: "#a9a8dc", line: "#3a3f7c", key: "#b9a9ff", ink: "#1b1546", soft: "#343a78", inkSoft: "#dcd6ff", warm: "#8fd8ff", inkWarm: "#08263a", r: 34, a: 0.9 },
        l: { surface: "#e9e7ff", card: "#f7f5ff", cardHi: "#dcd8fb", fg: "#1d1a44", dim: "#5d5990", line: "#c9c4f2", key: "#5b48c8", ink: "#ffffff", soft: "#d3ccff", inkSoft: "#271a72", warm: "#0f6f9e", inkWarm: "#ffffff", r: 34, a: 0.9 } },
    paper: {
        d: { surface: "#2a241c", card: "#352e25", cardHi: "#433a2e", fg: "#f1e7d3", dim: "#b5a78d", line: "#5a4f3f", key: "#e0a06a", ink: "#2a1a0c", soft: "#50432f", inkSoft: "#f3dfbf", warm: "#b9c08a", inkWarm: "#20240d", r: 4, a: 0.98 },
        l: { surface: "#f1e7d2", card: "#faf4e6", cardHi: "#e7dac0", fg: "#2a2017", dim: "#75664f", line: "#cdbd9f", key: "#9a3b20", ink: "#fff7e8", soft: "#ead2b4", inkSoft: "#54210f", warm: "#4d6138", inkWarm: "#fbf7e8", r: 4, a: 0.98 } },
    terminal: {
        d: { surface: "#040a06", card: "#07130b", cardHi: "#0d2114", fg: "#a5ffc0", dim: "#4fae6d", line: "#1d5a33", key: "#3dff7c", ink: "#02110a", soft: "#0f3a20", inkSoft: "#9dffbb", warm: "#ffc24a", inkWarm: "#1f1400", r: 0, a: 0.94 },
        l: { surface: "#e6efe4", card: "#f1f7ef", cardHi: "#d5e4d2", fg: "#0c3318", dim: "#3f6e4c", line: "#9dc0a4", key: "#0b6b2c", ink: "#effff2", soft: "#bfdfc5", inkSoft: "#07401a", warm: "#8a5a00", inkWarm: "#fff8e6", r: 0, a: 0.97 } },
    aero: {
        d: { surface: "#0a2b4a", card: "#123e66", cardHi: "#1b5487", fg: "#eefaff", dim: "#a5d0ea", line: "#4b8fc0", key: "#6fd6ff", ink: "#04283f", soft: "#1f6293", inkSoft: "#dff5ff", warm: "#a8e86a", inkWarm: "#123000", r: 18, a: 0.72 },
        l: { surface: "#cfeafb", card: "#eef9ff", cardHi: "#b9def6", fg: "#0a3554", dim: "#3b6f92", line: "#8ec4e6", key: "#0e77bf", ink: "#ffffff", soft: "#a9dcf9", inkSoft: "#06304f", warm: "#3c800d", inkWarm: "#ffffff", r: 18, a: 0.72 } },
    luxe: {
        d: { surface: "#0b0a08", card: "#15130f", cardHi: "#221e17", fg: "#f4ead5", dim: "#a89a7d", line: "#4b3f26", key: "#dcb866", ink: "#1c1304", soft: "#33291a", inkSoft: "#f0d9a4", warm: "#c78d73", inkWarm: "#200f06", r: 12, a: 0.94 },
        l: { surface: "#f5efe2", card: "#fffaf0", cardHi: "#e9dfcb", fg: "#241c10", dim: "#75684f", line: "#cfbd92", key: "#8a6414", ink: "#fff8e6", soft: "#ecd9ad", inkSoft: "#4a3504", warm: "#8f4d33", inkWarm: "#fff6f0", r: 12, a: 0.96 } },
    manga: {
        d: { surface: "#0c0c0c", card: "#151515", cardHi: "#2a2a2a", fg: "#ffffff", dim: "#b4b4b4", line: "#f2f2f2", key: "#ffffff", ink: "#0a0a0a", soft: "#3a3a3a", inkSoft: "#ffffff", warm: "#ff4d4d", inkWarm: "#1b0000", r: 0, a: 1 },
        l: { surface: "#fdfdfb", card: "#ffffff", cardHi: "#e6e6e4", fg: "#0b0b0b", dim: "#4c4c4c", line: "#0b0b0b", key: "#0b0b0b", ink: "#ffffff", soft: "#d6d6d4", inkSoft: "#0b0b0b", warm: "#d5162c", inkWarm: "#ffffff", r: 0, a: 1 } }
}
// "dynamic": soft glass in the color of your wallpaper (given: the accent, "#rrggbb"). Light panels are pale and misty with a deep key
// color, dark ones are deep with a bright one
function hsl(h, s, l) {
    h = ((h % 1) + 1) % 1; s = Math.max(0, Math.min(1, s))
    const a = s * Math.min(l, 1 - l), f = n => { const k = (n + h * 12) % 12; return Math.round(255 * (l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)))).toString(16).padStart(2, "0") }
    return "#" + f(0) + f(8) + f(4)
}
function tones(hex) {
    const m = /^#?([0-9a-fA-F]{6})/.exec(String(hex).length > 7 ? "#" + String(hex).slice(-6) : String(hex)), v = m ? [0, 2, 4].map(i => parseInt(m[1].substr(i, 2), 16) / 255) : [0.6, 0.75, 0.8]
    const hi = Math.max(...v), lo = Math.min(...v), d = hi - lo, l = (hi + lo) / 2
    if (d < 0.02) return [0.58, 0]
    const h = hi === v[0] ? (v[1] - v[2]) / d / 6 : hi === v[1] ? (2 + (v[2] - v[0]) / d) / 6 : (4 + (v[0] - v[1]) / d) / 6
    return [(h + 1) % 1, d / (1 - Math.abs(2 * l - 1))]
}
function light_(c) { const f = i => { const x = parseInt(c.substr(i, 2), 16) / 255; return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4) }; return 0.2126 * f(1) + 0.7152 * f(3) + 0.0722 * f(5) }
// the color at h, s that is as light (or dark) as it has to be: yellow and green look lighter than blue
function at(h, s, lum) { let a = 0, b = 1; for (let i = 0; i < 14; i++) { const m = (a + b) / 2; if (light_(hsl(h, s, m)) < lum) a = m; else b = m } return hsl(h, s, (a + b) / 2) }
const made = {}
function mist(hex, day) {
    const id = hex + (day ? "l" : "d")
    if (made[id]) return made[id]
    const t = tones(hex), h = t[0], g = t[1] < 0.08 ? 0 : 0.55 + 0.45 * Math.min(1, t[1])
    return made[id] = day
        ? { surface: at(h, 0.26 * g, 0.66), card: at(h, 0.34 * g, 0.79), cardHi: at(h, 0.3 * g, 0.55), fg: at(h, 0.5 * g, 0.012), dim: at(h, 0.26 * g, 0.066), line: at(h, 0.2 * g, 0.5), key: at(h, 0.82 * g, 0.072), ink: "#ffffff",
            soft: at(h, 0.36 * g, 0.48), inkSoft: at(h, 0.7 * g, 0.02), warm: at(h + 0.14, 0.5 * g, 0.1), inkWarm: "#ffffff", tile: at(h, 0.42 * g, 0.2), inkTile: at(h, 0.7 * g, 0.9), glass: true, r: 26, a: 0.58 }
        : { surface: at(h, 0.5 * g, 0.014), card: at(h, 0.44 * g, 0.032), cardHi: at(h, 0.4 * g, 0.065), fg: at(h, 0.7 * g, 0.86), dim: at(h, 0.34 * g, 0.42), line: at(h, 0.34 * g, 0.1), key: at(h, 0.86 * g, 0.5), ink: at(h, 0.8 * g, 0.013),
            soft: at(h, 0.5 * g, 0.085), inkSoft: at(h, 0.85 * g, 0.76), warm: at(h + 0.14, 0.62 * g, 0.5), inkWarm: at(h + 0.14, 0.7 * g, 0.014), tile: at(h, 0.5 * g, 0.05), inkTile: at(h, 0.85 * g, 0.8), glass: true, r: 26, a: 0.58 }
}
// between two of them (k: 0 .. 1)
function blend(a, b, k) {
    const o = {}
    for (const n in b) {
        if (typeof b[n] !== "string" || typeof a[n] !== "string") { o[n] = b[n]; continue }
        let c = "#"
        for (const i of [1, 3, 5]) { const x = parseInt(a[n].substr(i, 2), 16), y = parseInt(b[n].substr(i, 2), 16); c += Math.round(x + (y - x) * k).toString(16).padStart(2, "0") }
        o[n] = c
    }
    return o
}
const ALL = ["material", "dynamic", "fluid", "paper", "terminal", "liquid", "aero", "luxe", "manga"]
// styles with square corners everywhere
const SQUARE = ["paper", "terminal", "manga"]
function square(name) { return SQUARE.indexOf(name) >= 0 }
// the colors of a style, or null: then they come from the wallpaper
// "wall" before its name: the style with the colors of your wallpaper (Settings > Styles)
function of(name, light, hex) { if (name === "dynamic") return mist(hex ? String(hex) : "#9ec9bd", light); const s = S[name]; return s ? (light ? s.l : s.d) : null }
function known(name) { return ALL.indexOf(name) >= 0 ? name : "material" }
// the color everything else of the shell takes (the atom, the visualizer ...)
function key(name, light, hex) { const s = of(name, light, hex); return s ? s.key : "" }
