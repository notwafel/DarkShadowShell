.pragma library
// The calculator of the tools (ToolCalc.qml). Reads the text itself, nothing is run as code.
// + - * / ^ % ! ( ) , functions, pi, e, ans; "2(3+4)" and "2pi" multiply; 50% is 0.5, and 200 + 10% is 220
var FN = { sqrt: Math.sqrt, cbrt: Math.cbrt, abs: Math.abs, ln: Math.log, log: Math.log10, log2: Math.log2, exp: Math.exp, round: Math.round, floor: Math.floor, ceil: Math.ceil }
function fact(n) { if (n < 0 || n !== Math.floor(n) || n > 170) return NaN; var r = 1; for (var i = 2; i <= n; i++) r *= i; return r }
function calc(text, deg, ans) {
    var s = String(text).toLowerCase().replace(/\s+/g, "").replace(/×/g, "*").replace(/[÷:]/g, "/").replace(/[−–]/g, "-").replace(/π/g, "pi").replace(/√/g, "sqrt").replace(/,/g, "."), p = 0
    var K = deg ? Math.PI / 180 : 1
    function trig(n, x) {
        if (n === "sin") return snap(Math.sin(x * K)); if (n === "cos") return snap(Math.cos(x * K))
        if (n === "tan") { var c = snap(Math.cos(x * K)); return c === 0 ? NaN : Math.sin(x * K) / c }
        if (n === "asin") return Math.asin(x) / K; if (n === "acos") return Math.acos(x) / K; if (n === "atan") return Math.atan(x) / K
        return undefined
    }
    function snap(x) { return Math.abs(x) < 1e-15 ? 0 : x }
    function atom() {
        var m
        if (s[p] === "(") { p++; var v = sum(); if (s[p] === ")") p++; else if (p < s.length) throw 0; return v }
        if ((m = /^(\d+\.?\d*(e[+-]?\d+)?|\.\d+)/.exec(s.slice(p)))) { p += m[0].length; return parseFloat(m[0]) }
        if ((m = /^[a-z]+\d?/.exec(s.slice(p)))) {
            var w = m[0], names = ["sqrt", "cbrt", "abs", "log2", "log", "ln", "exp", "round", "floor", "ceil", "asin", "acos", "atan", "sin", "cos", "tan", "ans", "pi", "e"], n = ""
            for (var i = 0; i < names.length; i++) if (w.indexOf(names[i]) === 0) { n = names[i]; break }
            if (n === "") throw 0
            p += n.length
            if (n === "pi") return Math.PI; if (n === "e") return Math.E; if (n === "ans") return ans || 0
            var x = post(); return FN[n] ? FN[n](x) : trig(n, x)
        }
        throw 0
    }
    var pct = false
    function post() { var v = atom(); pct = false; while (s[p] === "!" || s[p] === "%") { if (s[p] === "!") v = fact(v); else { v /= 100; pct = true } p++ } return v }
    function pow() { var v = post(); if (s[p] === "^") { p++; v = Math.pow(v, unary()); pct = false } return v }
    function unary() { if (s[p] === "-") { p++; return -unary() } if (s[p] === "+") { p++; return unary() } return pow() }
    function prod() {
        var v = unary()
        for (;;) {
            if (s[p] === "*") { p++; v *= unary(); pct = false } else if (s[p] === "/") { p++; v /= unary(); pct = false }
            else if (p < s.length && /[\d.(a-z]/.test(s[p])) { v *= pow(); pct = false } else return v
        }
    }
    function sum() {
        var v = prod()
        while (s[p] === "+" || s[p] === "-") { var o = s[p++], b = prod(); if (pct) b *= v; pct = false; v = o === "+" ? v + b : v - b }
        return v
    }
    if (s === "") return null
    try { var r = sum(); return p < s.length || !isFinite(r) ? null : r } catch (e) { return null }
}
function show(x) {
    if (x === null || x === undefined) return ""
    if (x === 0) return "0"
    var a = Math.abs(x)
    if (a >= 1e15 || a < 1e-9) return x.toExponential(8).replace(/\.?0+e/, "e")
    return String(parseFloat(x.toPrecision(13)))
}
// ---------- the converter: every unit in terms of the first one of its kind ----------
var UNITS = {
    Length: { m: 1, km: 1000, cm: 0.01, mm: 0.001, "µm": 1e-6, mi: 1609.344, yd: 0.9144, ft: 0.3048, "in": 0.0254, nmi: 1852 },
    Weight: { kg: 1, g: 0.001, mg: 1e-6, t: 1000, lb: 0.45359237, oz: 0.028349523125, st: 6.35029318 },
    Temperature: { "°C": 0, "°F": 0, K: 0 },
    Area: { "m²": 1, "km²": 1e6, "cm²": 1e-4, ha: 1e4, a: 100, "ft²": 0.09290304, acre: 4046.8564224, "mi²": 2589988.110336 },
    Volume: { l: 1, ml: 0.001, "m³": 1000, "cm³": 0.001, gal: 3.785411784, qt: 0.946352946, pt: 0.473176473, cup: 0.2365882365, "fl oz": 0.0295735295625 },
    Speed: { "km/h": 1, "m/s": 3.6, mph: 1.609344, kn: 1.852, "ft/s": 1.09728 },
    Time: { s: 1, ms: 0.001, min: 60, h: 3600, day: 86400, week: 604800, year: 31557600 },
    Data: { MB: 1e6, B: 1, kB: 1000, GB: 1e9, TB: 1e12, KiB: 1024, MiB: 1048576, GiB: 1073741824, TiB: 1099511627776, Mbit: 125000, Gbit: 125000000 },
    Pressure: { bar: 1e5, Pa: 1, hPa: 100, kPa: 1000, psi: 6894.757293168, atm: 101325, mmHg: 133.322387415 },
    Energy: { kJ: 1000, J: 1, kcal: 4184, cal: 4.184, kWh: 3600000, Wh: 3600 },
    Angle: { "°": 1, rad: 57.29577951308232, turn: 360 }
}
function convert(kind, x, a, b) {
    if (kind === "Temperature") { var k = a === "°C" ? x + 273.15 : a === "°F" ? (x + 459.67) * 5 / 9 : x; return b === "°C" ? k - 273.15 : b === "°F" ? k * 9 / 5 - 459.67 : k }
    return x * UNITS[kind][a] / UNITS[kind][b]
}
