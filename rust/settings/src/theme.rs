//! The colors (M3.qml) and what you set for this window (Prefs.qml): read from the same files, written to the same files.
use crate::gfx::{mix, C};
use serde_json::{json, Map, Value};
use std::{fs, path::PathBuf};

pub fn home() -> PathBuf { PathBuf::from(std::env::var("HOME").unwrap_or_default()) }
pub fn conf(n: &str) -> PathBuf { home().join(".config/rice").join(n) }
pub fn read(n: &str) -> Value { fs::read_to_string(conf(n)).ok().and_then(|s| serde_json::from_str(&s).ok()).unwrap_or(Value::Null) }

pub fn hsl(h: f32, s: f32, l: f32) -> C {
    let (h, s, l) = (h.rem_euclid(1.0), s.clamp(0.0, 1.0), l.clamp(0.0, 1.0));
    let q = if l < 0.5 { l * (1.0 + s) } else { l + s - l * s }; let p = 2.0 * l - q;
    let f = |t: f32| { let t = t.rem_euclid(1.0); if t < 1.0 / 6.0 { p + (q - p) * 6.0 * t } else if t < 0.5 { q } else if t < 2.0 / 3.0 { p + (q - p) * (2.0 / 3.0 - t) * 6.0 } else { p } };
    [f(h + 1.0 / 3.0), f(h), f(h - 1.0 / 3.0), 1.0]
}
pub fn to_hsl(c: C) -> (f32, f32, f32) {
    let (mx, mn) = (c[0].max(c[1]).max(c[2]), c[0].min(c[1]).min(c[2])); let l = (mx + mn) / 2.0; let d = mx - mn; if d < 1e-5 { return (-1.0, 0.0, l) }
    let s = if l < 0.5 { d / (mx + mn) } else { d / (2.0 - mx - mn) }; let h = if mx == c[0] { (c[1] - c[2]) / d } else if mx == c[1] { 2.0 + (c[2] - c[0]) / d } else { 4.0 + (c[0] - c[1]) / d }; ((h / 6.0).rem_euclid(1.0), s, l)
}
pub fn hex(s: &str) -> Option<C> { let s = s.trim_start_matches('#'); let v = u32::from_str_radix(s.get(..6)?, 16).ok()?; Some([(v >> 16 & 255) as f32 / 255.0, (v >> 8 & 255) as f32 / 255.0, (v & 255) as f32 / 255.0, 1.0]) }
/// Qt.lighter / Qt.darker
pub fn lighter(c: C, k: f32) -> C {
    let (mx, mn) = (c[0].max(c[1]).max(c[2]), c[0].min(c[1]).min(c[2])); let (mut v, mut s) = (mx, if mx > 0.0 { (mx - mn) / mx } else { 0.0 }); let h = { let (h, _, _) = to_hsl(c); h.max(0.0) * 6.0 };
    v *= k; if v > 1.0 { s = (s - (v - 1.0)).max(0.0); v = 1.0 }
    let i = h.floor(); let f = h - i; let (p, q, t) = (v * (1.0 - s), v * (1.0 - s * f), v * (1.0 - s * (1.0 - f)));
    let r = match i as i32 % 6 { 0 => [v, t, p], 1 => [q, v, p], 2 => [p, v, t], 3 => [p, q, v], 4 => [t, p, v], _ => [v, p, q] }; [r[0], r[1], r[2], c[3]]
}

#[derive(Clone)]
pub struct Prefs { pub raw: Map<String, Value>, pub lang: String, pub scroll: f32, pub motion: String, pub speed: f32, pub text: f32, pub emph: bool, pub round: bool, pub icons: bool, pub thick: f32, pub wavy: bool, pub prog: f32, pub corners: f32, pub shape: String, pub bounce: f32,
    pub tint: f32, pub clear: f32, pub with_glass: bool, pub hero: String, pub shapes: bool, pub stars: bool, pub size: f32 }
