//! The parts every page is made of: text, icons, shapes, buttons, switches, sliders, rows and sections.
//! Each one is the Rust twin of a QML file in quickshell/rice-settings, with the same numbers in it.
use crate::{anim::{Anims, Ease}, gfx::*, sys, text::{Kind, Laid, Text}, theme::{lighter, Prefs, M}};
use serde_json::Value;
use std::{collections::{HashMap, HashSet}, f32::consts::{PI, TAU}, sync::Arc};
use tiny_skia::{FillRule, LineCap, Path, PathBuilder, Stroke, Transform};

pub fn id(s: &str, n: usize) -> u64 { let mut h = 0xcbf29ce484222325u64 ^ (n as u64).wrapping_mul(0x9e3779b97f4a7c15); for b in s.bytes() { h = (h ^ b as u64).wrapping_mul(0x100000001b3) } h | 1 }
/// Qt puts the middle of an item on whole pixels
pub fn mid(room: f32, size: f32) -> f32 { let c = |v: f32| { let i = v as i32; ((i + (i & 1)) / 2) as f32 }; c(room) - c(size) }

#[derive(Default)]
pub struct Input { pub x: f32, pub y: f32, pub inside: bool, pub down: bool, pub hot: u64, pub held: u64, pub hit: u64, pub cursor: bool, pub text: bool, zones: Vec<(u64, [f32; 4], u8)> }
impl Input {
    pub fn at(&self) -> (u64, u8) { if !self.inside { return (0, 0) } self.zones.iter().rev().find(|z| self.x >= z.1[0] && self.x < z.1[2] && self.y >= z.1[1] && self.y < z.1[3]).map(|z| (z.0, z.2)).unwrap_or((0, 0)) }
}
#[derive(Clone, Copy, Default)]
pub struct Resp { pub hov: bool, pub down: bool, pub hit: bool }

pub struct Lang { pub code: String, table: HashMap<String, String>, back: HashMap<String, String> }
impl Lang {
    pub fn load(code: &str, dir: &std::path::Path) -> Self {
        let table: HashMap<String, String> = if code == "en" { HashMap::new() } else { std::fs::read_to_string(dir.join(format!("lang/{code}.json"))).ok().and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default() };
        let back = table.iter().map(|(k, v)| (v.clone(), k.clone())).collect(); Lang { code: code.into(), table, back }
    }
    pub fn t(&self, s: &str) -> String { self.table.get(s).cloned().unwrap_or_else(|| s.to_string()) }
    pub fn en(&self, s: &str) -> String { self.back.get(s).cloned().unwrap_or_else(|| s.to_string()) }
}

pub struct Ui {
    pub cv: Canvas, pub tx: Text, pub an: Anims, pub i: Input, pub m: M, pub p: Prefs, pub lang: Lang, masks: HashMap<u64, Arc<Mask>>, mbytes: usize,
    pub flow: f32, pub soon: f64, pub sfx: Sfx, pub over: bool, signs: HashMap<String, char>,
}
#[derive(Default)]
pub struct Sfx { on: bool, vol: f32, pack: String, off: HashSet<String>, last: HashMap<String, f64> }
impl Sfx { pub fn load() -> Self { let j = crate::theme::read("sfx.json"); let mut off = HashSet::new(); for k in ["click", "switch", "slider", "typing"] { if j[k] == Value::Bool(false) { off.insert(k.to_string()); } }
    Sfx { on: j["enabled"] != Value::Bool(false), vol: j["volume"].as_f64().unwrap_or(45.0) as f32, pack: j["pack"].as_str().unwrap_or("tap").into(), off, last: HashMap::new() } } }

