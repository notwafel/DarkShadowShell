.pragma library
// V10: a widget of your own (Edit mode > Your own): what it is made of. bin/desktop-set checks the same limits (tests/looks.py).
//   { w, h, bg: one of BACKS, r: how round, el: [ ... ] }, and what belongs to the background: bc its color, bc2 a second one (it runs
//   over into it), bp a picture, bd how dark the picture is (0 .. 90), ba how solid, bl how thick its edge, bo the color of the edge
// a piece: t its kind, x y its middle, s its size, c its color, and v (what it says or shows), f font, b thick letters, r turned by,
// m mirrored, a how solid, k how wide (a shape), n it turns slowly
const KINDS = ["text", "time", "date", "emoji", "icon", "shape", "photo", "data", "ring", "bar"]
const BACKS = ["none", "card", "soft", "accent", "fade", "color", "photo"]
const MAX = 40
const COLORS = ["fg", "dim", "acc", "ink", "acc2", "ink2", "soft", "white", "black"]
const FREE = ["#101114", "#ffffff", "#ff6b6b", "#ffb347", "#ffe66d", "#6bd68b", "#4ecdc4", "#6ea8ff", "#b18cff", "#ff8ac4"]
// a color by its name, from the colors q of the desktop
function shade(c, q) {
    c = String(c || "fg")
    if (c.charAt(0) === "#") return c
    if (!q) return "#ffffff"
    return ({ fg: q.fg, dim: q.fg3, acc: q.primary, ink: q.inkOn, acc2: q.tertiary, ink2: q.inkTertiary, soft: q.shapeFill, white: "#ffffff", black: "#101114" })[c] || q.fg
}
function file(p) { return p ? "file://" + String(p).split("/").map(encodeURIComponent).join("/") : "" }
const TIMES = ["HH:mm", "HH", "mm", "h:mm AP", "HH:mm:ss"]
const DATES = ["dddd", "d MMMM", "ddd d MMM", "d", "MMMM", "dd.MM.yyyy", "ddd"]
const DATA = ["battery", "cpu", "ram", "gpu", "heat", "temp", "sky", "volume", "song", "artist", "up"]
const LEVELS = ["battery", "cpu", "ram", "gpu", "volume", "day", "song"]
const SHAPES = ["circle", "square", "pill", "cookie", "cookie4", "cookie12", "clover", "flower", "sun", "verysunny", "burst", "softburst", "heart", "gem", "diamond", "arch", "puffy", "hexagon", "triangle", "fan", "semicircle", "ghostish"]
const ICONS = ["favorite", "star", "bolt", "music_note", "coffee", "home", "rocket_launch", "pets", "light_mode", "dark_mode", "cloud", "water_drop", "local_fire_department", "eco", "code", "terminal", "sports_esports", "headphones", "movie", "book", "school", "work", "fitness_center", "restaurant", "flight", "directions_car", "shopping_cart", "photo_camera", "palette", "lightbulb", "schedule", "calendar_month", "notifications", "lock", "wifi", "bluetooth", "battery_full", "memory", "hard_drive", "monitoring", "check", "close", "add", "arrow_forward", "arrow_upward", "waving_hand", "mood", "celebration"]
const EMOJI = ["😀", "😂", "🥹", "😍", "😎", "🤔", "😴", "🤯", "🥳", "👻", "🤖", "👾", "💀", "🐱", "🐶", "🦊", "🐼", "🐸", "🐧", "🦋", "🌸", "🌵", "🍀", "🌙", "⭐", "☀️", "🌈", "⚡", "🔥", "💧", "❄️", "🌊", "🍕", "🍔", "🍩", "🍓", "☕", "🍵", "🍺", "🎮", "🎧", "🎵", "🎸", "🎨", "📷", "💻", "⌨️", "🖥️", "📱", "🚀", "✈️", "🚗", "⚽", "🏀", "🏆", "💎", "💡", "📌", "📚", "🎁", "❤️", "💜", "💙", "💚", "✅", "❌", "❗", "👋", "👍", "🤘", "💪", "👀"]
const START = { w: 320, h: 200, bg: "soft", r: 40, el: [
    { t: "time", v: "HH:mm", x: 132, y: 84, s: 76, c: "fg", b: true }, { t: "date", v: "dddd", x: 100, y: 146, s: 22, c: "acc", b: true }, { t: "emoji", v: "👋", x: 262, y: 128, s: 66, r: 14 }] }
// to begin with: [name, design]
const TEMPLATES = [
    ["Hello", START],
    ["Sticker", { w: 260, h: 260, bg: "none", r: 0, el: [{ t: "shape", v: "verysunny", x: 130, y: 130, s: 244, c: "acc", n: true }, { t: "emoji", v: "🚀", x: 130, y: 112, s: 104, r: -10 }, { t: "text", v: "to the moon", x: 130, y: 196, s: 24, c: "ink", b: true }] }],
    ["Dials", { w: 380, h: 170, bg: "card", r: 44, el: [{ t: "ring", v: "cpu", x: 78, y: 78, s: 96, c: "acc" }, { t: "icon", v: "memory", x: 78, y: 78, s: 34, c: "fg" }, { t: "data", v: "cpu", x: 78, y: 146, s: 16, c: "dim", b: true },
        { t: "ring", v: "ram", x: 190, y: 78, s: 96, c: "acc2" }, { t: "icon", v: "hard_drive", x: 190, y: 78, s: 34, c: "fg" }, { t: "data", v: "ram", x: 190, y: 146, s: 16, c: "dim", b: true },
        { t: "ring", v: "battery", x: 302, y: 78, s: 96, c: "acc" }, { t: "icon", v: "bolt", x: 302, y: 78, s: 34, c: "fg" }, { t: "data", v: "battery", x: 302, y: 146, s: 16, c: "dim", b: true }] }],
    ["Window", { w: 250, h: 320, bg: "fade", r: 110, el: [{ t: "shape", v: "sun", x: 125, y: 92, s: 96, c: "acc2", n: true }, { t: "data", v: "temp", x: 125, y: 176, s: 74, c: "fg", b: true }, { t: "data", v: "sky", x: 125, y: 230, s: 18, c: "dim" }, { t: "time", v: "HH:mm", x: 125, y: 272, s: 26, c: "acc", b: true }] }],
    ["Badge", { w: 420, h: 110, bg: "accent", r: 55, el: [{ t: "shape", v: "cookie", x: 56, y: 55, s: 78, c: "ink" }, { t: "icon", v: "code", x: 56, y: 55, s: 38, c: "acc" }, { t: "text", v: "My desktop", x: 224, y: 40, s: 30, c: "ink", b: true }, { t: "date", v: "d MMMM", x: 166, y: 76, s: 17, c: "ink", a: 0.75 }] }],
    ["Record", { w: 300, h: 300, bg: "none", r: 0, el: [{ t: "shape", v: "circle", x: 150, y: 150, s: 290, c: "black" }, { t: "ring", v: "song", x: 150, y: 150, s: 262, c: "acc" }, { t: "shape", v: "cookie12", x: 150, y: 150, s: 150, c: "acc", n: true }, { t: "icon", v: "music_note", x: 150, y: 126, s: 40, c: "ink" }, { t: "data", v: "song", x: 150, y: 166, s: 17, c: "ink", b: true, k: 130 }] }]]
// (a list that comes through QML is no Array any more)
function read(m) { let o = m; if (typeof m === "string") { try { o = JSON.parse(m) } catch (e) { o = null } } return o && typeof o === "object" && o.el && o.el.length !== undefined ? o : START }