impl Prefs {
    pub fn load() -> Self { let v = read("settings-app.json"); Self::of(v.as_object().cloned().unwrap_or_default()) }
    fn of(m: Map<String, Value>) -> Self {
        let n = |k: &str, d: f32, a: f32, b: f32| m.get(k).and_then(Value::as_f64).map(|v| v as f32).unwrap_or(d).clamp(a, b); let b = |k: &str, d: bool| m.get(k).and_then(Value::as_bool).unwrap_or(d);
        let s = |k: &str, d: &str| m.get(k).and_then(Value::as_str).filter(|x| !x.is_empty()).unwrap_or(d).to_string();
        let old = match m.get("shape").and_then(Value::as_str) { Some("square") => 0.4, Some("soft") => 0.7, _ => 1.0 }; let hero = s("hero", "soft");
        Prefs { lang: s("lang", "en"), scroll: n("scroll", 1.8, 0.3, 3.0), motion: s("motion", "expressive"), speed: n("motionSpeed", 1.0, 0.5, 2.0), text: n("textScale", 1.0, 0.85, 1.3), emph: b("emphHeadings", false), round: b("roundText", false), icons: b("switchIcons", true),
            thick: n("sliderThick", 1.0, 0.6, 1.6), wavy: b("wavy", true), prog: n("progressThick", 4.0, 2.0, 8.0), corners: n("cornerScale", old, 0.3, 1.5), shape: s("accentShape", "verysunny"), bounce: n("bounce", 1.0, 0.0, 2.0), tint: n("tint", 22.0, 0.0, 100.0), clear: n("clear", 38.0, 0.0, 75.0),
            with_glass: b("withGlass", false), hero: if ["soft", "color", "plain"].contains(&hero.as_str()) { hero } else { "soft".into() }, shapes: b("shapes", true), stars: b("stars", true), size: n("size", 1.0, 0.75, 1.5), raw: m }
    }
    /// one value: here at once, and into the file (with the same lock as the QML version)
    pub fn set(&mut self, k: &str, v: Value) {
        let mut m = self.raw.clone(); m.insert(k.into(), v.clone()); *self = Self::of(m);
        crate::sys::run(&["python3", "-c", "import fcntl,json,os,sys\np=os.path.expanduser('~/.config/rice/settings-app.json')\nos.makedirs(os.path.dirname(p),exist_ok=True)\nl=open(p+'.lock','w');fcntl.flock(l,fcntl.LOCK_EX)\ntry: d=json.load(open(p))\nexcept Exception: d={}\nd[sys.argv[1]]=json.loads(sys.argv[2])\njson.dump(d,open(p+'.tmp','w'))\nos.replace(p+'.tmp',p)", k, &v.to_string()]);
    }
    pub fn folded(&self, k: &str) -> bool { self.raw.get("folds").and_then(|f| f.get(k)).and_then(Value::as_bool).unwrap_or(false) }
    pub fn fold(&mut self, k: &str, on: bool) { let mut f = self.raw.get("folds").and_then(Value::as_object).cloned().unwrap_or_default(); if on { f.insert(k.into(), json!(true)); } else { f.remove(k); } self.set("folds", Value::Object(f)) }
    pub fn bouncy(&self) -> bool { self.motion == "expressive" }
}

/// the roles of Material 3
#[derive(Clone, Default)]
pub struct M { pub light: bool, pub sq: bool, pub hue: f32, pub sat: f32, pub card_a: f32, pub primary: C, pub ink_primary: C, pub primary_c: C, pub ink_primary_c: C, pub secondary_c: C, pub ink_secondary_c: C, pub tertiary: C,
    pub surface: C, pub surface_low: C, pub surface_c: C, pub high: C, pub highest: C, pub ink: C, pub dim: C, pub outline: C, pub outline_v: C, pub error: C, pub error_c: C, pub ink_error_c: C, pub card: C, pub card_hi: C, pub stage_top: C, pub stage_bottom: C }