pub fn outline(kind: &str, rot: f32, cx: f32, cy: f32, w: f32, h: f32) -> Option<Path> {
    let r0 = w.min(h) / 2.0 - 1.0; let mut b = PathBuilder::new(); let (sn, cs) = rot.to_radians().sin_cos();
    let mut pts: Vec<(f32, f32)> = vec![];
    let spike = |n: f32, x: f32| ((n * x / 2.0).sin()).asin().abs() * 2.0 / PI;
    let rad = |a: f32| -> Option<f32> { Some(match kind {
        "cookie" => 0.92 + 0.08 * (9.0 * a).cos(), "cookie4" => 0.86 + 0.14 * (4.0 * a).cos(), "cookie6" => 0.89 + 0.11 * (6.0 * a).cos(), "cookie7" => 0.9 + 0.1 * (7.0 * a - PI / 2.0).cos(), "cookie12" => 0.94 + 0.06 * (12.0 * a).cos(),
        "sun" => 0.95 + 0.05 * (16.0 * a).cos(), "verysunny" => 0.8 + 0.2 * ((1.0 + (8.0 * a).cos()) / 2.0).powf(1.6), "flower" => 0.8 + 0.2 * (4.0 * a).cos().abs().powf(0.7), "clover" => 0.7 + 0.3 * (2.0 * a + PI / 4.0).cos().abs().powf(0.55),
        "clover8" => 0.76 + 0.24 * (4.0 * a).cos().abs().powf(0.5), "puffy" => 0.86 + 0.14 * (3.0 * a).cos().abs().powf(0.45), "puffydiamond" => (0.84 + 0.16 * (6.0 * a).cos().abs().powf(0.5)) * (0.78 + 0.22 * (2.0 * a).cos().abs().powi(2)),
        "burst" => 1.0 - 0.3 * spike(12.0, a), "softburst" => 1.0 - 0.24 * spike(10.0, a).powf(0.6), "boom" => 1.0 - 0.36 * spike(16.0, a), "softboom" => 1.0 - 0.22 * spike(14.0, a).powf(0.55), "circle" => 1.0, _ => return None }) };
    let ngon = |n: usize, kx: f32, dy: f32| (0..n).map(|i| { let a = -PI / 2.0 + i as f32 * TAU / n as f32; (a.cos() * kx, a.sin() + dy) }).collect::<Vec<_>>();
    let poly: Option<Vec<(f32, f32)>> = match kind { "square" => Some(vec![(-0.86, -0.86), (0.86, -0.86), (0.86, 0.86), (-0.86, 0.86)]), "slanted" => Some(vec![(-0.6, -0.86), (0.96, -0.86), (0.6, 0.86), (-0.96, 0.86)]), "arrow" => Some(vec![(0.0, -1.0), (0.95, 0.9), (0.0, 0.45), (-0.95, 0.9)]),
        "triangle" => Some(vec![(0.0, -0.95), (0.98, 0.75), (-0.98, 0.75)]), "diamond" => Some(vec![(0.0, -1.0), (0.8, 0.0), (0.0, 1.0), (-0.8, 0.0)]), "gem" => Some(vec![(-0.5, -0.9), (0.5, -0.9), (1.0, 0.0), (0.5, 0.9), (-0.5, 0.9), (-1.0, 0.0)]),
        "pentagon" => Some(ngon(5, 1.0, 0.1)), "hexagon" => Some(ngon(6, 0.98, 0.0)), _ => None };
    let k = r0 / 100.0; // the shapes with arcs are drawn on a sheet of 200 x 200
    if rad(0.0).is_some() { for i in 0..240 { let a = i as f32 * TAU / 240.0; let r = r0 * rad(a).unwrap(); pts.push((r * a.cos(), r * a.sin())) } }
    else if let Some(q) = poly { let q: Vec<_> = q.iter().map(|p| (p.0 * r0, p.1 * r0)).collect(); round_poly(&q, 0.22, &mut pts) }
    else { let arc = |p: &mut Vec<(f32, f32)>, x: f32, y: f32, rx: f32, ry: f32, a0: f32, a1: f32| for i in 0..=40 { let a = a0 + (a1 - a0) * i as f32 / 40.0; p.push((x + rx * a.cos(), y + ry * a.sin())) }; let u = |v: f32| v * k;
        match kind {
            "oval" => arc(&mut pts, 0.0, 0.0, r0, r0 * 0.7, 0.0, TAU), "pill" => { let r = u(55.0); arc(&mut pts, r0 - r, 0.0, r, r, -PI / 2.0, PI / 2.0); arc(&mut pts, r - r0, 0.0, r, r, PI / 2.0, PI * 1.5) }
            "semicircle" => { let r = r0 * 0.98; arc(&mut pts, 0.0, r / 2.0, r, r, PI, TAU) }
            "arch" => { let r = u(84.0); let (t, b2, q) = (u(-88.0), u(88.0), r * 0.25); arc(&mut pts, 0.0, t + r, r, r, PI, TAU); arc(&mut pts, r - q, b2 - q, q, q, 0.0, PI / 2.0); arc(&mut pts, q - r, b2 - q, q, q, PI / 2.0, PI) }
            "fan" => { let r = u(184.0); let (ox, oy) = (-r / 2.0, r / 2.0); let q = r * 0.12; arc(&mut pts, ox, oy, r, r, -PI / 2.0, 0.0); arc(&mut pts, ox + q, oy - q, q, q, PI / 2.0, PI) }
            "bun" => { let (t, q, l, r, a, b2) = (r0 * 0.62, r0 * 0.28, -r0 * 0.9, r0 * 0.9, -r0 * 0.78, r0 * 0.78); arc(&mut pts, l + t, a + t, t, t, PI, PI * 1.5); arc(&mut pts, r - t, a + t, t, t, -PI / 2.0, 0.0); arc(&mut pts, r - q, b2 - q, q, q, 0.0, PI / 2.0); arc(&mut pts, l + q, b2 - q, q, q, PI / 2.0, PI) }
            "heart" => for i in 0..200 { let t = i as f32 / 200.0 * TAU; pts.push((16.0 * t.sin().powi(3) / 17.0 * r0, (-(13.0 * t.cos() - 5.0 * (2.0 * t).cos() - 2.0 * (3.0 * t).cos() - (4.0 * t).cos()) + 2.0) / 17.0 * r0)) },
            "ghostish" => { let r = u(84.0); let (t, b2) = (u(-90.0), u(84.0)); arc(&mut pts, 0.0, t + r, r, r, PI, TAU); for i in 0..=60 { let x = r - 2.0 * r * i as f32 / 60.0; pts.push((x, b2 - (i as f32 / 60.0 * PI * 3.0).sin().abs() * u(14.0))) } }
            "clamshell" => { let r = r0 * 0.98; for i in 0..=120 { let a = PI + i as f32 / 120.0 * PI; let q = r * (0.94 + 0.06 * (10.0 * (a - PI)).cos()); pts.push((q * a.cos(), r * 0.35 + q * a.sin())) } let q = r * 0.5; arc(&mut pts, r - q, r * 0.9 - q, q, q, 0.0, PI / 2.0); arc(&mut pts, q - r, r * 0.9 - q, q, q, PI / 2.0, PI) }
            "pixelcircle" | "pixeltriangle" => { let c = 2.0 * r0 / 9.0; for j in 0..9 { for i in 0..9 { let (p, q) = ((i as f32 + 0.5) / 9.0 * 2.0 - 1.0, (j as f32 + 0.5) / 9.0 * 2.0 - 1.0); if if kind == "pixelcircle" { p * p + q * q <= 0.9 } else { q > -0.85 && p.abs() <= (q + 0.95) / 1.9 && q < 0.95 } {
                let (x, y) = (-r0 + i as f32 * c, -r0 + j as f32 * c); for (n, d) in [(x, y), (x + c + 0.3, y), (x + c + 0.3, y + c + 0.3), (x, y + c + 0.3)].iter().enumerate() { let (px, py) = (cx + d.0 * cs - d.1 * sn, cy + d.0 * sn + d.1 * cs); if n == 0 { b.move_to(px, py) } else { b.line_to(px, py) } } b.close() } } } return b.finish() }
            _ => arc(&mut pts, 0.0, 0.0, r0, r0, 0.0, TAU) } }
    for (n, p) in pts.iter().enumerate() { let (x, y) = (cx + p.0 * cs - p.1 * sn, cy + p.0 * sn + p.1 * cs); if n == 0 { b.move_to(x, y) } else { b.line_to(x, y) } }
    b.close(); b.finish()
}
/// arcTo of the 2D canvas at every corner
fn round_poly(q: &[(f32, f32)], corner: f32, out: &mut Vec<(f32, f32)>) {
    let n = q.len(); let side = (0..n).map(|i| { let j = (i + 1) % n; (q[j].0 - q[i].0).hypot(q[j].1 - q[i].1) }).fold(f32::MAX, f32::min); let r = side * corner;
    for i in 0..n { let (p, a, b) = (q[i], q[(i + n - 1) % n], q[(i + 1) % n]); let un = |v: (f32, f32)| { let l = (v.0 - p.0).hypot(v.1 - p.1); ((v.0 - p.0) / l, (v.1 - p.1) / l) }; let (u, v) = (un(a), un(b));
        let half = ((u.0 * v.0 + u.1 * v.1).clamp(-1.0, 1.0)).acos() / 2.0; let d = r / half.tan(); let bis = { let s = (u.0 + v.0, u.1 + v.1); let l = s.0.hypot(s.1).max(1e-6); (s.0 / l, s.1 / l) }; let c = (p.0 + bis.0 * r / half.sin(), p.1 + bis.1 * r / half.sin());
        let (s, e) = ((p.0 + u.0 * d, p.1 + u.1 * d), (p.0 + v.0 * d, p.1 + v.1 * d)); let (a0, mut a1) = ((s.1 - c.1).atan2(s.0 - c.0), (e.1 - c.1).atan2(e.0 - c.0)); while a1 - a0 > PI { a1 -= TAU } while a1 - a0 < -PI { a1 += TAU }
        for k in 0..=10 { let t = a0 + (a1 - a0) * k as f32 / 10.0; out.push((c.0 + r * t.cos(), c.1 + r * t.sin())) } }
}

