.pragma library
// V10: the styles of the whole shell (Settings > Appearance > Styles; rice-theme). "material" has no entry: it takes its colors
// from your wallpaper, and so does "liquid". Every style has a dark and a light side.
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
const ALL = ["material", "fluid", "paper", "terminal", "liquid", "aero", "luxe", "manga"]
// styles with square corners everywhere
const SQUARE = ["paper", "terminal", "manga"]
function square(name) { return SQUARE.indexOf(name) >= 0 }
// the colors of a style, or null: then they come from the wallpaper
// "wall" before its name: the style with the colors of your wallpaper (Settings > Styles)
function of(name, light) { const s = S[name]; return s ? (light ? s.l : s.d) : null }
function known(name) { return ALL.indexOf(name) >= 0 ? name : "material" }
// the color everything else of the shell takes (the atom, the visualizer ...)
function key(name, light) { const s = of(name, light); return s ? s.key : "" }