pub struct Seed { pub accent: C, pub light: bool, pub sq: bool, pub min_solid: bool, pub glass: f32, pub noblur: bool, pub flat: bool }
impl Seed {
    pub fn load() -> Self {
        let css = fs::read_to_string(conf("colors.css")).unwrap_or_default(); let accent = css.split("@define-color accent").nth(1).and_then(|s| hex(s.trim_start())).unwrap_or_else(|| hex("#9ec9bd").unwrap());
        let m = read("minimal.json"); let g = read("glass.json"); let on = m["on"] == json!(true);
        Seed { accent, light: read("tone.json")["light"] == json!(true), sq: on, min_solid: on && m["solid"] == json!(true) && m["v"].as_f64().unwrap_or(1.0) >= 2.0, glass: g["alpha"].as_f64().map(|v| (v as f32 + 0.04).clamp(0.6, 1.0)).unwrap_or(0.8), noblur: g["blur"] == json!(false), flat: home().join(".cache/rice/flat").exists() }
    }
}
pub fn roles(accent: C, light: bool, sq: bool, day: f32, tint: f32, card_a: f32) -> M {
    let (h, s, _) = to_hsl(accent); let mono = h < 0.0 || s < 0.08; let hue = if mono { 0.6 } else { h }; let sat = if mono { 0.16 } else { (s * 1.1).clamp(0.34, 0.72) };
    let ps = if mono { 0.22 } else { s.clamp(0.38, 0.85) }; let ds = if mono { 0.14 } else { (ps * 0.8).max(0.42) };
    let dl = |d: f32, l: f32| d + (l - d) * day; let role = |h: f32, sd: f32, ld: f32, sl: f32, ll: f32| hsl(h, dl(sd, sl), dl(ld, ll));
    let deep = { let f = |v: f32| if v <= 0.03928 { v / 12.92 } else { ((v + 0.055) / 1.055).powf(2.4) }; let mut l = 0.4; loop { if l <= 0.14 { break 0.14 } let c = hsl(hue, ds, l); if 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2]) < 0.115 { break l } l -= 0.02 } };
    let t = tint; let tc = 0.3 + 0.7 * tint; let k = |c: &str| hex(c).unwrap(); let al = |c: C, a: f32| [c[0], c[1], c[2], a];
    let primary = role(hue, ps, 0.78, ds, deep); let surface_c = role(hue, sat * t * 0.44, 0.132, sat * t * 0.6, 0.925); let high = role(hue, sat * t * 0.42, 0.172, sat * t * 0.55, 0.895); let surface_low = role(hue, sat * t * 0.44, 0.092, sat * t * 0.8, 0.972);
    M { light, sq, hue, sat, card_a, primary, ink_primary: role(hue, sat * 0.8, 0.12, sat, 0.985), primary_c: role(hue, sat * 0.8 * tc, 0.27, sat * 1.1 * tc, 0.85), ink_primary_c: role(hue, sat, 0.9, sat, 0.17),
        secondary_c: role(hue, sat * 0.62 * tc, 0.235, sat * 0.75 * tc, 0.86), ink_secondary_c: role(hue, sat * 0.9, 0.91, sat * 0.8, 0.17), tertiary: role(hue + 0.15, if mono { 0.3 } else { 0.58 }, 0.77, if mono { 0.2 } else { 0.45 }, 0.38),
        surface: role(hue, sat * t * 0.5, 0.062, sat * t * 0.75, 0.94), surface_low, surface_c, high, highest: role(hue, sat * t * 0.4, 0.22, sat * t * 0.5, 0.855), ink: role(hue, sat * t * 0.4, 0.93, sat * t * 0.4, 0.11), dim: role(hue, sat * t * 0.24, 0.74, sat * t * 0.24, 0.34),
        outline: role(hue, sat * t * 0.18, 0.57, sat * t * 0.18, 0.47), outline_v: role(hue, sat * t * 0.34, 0.27, sat * t * 0.34, 0.79), error: k(if light { "#BA1A1A" } else { "#FFB4AB" }), error_c: k(if light { "#FFDAD6" } else { "#93000A" }), ink_error_c: k(if light { "#410002" } else { "#FFDAD6" }),
        card: al(surface_c, card_a), card_hi: al(high, (card_a + 0.12).min(1.0)), stage_top: mix(high, primary, 0.14), stage_bottom: surface_low }
}