fn signs() -> HashMap<String, char> { let j: Value = serde_json::from_str(include_str!("data.json")).unwrap(); j["codes"].as_object().unwrap().iter().filter_map(|(k, v)| Some((k.clone(), char::from_u32(u32::from_str_radix(v.as_str()?, 16).ok()?)?))).collect() }
impl Ui {
    pub fn new(cv: Canvas, tx: Text, m: M, p: Prefs, lang: Lang) -> Self { Ui { cv, tx, an: Anims::default(), i: Input::default(), m, p, lang, masks: HashMap::new(), mbytes: 0, flow: 0.0, soon: 0.0, sfx: Sfx::load(), over: false, signs: signs() } }
    pub fn begin(&mut self) { self.i.zones.clear(); self.soon = 0.0; self.over = false }
    pub fn end(&mut self) { self.i.hit = 0; let (h, c) = self.i.at(); self.i.cursor = c == 1; self.i.text = c == 2; if self.i.held == 0 { if h != self.i.hot { self.an.busy = true } self.i.hot = h } }
    /// draw again in so many seconds
    pub fn again(&mut self, s: f64) { let t = self.an.now + s; if self.soon == 0.0 || t < self.soon { self.soon = t } }
    pub fn t(&self, s: &str) -> String { self.lang.t(s) }
    pub fn t1(&self, s: &str, a: &str) -> String { self.lang.t(s).replace("%1", a) }
    pub fn d(&self, ms: f32) -> f32 { (ms / self.p.speed).round() }
    pub fn springy(&self, over: f32) -> Ease { if self.p.bouncy() { Ease::OutBack(over * self.p.bounce) } else { Ease::OutCubic } }
    pub fn r(&self, v: f32) -> f32 { if self.m.sq { 0.0 } else { v } }
    pub fn rs(&self, v: f32) -> f32 { if self.m.sq { 0.0 } else { (v * self.p.corners).round() } }
    pub fn play(&mut self, ev: &str) {
        let s = &mut self.sfx; let kind = match ev { "switch-on" | "switch-off" => "switch", "slide" => "slider", "type" => "typing", _ => "click" }; if !s.on || s.vol <= 0.0 || s.off.contains(kind) { return }
        let gap = match ev { "slide" => 0.045, "type" => 0.03, "click" => 0.035, _ => 0.0 }; if self.an.now - s.last.get(ev).copied().unwrap_or(-9.0) < gap { return } s.last.insert(ev.into(), self.an.now);
        let f = crate::theme::home().join(".local/share/rice/sounds/sfx").join(&s.pack).join(format!("{ev}.wav"));
        sys::run(&["bash", "-c", "f=\"$1\"; v=\"$2\"; [ -f \"$f\" ] || exit 0; if command -v pw-play >/dev/null; then exec pw-play --media-role Event --volume \"$v\" \"$f\"; elif command -v paplay >/dev/null; then exec paplay --volume \"$(awk -v v=\"$v\" 'BEGIN{print int(v*65536)}')\" \"$f\"; fi", "_", &f.to_string_lossy(), &format!("{:.2}", s.vol / 100.0)]);
    }

