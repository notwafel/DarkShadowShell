.pragma library
// V10: more looks for the desktop widgets, and new widgets. What is drawn is in LooksTime, LooksMusic, LooksSys, LooksInfo and
// LooksFun.qml, by the key "widget-look". bin/desktop-set has the same names (tests/looks.py compares the two).
// widget: [[look, name], ...]   the looks that came in V10
const MORE = {
    clock: [["card", "Card"], ["flip", "Flip"], ["pair", "Pair"], ["rings", "Rings"], ["orbit", "Orbit"], ["ruler", "Ruler"], ["matrix", "Matrix"], ["binary", "Binary"], ["bloom", "Bloom"], ["quad", "Four shapes"], ["pills", "Two pills"], ["watch", "Watch"], ["duo", "Giant"], ["tide", "Tide"], ["arch", "Arch"], ["dial", "Discs"]],
    date: [["leaf", "Calendar page"], ["line", "One line"], ["arc", "Month ring"]],
    week: [["dots", "Dots"], ["bars", "Bars"], ["wide", "One pill"]],
    month: [["plain", "Without a card"], ["dots", "Dots"], ["ring", "Ring"]],
    count: [["number", "Number"], ["bar", "Bar"]],
    world: [["list", "List"], ["lines", "Day and night"]],
    focus: [["ring", "Ring"], ["bar", "Bar"]],
    media: [["vinyl", "Record"], ["cassette", "Cassette"], ["cover", "Cover"], ["ring", "Ring"], ["pill", "Pill"]],
    words: [["line", "One line"], ["stack", "Three lines"], ["card", "Card"]],
    resources: [["tubes", "Tubes"], ["dials", "Dials"], ["graph", "Graphs"], ["text", "Numbers"]],
    storage: [["ring", "Ring"], ["blocks", "Blocks"]],
    battery: [["cell", "Cell"], ["ring", "Ring"], ["number", "Number"]],
    net: [["tides", "Up and down"], ["big", "Numbers"], ["pill", "Pill"]],
    sky: [["pill", "Pill"], ["big", "Big number"], ["hours", "Hours"], ["window", "Window"]],
    photo: [["polaroid", "Polaroid"]]
}
// the widgets that came in V10 (V10.02: to-do and note): id, name, kind (the gallery's), sign, looks
const NEW = [
    { id: "todo", name: "To-do", kind: "info", icon: "\uf0ae", looks: [["card", "Card"], ["next", "Next one"], ["ring", "Ring"], ["plain", "Without a card"]] },
    { id: "note", name: "Note", kind: "info", icon: "\uf249", looks: [["sheet", "Sheet"], ["stack", "Pile"], ["card", "Card"], ["plain", "Without a card"]] },
    { id: "hello", name: "Greeting", kind: "time", icon: "\uf27a", looks: [["big", "Big"], ["middle", "Middle"], ["pill", "Pill"]] },
    { id: "day", name: "Day", kind: "time", icon: "\uf252", looks: [["glass", "Glass"], ["line", "Line"], ["ring", "Ring"]] },
    { id: "year", name: "Year", kind: "time", icon: "\uf073", looks: [["dots", "Dots"], ["months", "Months"], ["ring", "Ring"], ["bar", "Bar"]] },
    { id: "timer", name: "Timer", kind: "time", icon: "\uf017", looks: [["ring", "Ring"], ["pill", "Pill"], ["big", "Big"]] },
    { id: "sun", name: "Sun", kind: "info", icon: "\uf185", looks: [["arc", "Arc"], ["bar", "Bar"], ["ring", "Ring"]] },
    { id: "moon", name: "Moon", kind: "info", icon: "\uf186", looks: [["disc", "Disc"], ["card", "Card"], ["strip", "Week"]] },
    { id: "meteo", name: "Outside", kind: "info", icon: "\uf72e", looks: [["tiles", "Tiles"], ["dials", "Dials"], ["list", "List"]] },
    { id: "dials", name: "Volume and brightness", kind: "sys", icon: "\uf028", looks: [["bars", "Bars"], ["knobs", "Knobs"], ["tall", "Tall"]] },
    { id: "switches", name: "Switches", kind: "sys", icon: "\uf205", looks: [["tiles", "Tiles"], ["round", "Row"], ["column", "Column"]] },
    { id: "apps", name: "Apps", kind: "sys", icon: "\uf00a", looks: [["grid", "Grid"], ["row", "Row"], ["shape", "Your shape"]] },
    { id: "art", name: "Shapes", kind: "fun", icon: "\uf53f", looks: [["bloom", "Bloom"], ["mosaic", "Mosaic"], ["bubbles", "Bubbles"], ["life", "Life"]] },
    { id: "pet", name: "Companion", kind: "fun", icon: "\uf1b0", looks: [["cat", "Cat"], ["dog", "Dog"], ["bunny", "Bunny"], ["panda", "Panda"], ["penguin", "Penguin"], ["ghost", "Ghost"], ["fish", "Fish"]] }
]
const PACK = { clock: "Time", date: "Time", week: "Time", month: "Time", count: "Time", world: "Time", focus: "Time", hello: "Time", day: "Time", year: "Time", timer: "Time",
    media: "Music", words: "Music", resources: "Sys", storage: "Sys", battery: "Sys", net: "Sys", dials: "Sys", switches: "Sys", apps: "Sys",
    sky: "Info", sun: "Info", moon: "Info", meteo: "Info", photo: "Fun", todo: "Desk", note: "Desk", art: "Fun", pet: "Pets" }
// the looks that are drawn in a file of their own
const PIXEL = ["bloom", "quad", "pills", "watch", "duo", "tide", "arch", "dial"]
function packOf(id, look) { return id === "clock" && PIXEL.indexOf(look) >= 0 ? "Pixel" : PACK[id] || "" }
function isNew(id) { return NEW.some(function(w) { return w.id === id }) }
function info(id) { return NEW.filter(function(w) { return w.id === id })[0] || null }
function first(id) { const w = info(id); return w ? w.looks[0][0] : "" }
function has(id, look) { if (isNew(id)) return true; return (MORE[id] || []).some(function(l) { return l[0] === look }) }
// the look a widget is drawn in
function lookOf(id, look) { const w = info(id); return w && !w.looks.some(function(l) { return l[0] === look }) ? w.looks[0][0] : look }
function more(id) { return MORE[id] || [] }