    // ---------- the pointer ----------
    pub fn area(&mut self, id: u64, x: f32, y: f32, w: f32, h: f32, cur: u8) -> Resp {
        let (l, t) = self.cv.px(x, y); let (r, b) = self.cv.px(x + w, y + h); let c = self.cv.st.clip; let z = [l.max(c[0]), t.max(c[1]), r.min(c[2]), b.min(c[3])];
        if z[2] > z[0] && z[3] > z[1] { self.i.zones.push((id, z, cur)) }
        Resp { hov: self.i.hot == id, down: self.i.held == id && self.i.hot == id, hit: self.i.hit == id }
    }
    /// the pointer is somewhere over it, also over a button on it
    pub fn hover(&self, x: f32, y: f32, w: f32, h: f32) -> bool {
        if !self.i.inside || self.over { return false } let (l, t) = self.cv.px(x, y); let (r, b) = self.cv.px(x + w, y + h); let c = self.cv.st.clip; let (px, py) = (self.i.x, self.i.y);
        px >= l.max(c[0]) && px < r.min(c[2]) && py >= t.max(c[1]) && py < b.min(c[3])
    }
    pub fn local(&self) -> (f32, f32) { ((self.i.x - self.cv.st.ox) / self.cv.st.s, (self.i.y - self.cv.st.oy) / self.cv.st.s) }

    // ---------- letters and signs ----------
    pub fn get(&mut self, s: &str, k: Kind, px: f32, wt: u16) -> Arc<Laid> { let wt = if k == Kind::Title && self.p.emph { (wt + 100).clamp(600, 900) } else { wt }; self.tx.get(s, k, px, wt) }
    pub fn cut(&mut self, s: &str, k: Kind, px: f32, wt: u16, w: f32) -> Arc<Laid> { let wt = if k == Kind::Title && self.p.emph { (wt + 100).clamp(600, 900) } else { wt }; self.tx.cut(s, k, px, wt, w) }
    pub fn text(&mut self, s: &str, k: Kind, px: f32, wt: u16, x: f32, y: f32, w: f32, c: C) -> (f32, f32) { let l = self.cut(s, k, px, wt, w); self.cv.text(&l, x, y, c); (l.w, l.h) }
    pub fn icon_l(&mut self, name: &str, glyph: &str, size: f32) -> Arc<Laid> { if let (true, Some(c)) = (self.tx.symbols, self.signs.get(name).copied()) { self.tx.get(c.encode_utf8(&mut [0; 4]), Kind::Symbols, (size * 1.15).round(), 400) } else { self.tx.get(glyph, Kind::Icons, (size * 0.9).round(), 400) } }
    /// in the middle of a box
    #[allow(clippy::too_many_arguments)]
    pub fn icon(&mut self, name: &str, glyph: &str, size: f32, x: f32, y: f32, w: f32, h: f32, c: C) { let l = self.icon_l(name, glyph, size); self.cv.text(&l, x + mid(w, l.w), y + mid(h, l.h), c) }

    // ---------- shapes ----------
    fn keep(&mut self, k: u64, m: Mask) -> Arc<Mask> { if self.mbytes > 1_500_000 { self.masks.clear(); self.mbytes = 0 } self.mbytes += m.d.len(); let r = Arc::new(m); self.masks.insert(k, r.clone()); r }
    /// a path whose middle is at cx, cy of the window (in points); `make` gets it moved to where it lies on the mask
    fn path(&mut self, key: u64, cx: f32, cy: f32, half: f32, c: C, make: impl Fn(f32, f32, f32) -> Option<Path>) {
        let (px, py) = self.cv.px(cx, cy); let s = self.cv.st.s; let hw = (half * s).ceil() + 1.0; let (x0, y0) = ((px - hw).floor(), (py - hw).floor()); let (fx, fy) = (((px - x0) * 8.0).round() / 8.0, ((py - y0) * 8.0).round() / 8.0);
        let n = (hw * 2.0) as i32 + 2; if n < 2 || n > 1400 { return }
        let cl = self.cv.st.clip; if px + hw < cl[0] || px - hw > cl[2] || py + hw < cl[1] || py - hw > cl[3] { return }
        let mut k = key; for v in [fx, fy, s] { k = (k.rotate_left(7) ^ (v * 512.0) as u64).wrapping_mul(0x517cc1b727220a95) }
        let m = match self.masks.get(&k) { Some(m) => m.clone(), None => { let mut m = tiny_skia::Mask::new(n as u32, n as u32).unwrap(); if let Some(p) = make(fx, fy, s) { m.fill_path(&p, FillRule::Winding, true, Transform::identity()) } let d = m.data().to_vec(); self.keep(k, Mask { w: n, h: n, d }) } };
        self.cv.mask(&m, k, x0 as i32, y0 as i32, c);
    }
    pub fn blob(&mut self, kind: &str, x: f32, y: f32, w: f32, rot: f32, c: C) {
        if self.m.sq { let r = w / 2.0 - 1.0; self.cv.rect(x + w / 2.0 - r, y + w / 2.0 - r, 2.0 * r, 2.0 * r, 0.0, c); return }
        let rot = (rot * 4.0).round() / 4.0; self.path(id(kind, (w * 8.0) as usize) ^ ((rot * 4.0) as i64 as u64) << 20, x + w / 2.0, y + w / 2.0, w / 2.0, c, |px, py, s| outline(kind, rot, px, py, w * s, w * s))
    }
    /// a part of an ellipse as a line with round ends
    #[allow(clippy::too_many_arguments)]
    pub fn arc(&mut self, cx: f32, cy: f32, rx: f32, ry: f32, a0: f32, sweep: f32, wide: f32, rot: f32, c: C) {
        let key = [cx.fract(), rx, ry, a0, sweep, wide, rot].iter().fold(77u64, |k, v| (k.rotate_left(9) ^ (v * 64.0).round() as i64 as u64).wrapping_mul(0x517cc1b727220a95));
        self.path(key, cx, cy, rx.max(ry) + wide, c, |px, py, s| {
            let n = ((sweep.abs() / 360.0 * rx.max(ry) * s * 1.6) as usize).clamp(8, 200); let (sn, cs) = rot.to_radians().sin_cos(); let mut b = PathBuilder::new();
            for i in 0..=n { let a = (a0 + sweep * i as f32 / n as f32).to_radians(); let (x, y) = (rx * s * a.cos(), ry * s * a.sin()); let (x, y) = (px + x * cs - y * sn, py + x * sn + y * cs); if i == 0 { b.move_to(x, y) } else { b.line_to(x, y) } }
            if sweep.abs() >= 360.0 { b.close() }
            b.finish()?.stroke(&Stroke { width: wide * s, line_cap: LineCap::Round, ..Default::default() }, 1.0)
        })
    }
    /// a rounded square that is turned
    pub fn tilted(&mut self, cx: f32, cy: f32, w: f32, rad: f32, rot: f32, c: C) {
        let rot = (rot.rem_euclid(90.0) * 4.0).round() / 4.0; let key = id("tilted", (w * 16.0) as usize) ^ ((rot * 4.0) as u64) << 24 ^ ((rad * 8.0) as u64) << 40;
        self.path(key, cx, cy, w * 0.72, c, |px, py, s| { let h = w * s / 2.0; let q = [(-h, -h), (h, -h), (h, h), (-h, h)]; let mut o = vec![]; round_poly(&q, rad / w, &mut o); let (sn, cs) = rot.to_radians().sin_cos(); let mut b = PathBuilder::new();
            for (n, p) in o.iter().enumerate() { let (x, y) = (px + p.0 * cs - p.1 * sn, py + p.0 * sn + p.1 * cs); if n == 0 { b.move_to(x, y) } else { b.line_to(x, y) } } b.close(); b.finish() })
    }
    /// the wavy progress (WavyBar.qml)
    #[allow(clippy::too_many_arguments)]
    pub fn wavy(&mut self, x: f32, y: f32, w: f32, h: f32, value: f32, c: C, track: C) {
        let t = self.p.prog; let v = value.clamp(0.0, 1.0); let midy = y + h / 2.0; let end = ((w - t) * v).max(t);
        if end + t * 2.0 + 4.0 < w - t / 2.0 { let a = end + t * 2.0 + 4.0 - t / 2.0; self.cv.rect(x + a, midy - t / 2.0, w - a, t, t / 2.0, track); let r = (t / 2.0 - 0.5).max(1.5); self.cv.rect(x + w - t / 2.0 - r, midy - r, 2.0 * r, 2.0 * r, r, c) }
        let amp = if self.p.wavy { (h / 2.0 - t).min(4.0 + t * 0.4) * (PI * v).sin() * 1.15 } else { 0.0 }; let wl = 22.0 + t * 2.0;
        let ph = if self.p.wavy { if self.flow > 0.0 { self.again(0.016) } ((self.an.now / 1.4).fract() as f32 * TAU * 32.0).round() / 32.0 } else { 0.0 };
        let key = [w, end, amp, ph, t].iter().fold(78u64, |k, v| (k.rotate_left(9) ^ (v * 64.0).round() as i64 as u64).wrapping_mul(0x517cc1b727220a95));
        self.path(key, x + w / 2.0, midy, w / 2.0 + t, c, |px, py, s| { let mut b = PathBuilder::new(); let mut q = t / 2.0; let mut first = true; while q <= end { let (a, d) = (px + (q - w / 2.0) * s, py + amp * ((q / wl) * TAU - ph).sin() * s); if first { b.move_to(a, d); first = false } else { b.line_to(a, d) } q += 2.0 } if first { return None }
            b.line_to(px + (end - w / 2.0) * s, py + amp * ((end / wl) * TAU - ph).sin() * s); b.finish()?.stroke(&Stroke { width: t * s, line_cap: LineCap::Round, ..Default::default() }, 1.0) })
    }

    // ---------- Btn.qml ----------
    /// kind: 0 tonal, 1 filled. Gives back its width and whether it was pressed
    #[allow(clippy::too_many_arguments)]
    pub fn btn(&mut self, k: u64, x: f32, y: f32, text: &str, sym: &str, glyph: &str, kind: u8) -> (f32, bool) {
        let ink = if kind == 1 { self.m.ink_primary } else { self.m.ink_secondary_c }; let l = self.get(text, Kind::Main, 13.0, 500); let ic = if sym.is_empty() && glyph.is_empty() { None } else { Some(self.icon_l(sym, glyph, 16.0)) };
        let rw = l.w + ic.as_ref().map(|i| i.w + 8.0).unwrap_or(0.0); let w = (rw + 36.0).max(120.0); let r = self.area(k, x, y, w, 40.0, 1);
        let c = if kind == 1 { if r.hov { lighter(self.m.primary, 1.08) } else { self.m.primary } } else if r.hov { self.m.highest } else { self.m.secondary_c };
        let c = self.an.col(k ^ 0x100, c, 120.0, Ease::Lin); let rad = self.an.to(k ^ 0x200, if r.down { 12.0 } else { 20.0 }, 160.0, Ease::Lin) * self.p.corners; let z = self.an.to(k ^ 0x300, if r.down { 0.97 } else { 1.0 }, 90.0, Ease::Lin);
        self.cv.save(); self.cv.zoom(z, x + w / 2.0, y + 20.0); let rr = self.r(rad); self.cv.rect(x, y, w, 40.0, rr, c);
        let rh = ic.as_ref().map(|i| i.h).unwrap_or(0.0).max(l.h); let (mut px, py) = (x + mid(w, rw), y + mid(40.0, rh)); if let Some(i) = ic { self.cv.text(&i, px, py + mid(rh, i.h), ink); px += i.w + 8.0 } self.cv.text(&l, px, py + mid(rh, l.h), ink); self.cv.restore();
        if r.hit { self.play("click") } (w, r.hit)
    }
    // ---------- Tog.qml ----------
    pub fn tog(&mut self, k: u64, x: f32, y: f32, on: bool) -> bool {
        let r = self.area(k, x, y, 52.0, 32.0, 1); let m = self.m.clone(); let ic = self.p.icons; let c = self.an.col(k ^ 0x100, if on { m.primary } else { m.highest }, 180.0, Ease::Lin);
        let rr = self.r(16.0); if on { self.cv.rect(x, y, 52.0, 32.0, rr, c) } else { self.cv.border(x, y, 52.0, 32.0, rr, c, 2.0, m.outline) }
        let d0 = if r.down { 28.0 } else if on || ic { 24.0 } else { 16.0 }; let d = self.an.to(k ^ 0x200, d0, 200.0, Ease::OutCubic); let kx = if on { 52.0 - d0 - 4.0 } else if r.down { 2.0 } else if ic { 4.0 } else { 8.0 };
        let e = self.springy(1.7); let ms = self.d(if self.p.bouncy() { 380.0 } else { 260.0 }); let kx = self.an.to(k ^ 0x300, kx, ms, e); let kc = self.an.col(k ^ 0x400, if on { m.ink_primary } else { m.outline }, 180.0, Ease::Lin); let kr = self.r(d / 2.0);
        self.cv.rect(x + kx, y + mid(32.0, d), d, d, kr, kc);
        if ic { let o = self.an.to(k ^ 0x500, if on { 1.0 } else { 0.0 }, 160.0, Ease::Lin); let ky = y + mid(32.0, d); self.icon("check", "\u{f00c}", 14.0, x + kx, ky, d, d, a(m.primary, o)); self.icon("close", "\u{f00d}", 13.0, x + kx, ky, d, d, a(m.highest, 1.0 - o)) }
        if r.hit { self.play(if on { "switch-off" } else { "switch-on" }) } r.hit
    }
    // ---------- Slide.qml: gives back the value while it is dragged, and when it is let go ----------
    #[allow(clippy::too_many_arguments)]
    pub fn slide(&mut self, k: u64, x: f32, y: f32, from: f32, to: f32, step: f32, value: f32, drag: &mut Option<(u64, f32)>) -> (f32, bool) {
        let th = self.p.thick; let h = (30.0 * th).round().max(32.0); let m = self.m.clone(); let r = self.area(k, x, y, 200.0, h, 1); let held = self.i.held == k; let mut done = false; let mut shown = value;
        if held { let p = ((self.local().0 - x) / 200.0).clamp(0.0, 1.0); let v = ((from + p * (to - from)) / step).round() * step; if !matches!(drag, Some((d, o)) if *d == k && *o == v) { self.play("slide"); *drag = Some((k, v)) } shown = v }
        else if let Some((d, v)) = *drag { if d == k { *drag = None; shown = v; done = true } }
        let _ = r; let pos = if to > from { ((shown - from) / (to - from)).clamp(0.0, 1.0) } else { 0.0 }; let hx = 196.0 * pos; let hx = if held || done { self.an.jump(k ^ 0x100, hx) } else { self.an.to(k ^ 0x100, hx, 180.0, Ease::OutCubic) };
        let tr = (14.0 * th).round(); let ty = y + mid(h, tr); let rr = self.r(tr / 2.0); self.cv.rect(x, ty, (hx - 5.0).max(0.0), tr, rr, m.primary); let w2 = (200.0 - hx - 9.0).max(0.0); self.cv.rect(x + hx + 9.0, ty, w2, tr, rr, m.highest);
        if w2 > 14.0 { let q = self.r(2.0); self.cv.rect(x + 191.0, ty + mid(tr, 4.0), 4.0, 4.0, q, m.primary) }
        let hh = self.an.to(k ^ 0x200, (if held { 32.0f32 } else { 28.0 } * (th * 0.9).max(1.0)).round(), 120.0, Ease::Lin); let q = self.r(2.0); let hy = y + mid(h, hh); self.cv.rect(x + hx, hy, 4.0, hh, q, m.primary);
        if held { let s = if step.abs() >= 1.0 { format!("{}", shown.round()) } else { format!("{shown:.2}") }; let l = self.get(&s, Kind::Main, 11.0, 700); let bw = (l.w + 16.0).max(34.0); let q = self.r(13.0); let bx = x + hx + mid(4.0, bw); self.cv.rect(bx, hy - 34.0, bw, 26.0, q, m.ink); self.cv.text(&l, bx + mid(bw, l.w), hy - 34.0 + mid(26.0, l.h), m.surface) }
        (shown, done)
    }
    // ---------- Seg.qml ----------
    pub fn seg_w(&mut self, o: &[(String, String)], cur: &str) -> f32 { let mut w = 2.0 * (o.len().max(1) - 1) as f32; for (l, v) in o { let on = v == cur; w += self.get(l, Kind::Main, 13.0, if on { 600 } else { 400 }).w + if on { 40.0 } else { 28.0 } } w }
    pub fn seg(&mut self, k: u64, right: f32, y: f32, o: &[(String, String)], cur: &str) -> Option<String> {
        let m = self.m.clone(); let e = self.springy(1.4); let (d3, d26) = (self.d(300.0), self.d(260.0)); let mut ws = vec![];
        for (n, (l, v)) in o.iter().enumerate() { let on = v == cur; let w = self.get(l, Kind::Main, 13.0, if on { 600 } else { 400 }).w + if on { 40.0 } else { 28.0 }; ws.push(self.an.to(k ^ id("w", n), w, d3, e)) }
        let mut x = right - ws.iter().sum::<f32>() - 2.0 * (o.len().max(1) - 1) as f32; let mut out = None;
        for (n, (s, v)) in o.iter().enumerate() {
            let on = v == cur; let q = k ^ id("seg", n); let r = self.area(q, x, y, ws[n], 36.0, 1); let c = self.an.col(q ^ 0x100, if on { m.primary } else if r.hov { m.highest } else { m.high }, 160.0, Ease::Lin); let rad = self.an.to(q ^ 0x200, if on { 18.0 } else { 10.0 }, d26, e); let rr = self.r(rad); self.cv.rect(x, y, ws[n], 36.0, rr, c);
            let l = self.get(s, Kind::Main, 13.0, if on { 600 } else { 400 }); let ink = if on { m.ink_primary } else { m.ink };
            if on { let i = self.icon_l("check", "\u{f00c}", 14.0); let (rw, rh) = (i.w + 6.0 + l.w, i.h.max(l.h)); let (px, py) = (x + mid(ws[n], rw), y + mid(36.0, rh)); self.cv.text(&i, px, py + mid(rh, i.h), ink); self.cv.text(&l, px + i.w + 6.0, py + mid(rh, l.h), ink) } else { self.cv.text(&l, x + mid(ws[n], l.w), y + mid(36.0, l.h), ink) }
            if r.hit { self.play("click"); out = Some(v.clone()) } x += ws[n] + 2.0;
        }
        out
    }
}
impl Ui {
    /// the arrow of a fold on its way from one side to the other (letters are not turned); kind "v" points down
    pub fn turned(&mut self, kind: &str, cx: f32, cy: f32, size: f32, rot: f32, c: C) {
        let rot = (rot + if kind == "v" { 0.0 } else { -90.0 }).round(); let key = id("turned", size as usize) ^ ((rot + 720.0) as u64) << 32;
        self.path(key, cx, cy, size * 0.36, c, |px, py, s| { let (sn, cs) = rot.to_radians().sin_cos(); let mut b = PathBuilder::new(); for (n, p) in [(-0.219f32, -0.11f32), (0.0, 0.109), (0.219, -0.11)].iter().enumerate() { let (x, y) = (p.0 * size * s, p.1 * size * s); let (x, y) = (px + x * cs - y * sn, py + x * sn + y * cs); if n == 0 { b.move_to(x, y) } else { b.line_to(x, y) } } b.finish()?.stroke(&Stroke { width: size * 0.083 * s, line_cap: LineCap::Round, line_join: tiny_skia::LineJoin::Round, ..Default::default() }, 1.0) })
    }
}
