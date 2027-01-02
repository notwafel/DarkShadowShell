//! The picture. A frame is a list of things to draw; each square of the window remembers what was drawn in it, and only the
//! squares where something changed are painted again. Everything is worked out by the processor, no graphics driver is loaded.
use crate::text::{Laid, Text};
use std::sync::Arc;
use tiny_skia::{FillRule, Path, Transform};

pub type C = [f32; 4]; // red, green, blue, alpha (straight, 0..1)
pub const TILE: i32 = 32;
pub type Stops = Arc<Vec<(f32, C)>>;
pub fn stop_at(s: &[(f32, C)], t: f32) -> C { let n = s.len(); if n == 0 { return [0.0; 4] } if t <= s[0].0 { return s[0].1 } if t >= s[n - 1].0 { return s[n - 1].1 } for i in 1..n { if t <= s[i].0 { let (a, b) = (s[i - 1], s[i]); let k = if b.0 > a.0 { (t - a.0) / (b.0 - a.0) } else { 1.0 }; let (pa, pb) = (a.1[3], b.1[3]); let al = pa + (pb - pa) * k; if al <= 0.0 { return [0.0; 4] } let q = |i: usize| (a.1[i] * pa + (b.1[i] * pb - a.1[i] * pa) * k) / al; return [q(0), q(1), q(2), al] } } s[n - 1].1 }

pub struct Mask { pub w: i32, pub h: i32, pub d: Vec<u8> }
/// a picture, its colors multiplied with their alpha
pub struct Img { pub w: i32, pub h: i32, pub d: Vec<u32> }
#[derive(Clone)]
pub enum Paint { Flat(C), /// along a line in the window
    Line([f32; 4], Stops), /// around a point: window to circle, then distance
    Round([f32; 6], Stops) }
pub enum Cmd {
    Rect { r: [f32; 4], rad: [f32; 4], fill: C, to: Option<(Stops, bool)>, bw: f32, bc: C },
    Text { l: LaidPtr, x: f32, y: f32, s: f32, c: C, wide: f32, align: u8 },
    Mask { m: Arc<Mask>, x: i32, y: i32, p: Paint, op: f32 },
    /// a picture: `inv` goes from the window to its pixels; seen through a rounded shape in its own pixels
    Img { i: Arc<Img>, inv: [f32; 6], see: Option<([f32; 4], [f32; 4], [f32; 6])>, op: f32, exact: bool, tile: bool },
    /// a picture laid into the room: from the window to its pixels in nine numbers
    Far { i: Arc<Img>, inv: [f32; 9], op: f32 },
    Star { m: Arc<Mask>, x: i32, y: i32, c: C },
    Trail { hx: f32, hy: f32, dx: f32, dy: f32, len: f32, w: f32, on: f32, glow: C, big: bool, ph: f32 },
    Dust { g: Arc<Vec<f32>>, gw: i32, step: f32, c: C },
}
/// text that was laid out: made on the first thread, only read by the others
pub struct LaidPtr(pub std::rc::Rc<Laid>);
unsafe impl Send for LaidPtr {} unsafe impl Sync for LaidPtr {}
/// full: a part of the window that it covers for good, so nothing below has to be painted there
pub struct Item { cmd: Cmd, clip: [i32; 4], bb: [i32; 4], hash: u64, full: [i32; 4], /// a picture that is known square by square: its squares, and the number of this item without the picture
    fine: Option<(Fine, u64)> }
#[derive(Clone, Copy)]
pub struct St { pub m: Transform, pub op: f32, pub clip: [f32; 4] }
/// what every square of a picture shows (Canvas::tiles), by the number of the picture
pub type Fine = Arc<Vec<u64>>;
thread_local! { static FINE: std::cell::RefCell<(std::collections::HashMap<u64, (Fine, u32)>, u32)> = std::cell::RefCell::new(Default::default()); }
pub fn fine(key: u64) -> Option<Fine> { FINE.with(|f| { let mut f = f.borrow_mut(); let n = f.1; f.0.get_mut(&key).map(|v| { v.1 = n; v.0.clone() }) }) }
pub fn fine_is(key: u64, v: Fine) { FINE.with(|f| { let mut f = f.borrow_mut(); let n = f.1; f.0.insert(key, (v, n)); }) }
/// the squares that are not the same any more, as rectangles
pub fn changed(tiles: &[u64], old: &[u64], pw: i32, ph: i32) -> Vec<[i32; 4]> {
    let tw = (pw + TILE - 1) / TILE; let mut rects: Vec<[i32; 4]> = vec![];
    for ty in 0..(ph + TILE - 1) / TILE { let mut x = 0; while x < tw { let ch = |x: i32| old.get((ty * tw + x) as usize) != Some(&tiles[(ty * tw + x) as usize]); if !ch(x) { x += 1; continue } let a = x; while x < tw && ch(x) { x += 1 } let r = [a * TILE, ty * TILE, (x * TILE).min(pw), ((ty + 1) * TILE).min(ph)]; match rects.last_mut() { Some(l) if l[0] == r[0] && l[2] == r[2] && l[3] == r[1] => l[3] = r[3], _ => rects.push(r) } } } rects
}
#[derive(Default)]
pub struct Canvas { pub items: Vec<Item>, pub st: St, stack: Vec<St>, pub pw: i32, pub ph: i32, /// the next picture has no holes
    pub solid: bool, /// it is drawn in squares when it is bigger than it is (smooth: false); in the command its op has 2 more
    pub sharp: bool, /// its edges are clear: they need no smoothing
    pub bare: bool }
impl Default for St { fn default() -> Self { St { m: Transform::identity(), op: 1.0, clip: [0.0; 4] } } }

#[inline] pub fn hh(h: &mut u64, v: u64) { *h = (h.rotate_left(5) ^ v).wrapping_mul(0x517cc1b727220a95) }
#[inline] pub fn hf(h: &mut u64, v: f32) { hh(h, (v * 64.0).round() as i64 as u64) }
fn hc(h: &mut u64, c: C) { for v in c { hh(h, (v * 255.0 + 0.5) as u64) } }
/// the part a thing covers wholly: without its round corners and soft edges
fn full(c: &Cmd, solid: bool, clip: [i32; 4]) -> [i32; 4] {
    let within = |l: f32, t: f32, r: f32, b: f32| inter([l.ceil() as i32, t.ceil() as i32, r.floor() as i32, b.floor() as i32], clip); match c {
        Cmd::Rect { r, rad, fill, to: None, bw, bc } if fill[3] >= 0.999 => { let q = rad.iter().fold(0.0f32, |a, b| a.max(*b)); let e = if *bw > 0.0 && bc[3] < 0.999 { *bw } else { 0.0 }; if r[3] - r[1] >= r[2] - r[0] { within(r[0] + e, r[1] + q.max(e), r[2] - e, r[3] - q.max(e)) } else { within(r[0] + q.max(e), r[1] + e, r[2] - q.max(e), r[3] - e) } }
        Cmd::Img { i, inv, see, op, exact, tile: false } if solid && *op % 2.0 >= 0.999 && inv[1].abs() < 1e-6 && inv[3].abs() < 1e-6 && inv[0] > 0.0 && inv[4] > 0.0 => if *exact && see.is_none() { within(-inv[2], -inv[5], i.w as f32 - inv[2], i.h as f32 - inv[5]) } else { match see { Some((r, rad, m)) if m[1].abs() < 1e-6 && m[3].abs() < 1e-6 && m[0] > 0.0 && m[4] > 0.0 => { let q = rad[0]; within((r[0] + q - m[2]) / m[0] + 1.0, (r[1] - m[5]) / m[4] + 1.0, (r[0] + r[2] - q - m[2]) / m[0] - 1.0, (r[1] + r[3] - m[5]) / m[4] - 1.0) } _ => [0; 4] } },
        _ => [0; 4] }
}
fn inter(a: [i32; 4], b: [i32; 4]) -> [i32; 4] { [a[0].max(b[0]), a[1].max(b[1]), a[2].min(b[2]), a[3].min(b[3])] }
fn hs(h: &mut u64, s: &Stops) { for q in s.iter() { hf(h, q.0 * 16.0); hc(h, q.1) } }
pub fn map(m: &Transform, x: f32, y: f32) -> (f32, f32) { (m.sx * x + m.kx * y + m.tx, m.ky * x + m.sy * y + m.ty) }
pub fn arr(m: &Transform) -> [f32; 6] { [m.sx, m.kx, m.tx, m.ky, m.sy, m.ty] }
pub fn corners(m: &Transform, x: f32, y: f32, w: f32, h: f32) -> [f32; 4] { let p = [map(m, x, y), map(m, x + w, y), map(m, x, y + h), map(m, x + w, y + h)]; [p.iter().map(|q| q.0).fold(f32::MAX, f32::min), p.iter().map(|q| q.1).fold(f32::MAX, f32::min), p.iter().map(|q| q.0).fold(f32::MIN, f32::max), p.iter().map(|q| q.1).fold(f32::MIN, f32::max)] }
/// a rectangle with round corners as a path
pub fn rounded(x: f32, y: f32, w: f32, h: f32, r: [f32; 4]) -> Option<Path> { let mut p = tiny_skia::PathBuilder::new(); let k = 0.552_284_8; let (l, t, rr, b) = (x, y, x + w, y + h); let m = (w.min(h) / 2.0).max(0.0); let r = r.map(|v| v.clamp(0.0, m)); p.move_to(l + r[0], t); p.line_to(rr - r[1], t); p.cubic_to(rr - r[1] * (1.0 - k), t, rr, t + r[1] * (1.0 - k), rr, t + r[1]); p.line_to(rr, b - r[2]); p.cubic_to(rr, b - r[2] * (1.0 - k), rr - r[2] * (1.0 - k), b, rr - r[2], b); p.line_to(l + r[3], b); p.cubic_to(l + r[3] * (1.0 - k), b, l, b - r[3] * (1.0 - k), l, b - r[3]); p.line_to(l, t + r[0]); p.cubic_to(l, t + r[0] * (1.0 - k), l + r[0] * (1.0 - k), t, l + r[0], t); p.close(); p.finish() }

thread_local! { static SHAPES: std::cell::RefCell<(std::collections::HashMap<u64, (Arc<Mask>, i32, i32, u32)>, u32, usize)> = std::cell::RefCell::new(Default::default()); }
pub fn frame_begins() { SHAPES.with(|s| { let mut s = s.borrow_mut(); s.1 += 1; let n = s.1; if n % 60 == 0 { FINE.with(|f| { let mut f = f.borrow_mut(); f.1 += 1; let m = f.1; f.0.retain(|_, v| m - v.1 < 3) }) } if n % 60 == 0 || s.2 > 24_000_000 { s.0.retain(|_, v| n - v.3 < 60); s.2 = s.0.values().map(|v| v.0.d.len()).sum() } }) }
/// what a path covers, as a small picture and where it lies
pub fn cover(p: &Path, m: Transform, rule: FillRule, limit: [i32; 4]) -> Option<(Arc<Mask>, i32, i32, u64)> {
    let mut k = 9u64; for q in p.points() { let (x, y) = map(&m, q.x, q.y); hf(&mut k, x); hf(&mut k, y) } for v in p.verbs() { hh(&mut k, *v as u64) } hh(&mut k, rule as u64); for v in limit { hh(&mut k, v as u64) }
    if let Some(r) = SHAPES.with(|s| { let mut s = s.borrow_mut(); let n = s.1; s.0.get_mut(&k).map(|v| { v.3 = n; (v.0.clone(), v.1, v.2, k) }) }) { return Some(r) }
    let b = p.bounds(); let c = corners(&m, b.left(), b.top(), b.width(), b.height()); if !c.iter().all(|v| v.is_finite()) { return None } let bb = inter([c[0].floor().max(-1e6) as i32 - 1, c[1].floor().max(-1e6) as i32 - 1, c[2].ceil().min(1e6) as i32 + 1, c[3].ceil().min(1e6) as i32 + 1], limit); let (w, h) = (bb[2] - bb[0], bb[3] - bb[1]); if w <= 0 || h <= 0 { return None }
    let mut mk = tiny_skia::Mask::new(w as u32, h as u32)?; mk.fill_path(p, rule, true, m.post_translate(-bb[0] as f32, -bb[1] as f32)); let mk = Arc::new(Mask { w, h, d: mk.data().to_vec() }); SHAPES.with(|s| { let mut s = s.borrow_mut(); let n = s.1; s.2 += mk.d.len(); s.0.insert(k, (mk.clone(), bb[0], bb[1], n)); }); Some((mk, bb[0], bb[1], k))
}

impl Item {
    /// what one square of the window shows of this picture: the squares of the picture that lie under it
    fn within(&self, f: &(Fine, u64), tx: i32, ty: i32) -> u64 {
        let Cmd::Img { i, inv, exact, .. } = &self.cmd else { return self.hash }; let (tw, th) = ((i.w + TILE - 1) / TILE, (i.h + TILE - 1) / TILE); let e = if *exact { 0.0 } else { 1.5 };
        let at = |v: f32, n: i32| (v.floor() as i32).clamp(0, n * TILE - 1) / TILE; let (x0, x1) = ((tx * TILE).max(self.bb[0]) as f32, ((tx + 1) * TILE).min(self.bb[2]) as f32); let (y0, y1) = ((ty * TILE).max(self.bb[1]) as f32, ((ty + 1) * TILE).min(self.bb[3]) as f32);
        let (a, b) = (at(inv[0] * x0 + inv[2] - e, tw), at(inv[0] * x1 + inv[2] + e - 0.01, tw)); let (c, d) = (at(inv[4] * y0 + inv[5] - e, th), at(inv[4] * y1 + inv[5] + e - 0.01, th)); let mut h = f.1; for y in c..=d { for x in a..=b { hh(&mut h, f.0[(y * tw + x) as usize]) } } h
    }
}
impl Canvas {
    pub fn begin(&mut self, pw: i32, ph: i32, m: Transform) { self.items.clear(); self.stack.clear(); self.pw = pw; self.ph = ph; self.st = St { m, op: 1.0, clip: [0.0, 0.0, pw as f32, ph as f32] } }
    pub fn save(&mut self) { self.stack.push(self.st) }
    pub fn restore(&mut self) { if let Some(s) = self.stack.pop() { self.st = s } }
    /// only moved and evenly scaled: the scale
    pub fn even(&self) -> Option<f32> { let m = &self.st.m; if m.kx.abs() < 1e-5 && m.ky.abs() < 1e-5 && (m.sx - m.sy).abs() < 1e-4 * m.sx.abs().max(1e-3) && m.sx > 0.0 { Some(m.sx) } else { None } }
    pub fn upright(&self) -> bool { let m = &self.st.m; m.kx.abs() < 1e-5 && m.ky.abs() < 1e-5 && m.sx > 0.0 && m.sy > 0.0 }
    pub fn clip(&mut self, x: f32, y: f32, w: f32, h: f32) { let r = corners(&self.st.m, x, y, w, h); let c = self.st.clip; self.st.clip = [c[0].max(r[0]), c[1].max(r[1]), c[2].min(r[2]), c[3].min(r[3])] }
    pub fn hidden(&self) -> bool { let c = self.st.clip; c[2] <= c[0] || c[3] <= c[1] }
    fn limit(&self) -> [i32; 4] { let c = self.st.clip; [c[0].round() as i32, c[1].round() as i32, c[2].round() as i32, c[3].round() as i32] }
    fn push(&mut self, cmd: Cmd, bb: [f32; 4], hash: u64) { self.push_fine(cmd, bb, hash, None) }
    fn push_fine(&mut self, cmd: Cmd, bb: [f32; 4], mut hash: u64, mut fine: Option<(Fine, u64)>) { let clip = self.limit(); let bb = inter([bb[0].max(-1e6).floor() as i32, bb[1].max(-1e6).floor() as i32, bb[2].min(1e6).ceil() as i32, bb[3].min(1e6).ceil() as i32], clip); if bb[2] <= bb[0] || bb[3] <= bb[1] { return } for v in bb { hh(&mut hash, v as u64); if let Some(f) = &mut fine { hh(&mut f.1, v as u64) } } self.items.push(Item { full: full(&cmd, std::mem::take(&mut self.solid), clip), cmd, clip, bb, hash, fine }) }
    /// corners: top left, top right, bottom right, bottom left
    #[allow(clippy::too_many_arguments)]
    pub fn rect(&mut self, x: f32, y: f32, w: f32, h: f32, rad: [f32; 4], mut fill: C, mut to: Option<(Stops, bool)>, bw: f32, mut bc: C) {
        let o = self.st.op; fill[3] *= o; bc[3] *= o; if w <= 0.0 || h <= 0.0 || o < 0.002 || (fill[3] < 0.002 && (bw <= 0.0 || bc[3] < 0.002) && to.is_none()) { return }
        if let Some(t) = &mut to { if o < 0.999 { t.0 = Arc::new(t.0.iter().map(|q| (q.0, [q.1[0], q.1[1], q.1[2], q.1[3] * o])).collect()) } }
        // (pressed flat, its corners and its edge are not round and even any more)
        let flat = { let (p, q) = (self.st.m.sx.abs(), self.st.m.sy.abs()); (p - q).abs() > 0.08 * p.max(q) && (bw > 0.0 || rad.iter().any(|r| *r > 0.5)) };
        if flat || !self.upright() { return self.turned(x, y, w, h, rad, fill, to, bw, bc) }
        let c = corners(&self.st.m, x, y, w, h); let s = self.st.m.sx.min(self.st.m.sy); let m = ((c[2] - c[0]).min(c[3] - c[1])) / 2.0; let rad = rad.map(|v| (v * s).clamp(0.0, m)); let bw = (bw * s).min(m);
        let mut k = 1u64; for v in c { hf(&mut k, v) } for v in rad { hf(&mut k, v) } hc(&mut k, fill); hf(&mut k, bw); hc(&mut k, bc); if let Some(t) = &to { hs(&mut k, &t.0); hh(&mut k, t.1 as u64) }
        self.push(Cmd::Rect { r: c, rad, fill, to, bw, bc }, [c[0] - 1.0, c[1] - 1.0, c[2] + 1.0, c[3] + 1.0], k);
    }
    #[allow(clippy::too_many_arguments)]
    fn turned(&mut self, x: f32, y: f32, w: f32, h: f32, rad: [f32; 4], fill: C, to: Option<(Stops, bool)>, bw: f32, bc: C) {
        let op = std::mem::replace(&mut self.st.op, 1.0);
        if let Some(p) = rounded(x, y, w, h, rad) { let paint = match to { Some((s, side)) => { let (a, b) = (map(&self.st.m, x, y), if side { map(&self.st.m, x + w, y) } else { map(&self.st.m, x, y + h) }); Paint::Line([a.0, a.1, b.0, b.1], s) } None => Paint::Flat(fill) }; self.path(&p, FillRule::Winding, paint) }
        if bw > 0.0 { let mut b = tiny_skia::PathBuilder::new(); if let Some(p) = rounded(x, y, w, h, rad) { b.push_path(&p) } if w > 2.0 * bw && h > 2.0 * bw { if let Some(p) = rounded(x + bw, y + bw, w - 2.0 * bw, h - 2.0 * bw, rad.map(|r| (r - bw).max(0.0))) { b.push_path(&p) } } if let Some(p) = b.finish() { self.path(&p, FillRule::EvenOdd, Paint::Flat(bc)) } } self.st.op = op;
    }
    /// a path in the coordinates of the item; the gradient of `p` is in those of the window
    pub fn path(&mut self, path: &Path, rule: FillRule, p: Paint) {
        let op = self.st.op; if op < 0.002 || self.hidden() || matches!(p, Paint::Flat(c) if c[3] < 0.002) { return } let Some((m, x, y, key)) = cover(path, self.st.m, rule, self.limit()) else { return };
        let mut k = 3u64; hh(&mut k, key); hf(&mut k, op * 4.0); match &p { Paint::Flat(c) => hc(&mut k, *c), Paint::Line(l, s) => { for v in l { hf(&mut k, *v) } hs(&mut k, s) } Paint::Round(l, s) => { for v in l { hf(&mut k, *v * 16.0) } hs(&mut k, s) } }
        let bb = [x as f32, y as f32, (x + m.w) as f32, (y + m.h) as f32]; self.push(Cmd::Mask { m, x, y, p, op }, bb, k)
    }
    /// align: 1 left, 2 right, 4 the lines in the middle of `wide`
    pub fn text(&mut self, l: &std::rc::Rc<Laid>, x: f32, y: f32, wide: f32, align: u8, mut c: C, tx: &mut Text) {
        if l.empty || self.hidden() { return }
        let Some(s) = self.even() else { if tx.pictured(l) { return self.leaning(l, x, y, wide, align, c, tx) } if let Some(p) = tx.path(l, wide, align) { let m = self.st.m; self.st.m = m.pre_translate(x, y); let c = l.st[0].col.unwrap_or(c); self.path(&p, FillRule::Winding, Paint::Flat(c)); self.st.m = m } return };
        c[3] *= self.st.op; if c[3] < 0.004 { return } let (px, py) = map(&self.st.m, x, y);
        let mut k = 2u64; hh(&mut k, l.key); hf(&mut k, px); hf(&mut k, py); hf(&mut k, s * 16.0); hc(&mut k, c); hf(&mut k, wide); hh(&mut k, align as u64); let pad = 0.35 * l.lh * s; let left = match align { 1 | 8 => 0.0, 2 => (wide - l.w).min(0.0), _ => ((wide - l.w) / 2.0).min(0.0) } * s;
        self.push(Cmd::Text { l: LaidPtr(l.clone()), x: px, y: py, s, c, wide: wide * s, align }, [px + left - pad, py - pad, px + wide.max(l.w) * s + pad, py + l.h * s + pad], k)
    }
    /// emojis are pictures, they have no outline: written upright, and that is laid down turned
    fn leaning(&mut self, l: &std::rc::Rc<Laid>, x: f32, y: f32, wide: f32, align: u8, c: C, tx: &mut Text) {
        thread_local! { static UP: std::cell::RefCell<std::collections::HashMap<u64, Arc<Img>>> = std::cell::RefCell::new(Default::default()) }
        let m = self.st.m; let k = (m.sx * m.sx + m.ky * m.ky).sqrt().clamp(0.1, 8.0); let pad = l.lh * 0.35; let (w, h) = (l.w + 2.0 * pad, l.h + 2.0 * pad); let (pw, ph) = ((w * k).ceil().min(3000.0), (h * k).ceil().min(3000.0));
        let mut key = 0x7e7u64; hh(&mut key, l.key); hf(&mut key, k * 64.0); hc(&mut key, c); let had = UP.with(|u| u.borrow().get(&key).cloned());
        let im = had.unwrap_or_else(|| { let mut o = Canvas::default(); o.begin(pw as i32, ph as i32, Transform::from_scale(k, k)); o.text(l, pad, pad, l.w, 1, c, tx); let i = Arc::new(o.picture(tx)); UP.with(|u| { let mut u = u.borrow_mut(); if u.len() > 40 { u.clear() } u.insert(key, i.clone()); }); i });
        let left = match align { 1 | 8 => 0.0, 2 => wide - l.w, _ => (wide - l.w) / 2.0 }; self.img(&im, key, x + left - pad, y - pad, pw / k, ph / k, [0.0, 0.0, pw, ph], None, false)
    }
    /// a picture laid over x y w h of the item, `part` of it (in its pixels), seen through round corners
    #[allow(clippy::too_many_arguments)]
    pub fn img(&mut self, i: &Arc<Img>, key: u64, x: f32, y: f32, w: f32, h: f32, part: [f32; 4], see: Option<([f32; 4], f32)>, tile: bool) {
        let bare = std::mem::take(&mut self.bare); let solid = std::mem::take(&mut self.solid); let sharp = std::mem::take(&mut self.sharp); let op = self.st.op; if op < 0.002 || w <= 0.0 || h <= 0.0 || self.hidden() || i.w == 0 || i.h == 0 { return } let bb = corners(&self.st.m, x, y, w, h);
        let to = Transform::from_row(w / part[2], 0.0, 0.0, h / part[3], x - part[0] * w / part[2], y - part[1] * h / part[3]).post_concat(self.st.m); let Some(inv) = to.invert() else { return }; let mut inv = inv; let near = |a: f32, b: f32| (a - b).abs() < 0.02;
        // the same size as it is shown: every pixel goes to one pixel of the window
        let exact = !tile && self.upright() && near(to.sx, 1.0) && near(to.sy, 1.0) && (to.sx - 1.0).abs() * (i.w as f32) < 0.6 && (to.sy - 1.0).abs() * (i.h as f32) < 0.6; if exact { inv = Transform::from_translate(-to.tx.round(), -to.ty.round()) }
        let op = if sharp && !exact && !tile { op + 2.0 } else { op };
        let see2 = see.or(Some(([x, y, w, h], 0.0))).and_then(|(r, rad)| self.st.m.invert().map(|v| (r, [rad; 4], arr(&v)))); let plain = exact && see.is_none(); let mut base = 4u64; hf(&mut base, op * 4.0); for v in arr(&inv) { hf(&mut base, v * 64.0) } if let Some((r, q)) = see { for v in r { hf(&mut base, v) } hf(&mut base, q) } let mut k = base; hh(&mut k, key); let fine = if !tile && inv.kx.abs() < 1e-6 && inv.ky.abs() < 1e-6 && inv.sx > 0.0 && inv.sy > 0.0 { fine(key).filter(|f| f.len() == (((i.w + TILE - 1) / TILE) * ((i.h + TILE - 1) / TILE)) as usize).map(|f| (f, base)) } else { None };
        let bb = if plain { let (tx, ty) = (-inv.tx, -inv.ty); [bb[0].round().max(tx), bb[1].round().max(ty), bb[2].round().min(tx + i.w as f32), bb[3].round().min(ty + i.h as f32)] } else { bb };
        self.solid = solid; self.push_fine(Cmd::Img { i: i.clone(), inv: arr(&inv), see: if plain || bare && see.is_none() { None } else { see2 }, op, exact, tile }, bb, k, fine)
    }
    pub fn far(&mut self, i: &Arc<Img>, key: u64, inv: [f32; 9], bb: [f32; 4]) { let op = self.st.op; if op < 0.002 { return } let mut k = 6u64; hh(&mut k, key); hf(&mut k, op * 4.0); for (q, v) in inv.iter().enumerate() { hf(&mut k, *v * if q > 5 { 1e6 } else { 64.0 }) } self.push(Cmd::Far { i: i.clone(), inv, op }, bb, k) }
    pub fn raw(&mut self, cmd: Cmd, bb: [f32; 4], parts: &[f32]) { let mut k = 5u64; for p in parts { hf(&mut k, *p * 8.0) } self.push(cmd, bb, k) }
    /// something in it reaches the edge of it: it may go on behind that
    pub fn over_the_edge(&self) -> bool { self.items.iter().any(|i| i.bb[0] <= 0 || i.bb[1] <= 0 || i.bb[2] >= self.pw || i.bb[3] >= self.ph) }
    pub fn key(&self) -> u64 { let mut k = 77u64; for i in &self.items { hh(&mut k, i.hash) } hh(&mut k, (self.pw as u64) << 32 | self.ph as u64); k }

    /// what every square of the window shows, as a number
    pub fn tiles(&self) -> Vec<u64> {
        let (tw, th) = ((self.pw + TILE - 1) / TILE, (self.ph + TILE - 1) / TILE); let mut v = vec![0x9e3779b97f4a7c15u64; (tw * th) as usize];
        for i in &self.items { for ty in i.bb[1] / TILE..=(i.bb[3] - 1) / TILE { for tx in i.bb[0] / TILE..=(i.bb[2] - 1) / TILE { if tx < tw && ty < th { hh(&mut v[(ty * tw + tx) as usize], match &i.fine { Some(f) => i.within(f, tx, ty), None => i.hash }) } } } } v
    }
    /// paint one part of the window anew
    pub fn paint(&self, buf: &mut [u32], areas: &[[i32; 4]], tx: &mut Text) {
        tx.tidy(); let size: i32 = areas.iter().map(|a| (a[2] - a[0]) * (a[3] - a[1])).sum();
        // many pieces that are nearly all of it: one piece is less work
        let whole = areas.iter().fold([i32::MAX, i32::MAX, 0, 0], |b, a| [b[0].min(a[0]), b[1].min(a[1]), b[2].max(a[2]), b[3].max(a[3])]); let all = (whole[2] - whole[0]).max(0) as i64 * (whole[3] - whole[1]).max(0) as i64; let areas = if areas.len() > 6 && size as i64 * 20 > all * 13 { std::slice::from_ref(&whole) } else { areas }; let hits = |b: [i32; 4]| areas.iter().any(|a| b[0] < a[2] && a[0] < b[2] && b[1] < a[3] && a[1] < b[3]);
        for i in &self.items { if let Cmd::Text { l, x, y, s, wide, align, .. } = &i.cmd { if hits(i.bb) { tx.ready(&l.0, *x, *y, *s, *wide, *align) } } }
        let n = if size < 160_000 { 1 } else { crate::warp::cores().min(8) as i32 }; let w = self.pw as usize; struct T<'a>(&'a Text); unsafe impl Sync for T<'_> {} let tx = T(tx);
        if n < 2 { for a in areas { self.part(buf, 0, *a, tx.0) } return }
        // bands of the window, one after another to whoever is free
        let high = 48; let bands: std::sync::Mutex<Vec<(i32, &mut [u32])>> = std::sync::Mutex::new(buf.chunks_mut(w * high).enumerate().map(|(i, b)| (i as i32 * high as i32, b)).collect()); let tx = &tx;
        let work = move |me: &Canvas, bands: &std::sync::Mutex<Vec<(i32, &mut [u32])>>| loop { let tx: &T = tx; let Some((top, b)) = bands.lock().unwrap().pop() else { break }; let end = top + (b.len() / w) as i32; for a in areas { let c = [a[0], a[1].max(top), a[2], a[3].min(end)]; if c[1] < c[3] { me.part(b, top, c, tx.0) } } };
        std::thread::scope(|s| { for _ in 1..n { s.spawn(|| work(self, &bands)); } work(self, &bands) });
    }
    /// `buf` begins with line `top` of the window
    fn part(&self, buf: &mut [u32], top: i32, area: [i32; 4], tx: &Text) {
        // the same lines twice: once more for processors that work on eight pixels at a time
        #[cfg(target_arch = "x86_64")]
        { #[target_feature(enable = "avx2,bmi2,fma")] unsafe fn wide(me: &Canvas, buf: &mut [u32], top: i32, area: [i32; 4], tx: &Text) { me.lines(buf, top, area, tx) }
          if std::arch::is_x86_feature_detected!("avx2") && std::arch::is_x86_feature_detected!("bmi2") && std::arch::is_x86_feature_detected!("fma") { return unsafe { wide(self, buf, top, area, tx) } } }
        self.lines(buf, top, area, tx)
    }
    #[inline(always)]
    fn lines(&self, buf: &mut [u32], top: i32, area: [i32; 4], tx: &Text) {
        let w = self.pw as usize; let up = top as usize;
        for y in area[1]..area[3] { let o = (y as usize - up) * w; buf[o + area[0] as usize..o + area[2] as usize].fill(0) }
        let solid: Vec<(usize, [i32; 4])> = self.items.iter().enumerate().map(|(n, i)| (n, inter(i.full, area))).filter(|(_, f)| f[2] - f[0] > 15 && f[3] - f[1] > 7).collect();
        for (n, i) in self.items.iter().enumerate() {
            let mut c = inter(inter(i.bb, area), i.clip); if c[2] <= c[0] || c[3] <= c[1] { continue }
            // what something above hides is left out
            for (_, f) in solid.iter().filter(|s| s.0 > n) { if f[1] <= c[1] && f[3] >= c[3] { if f[0] <= c[0] && f[2] > c[0] { c[0] = f[2] } if f[2] >= c[2] && f[0] < c[2] { c[2] = f[0] } } else if f[0] <= c[0] && f[2] >= c[2] { if f[1] <= c[1] && f[3] > c[1] { c[1] = f[3] } if f[3] >= c[3] && f[1] < c[3] { c[3] = f[1] } } if c[2] <= c[0] || c[3] <= c[1] { break } } if c[2] <= c[0] || c[3] <= c[1] { continue }
            match &i.cmd {
                Cmd::Rect { r, rad, fill, to, bw, bc } => rect(buf, up, w, c, *r, *rad, *fill, to.as_ref(), *bw, *bc),
                Cmd::Text { l, x, y, s, c: col, wide, align } => tx.paint(buf, up, w, c, &l.0, *x, *y, *s, *col, *wide, *align),
                Cmd::Mask { m, x, y, p, op } => masked(buf, up, w, c, m, *x, *y, p, *op),
                Cmd::Img { i: im, inv, see, op, exact, tile } => image(buf, up, w, c, im, inv, see.as_ref(), *op, *exact, *tile),
                Cmd::Far { i: im, inv: m, op } => far(buf, up, w, c, im, m, *op),
                Cmd::Star { m, x, y, c: col } => { let k = [col[0], col[1], col[2]].map(|v| (v.clamp(0.0, 1.0) * 256.0) as u32);
                    for yy in c[1]..c[3] { let o = ((yy - y) * m.w - x) as isize; let row = &mut buf[(yy as usize - up) * w + c[0] as usize..(yy as usize - up) * w + c[2] as usize];
                        for (xx, p) in (c[0]..c[2]).zip(row) { let v = m.d[(o + xx as isize) as usize] as u32; if v > 0 { add(p, [(v * k[0] + 128) >> 8, (v * k[1] + 128) >> 8, (v * k[2] + 128) >> 8]) } } } }
                Cmd::Trail { hx, hy, dx, dy, len, w: tw, on, glow, big, ph } => trail(buf, up, w, c, *ph, [*hx, *hy], [*dx, *dy], *len, *tw, *on, *glow, *big),
                Cmd::Dust { g, gw, step, c: col } => dust(buf, up, w, c, g, *gw, *step, *col),
            }
        }
    }
    /// all of it as a picture of its own
    pub fn picture(&self, tx: &mut Text) -> Img { let mut d = vec![0u32; (self.pw * self.ph).max(0) as usize]; if !d.is_empty() { self.paint(&mut d, &[[0, 0, self.pw, self.ph]], tx) } Img { w: self.pw, h: self.ph, d } }
}
#[allow(clippy::too_many_arguments)]
#[inline(always)] fn masked(buf: &mut [u32], up: usize, w: usize, c: [i32; 4], m: &Mask, x: i32, y: i32, p: &Paint, op: f32) {
    let ko = (op * 256.0) as u32;
    if let Paint::Flat(col) = p { let p = prem([col[0], col[1], col[2], col[3] * op]); for yy in c[1]..c[3] { let row = ((yy - y) * m.w) as usize; for xx in c[0]..c[2] { let v = m.d[row + (xx - x) as usize]; if v > 0 { let d = &mut buf[(yy as usize - up) * w + xx as usize]; *d = over(*d, p, v as u32) } } } return }
    let (st, f): (&Stops, Box<dyn Fn(f32, f32) -> f32>) = match p { Paint::Line(l, s) => { let (dx, dy) = (l[2] - l[0], l[3] - l[1]); let q = (dx * dx + dy * dy).max(1e-6); let l = *l; (s, Box::new(move |x, y| ((x - l[0]) * dx + (y - l[1]) * dy) / q)) } Paint::Round(l, s) => { let l = *l; (s, Box::new(move |x, y| { let (u, v) = (l[0] * x + l[1] * y + l[2], l[3] * x + l[4] * y + l[5]); (u * u + v * v).sqrt() })) } _ => return };
    let lut: Vec<[u32; 4]> = (0..256).map(|i| prem(stop_at(st, i as f32 / 255.0))).collect();
    for yy in c[1]..c[3] { let row = ((yy - y) * m.w) as usize; for xx in c[0]..c[2] { let v = m.d[row + (xx - x) as usize] as u32; if v > 0 { let t = f(xx as f32 + 0.5, yy as f32 + 0.5); let col = lut[(t.clamp(0.0, 1.0) * 255.0 + 0.5) as usize]; let d = &mut buf[(yy as usize - up) * w + xx as usize]; *d = over(*d, col, (v * ko) >> 8) } } }
}
#[inline(always)] fn far(buf: &mut [u32], up: usize, w: usize, c: [i32; 4], im: &Img, m: &[f32; 9], op: f32) {
    let k = (op.clamp(0.0, 1.0) * 255.0 + 0.5) as u32; let (iw, ih) = (im.w, im.h); let at = |x: i32, y: i32| if x < 0 || y < 0 || x >= iw || y >= ih { 0 } else { im.d[(y * iw + x) as usize] };
    // turned around an upright line only: a column of the window stays a column of the picture, so its numbers are worked out once
    if m[1].abs() < 1e-5 && m[7].abs() < 1e-7 { let cols: Vec<(i32, u32, f32, f32)> = (c[0]..c[2]).map(|x| { let px = x as f32 + 0.5; let q = 1.0 / (m[6] * px + m[8]); let u = (m[0] * px + m[2]) * q - 0.5; if !(u > -1.0 && u < iw as f32) { return (i32::MIN, 0, 0.0, 0.0) } let i = (u + 1.0) as i32 - 1; (i, ((u - i as f32) * 256.0) as u32, (m[3] * px + m[5]) * q - 0.5, m[4] * q) }).collect();
        for y in c[1]..c[3] { let py = y as f32 + 0.5; let row = &mut buf[(y as usize - up) * w + c[0] as usize..(y as usize - up) * w + c[2] as usize]; for (&(ix, a, v0, dv), d) in cols.iter().zip(row) { let v = v0 + dv * py; if ix == i32::MIN || !(v > -1.0 && v < ih as f32) { continue } let iy = (v + 1.0) as i32 - 1; let b = ((v - iy as f32) * 256.0) as u32;
            let s = if ix >= 0 && iy >= 0 && ix + 1 < iw && iy + 1 < ih { let o = (iy * iw + ix) as usize; let n = o + iw as usize; let (p, q) = (&im.d[o..o + 2], &im.d[n..n + 2]); mix4(p[0], p[1], q[0], q[1], a, b) } else { mix4(at(ix, iy), at(ix + 1, iy), at(ix, iy + 1), at(ix + 1, iy + 1), a, b) }; if s >> 24 == 255 && k == 255 { *d = s } else if s >> 24 > 0 { lay(d, s, k) } } } return }
    for y in c[1]..c[3] { let py = y as f32 + 0.5; let row = &mut buf[(y as usize - up) * w + c[0] as usize..(y as usize - up) * w + c[2] as usize]; let (u0, v0, w0) = (m[1] * py + m[2], m[4] * py + m[5], m[7] * py + m[8]);
        for (x, d) in (c[0]..c[2]).zip(row) { let px = x as f32 + 0.5; let q = 1.0 / (m[6] * px + w0); let (u, v) = ((m[0] * px + u0) * q - 0.5, (m[3] * px + v0) * q - 0.5); if !(u > -1.0 && v > -1.0 && u < iw as f32 && v < ih as f32) { continue }
            let (ix, iy) = ((u + 1.0) as i32 - 1, (v + 1.0) as i32 - 1); let (a, b) = (((u - ix as f32) * 256.0) as u32, ((v - iy as f32) * 256.0) as u32);
            let s = if ix >= 0 && iy >= 0 && ix + 1 < iw && iy + 1 < ih { let o = (iy * iw + ix) as usize; let n = o + iw as usize; mix4(im.d[o], im.d[o + 1], im.d[n], im.d[n + 1], a, b) } else { mix4(at(ix, iy), at(ix + 1, iy), at(ix, iy + 1), at(ix + 1, iy + 1), a, b) }; if s >> 24 > 0 { lay(d, s, k) } } }
}
#[allow(clippy::too_many_arguments)]
#[inline(always)] fn image(buf: &mut [u32], up: usize, w: usize, c: [i32; 4], im: &Img, inv: &[f32; 6], see: Option<&([f32; 4], [f32; 4], [f32; 6])>, op: f32, exact: bool, tile: bool) {
    let sharp = op >= 2.0; let op = if sharp { op - 2.0 } else { op }; let near = |f: u32| if !sharp { f } else if f >= 128 { 256 } else { 0 };
    let k0 = (op.clamp(0.0, 1.0) * 255.0 + 0.5) as u32;
    if exact { if see.is_none() { let (ox, oy) = (inv[2] as i32, inv[5] as i32); for y in c[1]..c[3] { let sy = y + oy; if sy < 0 || sy >= im.h { continue } let (a, b) = (c[0].max(-ox), c[2].min(im.w - ox)); if a >= b { continue } let src = &im.d[(sy * im.w + a + ox) as usize..][..(b - a) as usize]; let dst = &mut buf[(y as usize - up) * w + a as usize..][..(b - a) as usize]; line(dst, src, k0) } return } }
    // turned, with nothing around it: straight through the picture
    if see.is_none() && !tile && im.w > 1 && im.h > 1 { let (iw, ih) = (im.w, im.h); let out = |x: i32, y: i32| if x < 0 || y < 0 || x >= iw || y >= ih { 0 } else { im.d[(y * iw + x) as usize] }; let one = 65536.0f32; let (du, dv) = ((inv[0] * one) as i64, (inv[3] * one) as i64);
        for y in c[1]..c[3] { let py = y as f32 + 0.5; let (u0, v0) = (inv[0] * (c[0] as f32 + 0.5) + inv[1] * py + inv[2] - 0.5, inv[3] * (c[0] as f32 + 0.5) + inv[4] * py + inv[5] - 0.5); let n = (c[2] - c[0]) as f32;
            // the part of the line that meets the picture at all
            let (mut a, mut b) = (0.0f32, n); for (s, d, top) in [(u0, inv[0], iw as f32), (v0, inv[3], ih as f32)] { if d.abs() < 1e-7 { if s <= -1.0 || s >= top { b = a } } else { let (p, q) = ((-1.0 - s) / d, (top - s) / d); a = a.max(p.min(q)); b = b.min(p.max(q)) } } if b <= a { continue }
            let (a, b) = ((a.floor() as i32).max(0), (b.ceil() as i32 + 1).min(c[2] - c[0])); let (mut u, mut v) = (((u0 + inv[0] * a as f32) * one) as i64, ((v0 + inv[3] * a as f32) * one) as i64); let o = (y as usize - up) * w + c[0] as usize;
            for d in &mut buf[o + a as usize..o + b as usize] { let (ix, iy) = ((u >> 16) as i32, (v >> 16) as i32); let (fu, fv) = ((u >> 8 & 255) as u32, (v >> 8 & 255) as u32); let s = if (ix as u32) < (iw - 1) as u32 && (iy as u32) < (ih - 1) as u32 { let q = (iy * iw + ix) as usize; let r = &im.d[q..q + iw as usize + 2]; mix4(r[0], r[1], r[iw as usize], r[iw as usize + 1], fu, fv) } else { mix4(out(ix, iy), out(ix + 1, iy), out(ix, iy + 1), out(ix + 1, iy + 1), fu, fv) }; if s != 0 { lay(d, s, k0) } u += du; v += dv } } return }
    let sc = see.map(|(r, rad, m)| { let k = 1.0 / (m[0] * m[4] - m[1] * m[3]).abs().sqrt().max(1e-6); (Shape::new([r[0] * k, r[1] * k, (r[0] + r[2]) * k, (r[1] + r[3]) * k], rad.map(|q| (q * k).min(r[2].min(r[3]) * k / 2.0))), *m, k) });
    let at = |x: i32, y: i32| -> [u32; 4] { if tile { split(im.d[(y.rem_euclid(im.h) * im.w + x.rem_euclid(im.w)) as usize]) } else { split(im.d[(y.clamp(0, im.h - 1) * im.w + x.clamp(0, im.w - 1)) as usize]) } };
    let up_ = sc.as_ref().is_none_or(|s| s.1[1].abs() < 1e-6 && s.1[3].abs() < 1e-6 && s.1[0] > 0.0); let same = exact && !tile && up_; let plain = !exact && up_ && inv[1].abs() < 1e-6 && inv[3].abs() < 1e-6 && im.w > 1 && im.h > 1;
    let turns: Vec<(u32, u32, u32)> = if plain && tile { (c[0]..c[2]).map(|x| { let u = inv[0] * (x as f32 + 0.5) + inv[2] - 0.5; let f = u.floor(); let i = (f as i32).rem_euclid(im.w); (i as u32, if i + 1 == im.w { 0 } else { i as u32 + 1 }, ((u - f) * 256.0) as u32) }).collect() } else { vec![] };
    let cols: Vec<(u32, u32)> = if plain && !tile { (c[0]..c[2]).map(|x| { let u = (inv[0] * (x as f32 + 0.5) + inv[2] - 0.5).clamp(0.0, im.w as f32 - 1.0); let i = (u as i32).min(im.w - 2); (i as u32, near(((u - i as f32) * 256.0) as u32)) }).collect() } else { vec![] };
    struct Held(i32, i32, Vec<u32>, Vec<u32>); impl Held { fn swap(&mut self) { std::mem::swap(&mut self.0, &mut self.1); std::mem::swap(&mut self.2, &mut self.3) } } let mut held = Held(-9, -9, vec![], vec![]);
    for y in c[1]..c[3] { let mut skip = (0, 0);
        if plain || same { let py = y as f32 + 0.5; let (l, r) = match &sc { Some((s, m, q)) => { let yy = (m[4] * py + m[5]) * q; let (l, r) = s.inner(yy); (((l + 0.5) / q - m[2]) / m[0] - 0.5, ((r - 0.5) / q - m[2]) / m[0] - 0.5) } None => (c[0] as f32, c[2] as f32) }; let (a, b) = ((l.ceil().max(c[0] as f32)) as i32, ((r.floor() + 1.0).min(c[2] as f32)) as i32);
            if same { let (ox, sy) = (inv[2] as i32, y + inv[5] as i32); let (a, b) = (a.max(-ox), b.min(im.w - ox)); if b > a && sy >= 0 && sy < im.h { skip = (a, b); line(&mut buf[(y as usize - up) * w + a as usize..(y as usize - up) * w + b as usize], &im.d[(sy * im.w + a + ox) as usize..][..(b - a) as usize], k0) }
            } else if b > a && tile { skip = (a, b); let v = inv[4] * py + inv[5] - 0.5; let f = v.floor(); let j = (f as i32).rem_euclid(im.h) as usize; let fv = ((v - f) * 256.0) as u32; let iw = im.w as usize; let (r0, r1) = (&im.d[j * iw..][..iw], &im.d[(if j + 1 == im.h as usize { 0 } else { j + 1 }) * iw..][..iw]); let row = &mut buf[(y as usize - up) * w + a as usize..(y as usize - up) * w + b as usize];
                // (most of a picture that repeats is empty: snow)
                for (d, &(i, n, fu)) in row.iter_mut().zip(&turns[(a - c[0]) as usize..]) { let (p, q, r, t) = (r0[i as usize], r0[n as usize], r1[i as usize], r1[n as usize]); if p | q | r | t != 0 { lay(d, mix4(p, q, r, t, fu, fv), k0) } }
            } else if b > a { skip = (a, b); let v = (inv[4] * py + inv[5] - 0.5).clamp(0.0, im.h as f32 - 1.0); let j = (v as i32).min(im.h - 2); let fv = near(((v - j as f32) * 256.0) as u32); let iw = im.w as usize; let row = &mut buf[(y as usize - up) * w + a as usize..(y as usize - up) * w + b as usize];
                // a line of the picture is stretched once, and serves as long as it is one of the two around y
                if held.1 == j { held.swap() } for (n, (l, h)) in [(&mut held.2, &mut held.0), (&mut held.3, &mut held.1)].into_iter().enumerate() { let j = j + n as i32; if *h != j { *h = j; let r = &im.d[j as usize * iw..][..iw]; l.resize(cols.len(), 0); for (o, &(i, fu)) in l.iter_mut().zip(&cols) { let i = (i as usize).min(iw - 2); *o = mix(r[i], r[i + 1], fu) } } }
                let (p, q) = (&held.2[(a - c[0]) as usize..][..row.len()], &held.3[(a - c[0]) as usize..][..row.len()]); if k0 >= 255 { for ((d, p), q) in row.iter_mut().zip(p).zip(q) { *d = lays(*d, mix(*p, *q, fv)) } } else { for ((d, p), q) in row.iter_mut().zip(p).zip(q) { lay(d, mix(*p, *q, fv), k0) } } } }
        let mut x = c[0] - 1; loop { x += 1; if x == skip.0 && skip.1 > skip.0 { x = skip.1 } if x >= c[2] { break }
        let (px, py) = (x as f32 + 0.5, y as f32 + 0.5); let mut k = k0;
        if let Some((s, m, q)) = &sc { let v = s.cov_at((m[0] * px + m[1] * py + m[2]) * q, (m[3] * px + m[4] * py + m[5]) * q); if v <= 0.0 { continue } k = (v * op * 255.0 + 0.5) as u32 }
        let (u, v) = (inv[0] * px + inv[1] * py + inv[2] - 0.5, inv[3] * px + inv[4] * py + inv[5] - 0.5); let (fu, fv) = (u.floor(), v.floor()); let (a, b) = (near(((u - fu) * 256.0) as u32), near(((v - fv) * 256.0) as u32)); let (ix, iy) = (fu as i32, fv as i32);
        let s = if exact { at((px + inv[2]) as i32, (py + inv[5]) as i32) } else if a == 0 && b == 0 { at(ix, iy) } else { let (p, q, r, t) = (at(ix, iy), at(ix + 1, iy), at(ix, iy + 1), at(ix + 1, iy + 1)); std::array::from_fn(|i| ((p[i] * (256 - a) + q[i] * a) * (256 - b) + (r[i] * (256 - a) + t[i] * a) * b + 32768) >> 16) };
        if s[3] > 0 { let d = &mut buf[(y as usize - up) * w + x as usize]; *d = over(*d, s, k) }
    } }
}

/// between two pixels, a of 256 on the way; all four parts at once
#[inline(always)] fn mix(p: u32, q: u32, a: u32) -> u32 { let (b, m) = (256 - a, 0x00ff00ff); (((p & m) * b + (q & m) * a + 0x00800080) >> 8 & m) | (((p >> 8 & m) * b + (q >> 8 & m) * a + 0x00800080) & !m) }
#[inline(always)] fn mix4(p: u32, q: u32, r: u32, t: u32, a: u32, b: u32) -> u32 { mix(mix(p, q, a), mix(r, t, a), b) }
/// the same as `over`, two parts at a time
#[inline(always)] fn lay(d: &mut u32, s: u32, k: u32) {
    let m = 0x00ff00ffu32; let s = if k >= 255 { s } else { let rb = (s & m) * k + 0x00800080; let ag = (s >> 8 & m) * k + 0x00800080; ((rb + (rb >> 8 & m)) >> 8 & m) | ((ag + (ag >> 8 & m)) & !m) }; let n = 255 - (s >> 24); if n == 0 { *d = s; return } if n == 255 { return }
    let rb = (*d & m) * n + 0x00800080; let ag = (*d >> 8 & m) * n + 0x00800080; *d = s.wrapping_add(((rb + (rb >> 8 & m)) >> 8 & m) | ((ag + (ag >> 8 & m)) & !m))
}
/// the same for a pixel that is not made fainter, without a question in it: eight at a time
#[inline(always)] fn lays(d: u32, s: u32) -> u32 { let m = 0x00ff00ffu32; let n = 255 - (s >> 24); let rb = (d & m) * n + 0x00800080; let ag = (d >> 8 & m) * n + 0x00800080; s.wrapping_add(((rb + (rb >> 8 & m)) >> 8 & m) | ((ag + (ag >> 8 & m)) & !m)) }
#[inline(always)] fn line(dst: &mut [u32], src: &[u32], k: u32) { if k >= 255 { for (d, s) in dst.iter_mut().zip(src) { *d = lays(*d, *s) } } else { for (d, s) in dst.iter_mut().zip(src) { lay(d, *s, k) } } }
pub fn smooth(e0: f32, e1: f32, x: f32) -> f32 { let t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0); t * t * (3.0 - 2.0 * t) }
#[inline(always)] pub fn prem(c: C) -> [u32; 4] { let k = c[3].clamp(0.0, 1.0); let q = |v: f32| (v.clamp(0.0, 1.0) * k * 255.0 + 0.5) as u32; [q(c[0]), q(c[1]), q(c[2]), (k * 255.0 + 0.5) as u32] }
#[inline(always)] pub fn split(s: u32) -> [u32; 4] { [(s >> 16) & 255, (s >> 8) & 255, s & 255, s >> 24] }
#[inline(always)] pub fn pack(p: [u32; 4]) -> u32 { p[3] << 24 | p[0] << 16 | p[1] << 8 | p[2] }
#[inline(always)] fn d255(v: u32) -> u32 { (v + 128 + ((v + 128) >> 8)) >> 8 }
/// a color over what is there; k: how much of the pixel it covers (0..255)
#[inline(always)] pub fn over(d: u32, s: [u32; 4], k: u32) -> u32 {
    let s = if k >= 255 { s } else { [d255(s[0] * k), d255(s[1] * k), d255(s[2] * k), d255(s[3] * k)] };
    if s[3] == 255 { return pack(s) }
    let n = 255 - s[3]; let q = split(d);
    pack([(s[0] + d255(q[0] * n)).min(255), (s[1] + d255(q[1] * n)).min(255), (s[2] + d255(q[2] * n)).min(255), (s[3] + d255(q[3] * n)).min(255)])
}
#[inline] fn light(d: &mut u32, c: [f32; 3]) {
    let q = |v: f32| (v.clamp(0.0, 1.0) * 255.0 + 0.5) as u32; let s = [q(c[0]), q(c[1]), q(c[2])]; let m = s[0].max(s[1]).max(s[2]); if m == 0 { return }
    let al = (m * 140 / 255).min(255); let n = 255 - al; let e = split(*d);
    *d = pack([(s[0] + d255(e[0] * n)).min(255), (s[1] + d255(e[1] * n)).min(255), (s[2] + d255(e[2] * n)).min(255), (al + d255(e[3] * n)).min(255)]);
}

#[inline] fn add(p: &mut u32, s: [u32; 3]) {
    let m = s[0].max(s[1]).max(s[2]); if m == 0 { return } let al = m * 140 / 255; let t = *p; let z = 255 - al; let rb = (t & 0x00ff00ff) * z + 0x00800080; let ag = ((t >> 8) & 0x00ff00ff) * z + 0x00800080;
    let d = (((rb + ((rb >> 8) & 0x00ff00ff)) >> 8) & 0x00ff00ff) | ((ag + ((ag >> 8) & 0x00ff00ff)) & 0xff00ff00);
    if m < 24 { let (q, e) = (split(d), [s[0], s[1], s[2], al]); if (0..4).all(|i| q[i] + e[i] < 256) { *p = d + (al << 24 | s[0] << 16 | s[1] << 8 | s[2]); return } }
    let q = split(d); *p = pack([(q[0] + s[0]).min(255), (q[1] + s[1]).min(255), (q[2] + s[2]).min(255), (q[3] + al).min(255)]);
}
/// a star as a small picture: a core, from some size on a halo, and the largest have four fine rays
pub fn star(fx: f32, fy: f32, half: i32, ph: f32, g: f32, core: f32, halo: f32, ray: f32) -> Mask {
    let n = half * 2 + 1; let mut d = Vec::with_capacity((n * n) as usize); let (g2, near) = (g * g, (g + 0.8) * (g + 0.8)); let (u9, u1) = (900.0 / ph, 130.0 / ph);
    for y in 0..n { for x in 0..n { let (dx, dy) = (((x - half) as f32 + 0.5 - fx).abs(), ((y - half) as f32 + 0.5 - fy).abs()); let d2 = dx * dx + dy * dy;
        let mut v = if d2 < near { smooth(g + 0.8, g - 0.3, d2.sqrt()) * core } else { 0.0 }; if halo > 0.0 { v += g2 / (d2 + g2 * 1.5) * halo }
        if ray > 0.0 { let (p, q) = (dx * u9 + dy * u1, dy * u9 + dx * u1); if p < 6.0 { v += (-p).exp() * ray } if q < 6.0 { v += (-q).exp() * ray } } d.push((v.min(1.0) * 255.0 + 0.5) as u8) } }
    Mask { w: n, h: n, d }
}
/// soft light on a rough grid: whole numbers only, this one covers the whole window
#[allow(clippy::too_many_arguments)]
#[inline(always)] fn dust(buf: &mut [u32], up: usize, w: usize, c: [i32; 4], g: &[f32], gw: i32, step: f32, col: C) {
    let st = step as i32; let k = [col[0], col[1], col[2]].map(|v| (v * 255.0 * 256.0) as u32); let n = (c[2] - c[0]) as usize; let mut val = vec![0u32; n];
    // a little chance in every pixel, so the soft light has no steps
    thread_local! { static CHANCE: Vec<u32> = { let mut h = 0x2545f491u32; (0..8192).map(|_| { h ^= h << 13; h ^= h >> 17; h ^= h << 5; h & 0xffff }).collect() } }
    CHANCE.with(|ch| for y in c[1]..c[3] {
        let (iy, fy) = ((y / st * gw) as usize, (y % st) as f32 / step); let at = |x: usize| ((g[iy + x] + (g[iy + gw as usize + x] - g[iy + x]) * fy) * 65536.0) as i32;
        let mut x = c[0]; let mut o = 0usize; let mut a = at((x / st) as usize); let mut any = false;
        while x < c[2] { let i = x / st; let b = at(i as usize + 1); let e = ((i + 1) * st).min(c[2]); let d = (b - a) / st; let mut v = a + d * (x % st); any |= a > 260 || b > 260; for q in &mut val[o..o + (e - x) as usize] { *q = v as u32; v += d } o += (e - x) as usize; x = e; a = b }
        if !any { continue }
        let off = ((y as u32).wrapping_mul(2654435761) >> 20) as usize + (c[0] as usize & 1023); let row = &mut buf[(y as usize - up) * w + c[0] as usize..][..n]; if off + n > ch.len() { continue }
        // (it lies on the dark window only, so nothing can run over)
        for ((p, v), r) in row.iter_mut().zip(&val).zip(&ch[off..off + n]) {
            let q = |m: u32| (((v >> 4) * m >> 4) + r) >> 16; let (s0, s1, s2) = (q(k[0]), q(k[1]), q(k[2])); let al = s0.max(s1).max(s2) * 141 >> 8; let z = 255 - al; let t = *p;
            let rb = (t & 0x00ff00ff) * z + 0x00800080; let ag = ((t >> 8) & 0x00ff00ff) * z + 0x00800080;
            *p = (((rb + ((rb >> 8) & 0x00ff00ff)) >> 8 & 0x00ff00ff) | (ag + ((ag >> 8) & 0x00ff00ff)) & 0xff00ff00) + (al << 24 | s0 << 16 | s1 << 8 | s2);
        }
    });
}

struct Shape { r: [f32; 4], rad: [f32; 4] }
impl Shape {
    fn new(r: [f32; 4], rad: [f32; 4]) -> Self { Shape { r, rad } }
    /// how much of this pixel lies in the shape
    #[inline(always)] fn cov(&self, x: i32, y: i32) -> f32 { self.cov_at(x as f32 + 0.5, y as f32 + 0.5) }
    #[inline(always)] fn cov_at(&self, px: f32, py: f32) -> f32 {
        let (l, t, r, b) = (self.r[0], self.r[1], self.r[2], self.r[3]);
        let c = |cx: f32, cy: f32, q: f32| { let (dx, dy) = (px - cx, py - cy); (q + 0.5 - (dx * dx + dy * dy).sqrt()).clamp(0.0, 1.0) };
        let q = self.rad;
        if q[0] > 0.0 && px < l + q[0] && py < t + q[0] { return c(l + q[0], t + q[0], q[0]) }
        if q[1] > 0.0 && px > r - q[1] && py < t + q[1] { return c(r - q[1], t + q[1], q[1]) }
        if q[2] > 0.0 && px > r - q[2] && py > b - q[2] { return c(r - q[2], b - q[2], q[2]) }
        if q[3] > 0.0 && px < l + q[3] && py > b - q[3] { return c(l + q[3], b - q[3], q[3]) }
        ((px + 0.5).min(r) - (px - 0.5).max(l)).clamp(0.0, 1.0) * ((py + 0.5).min(b) - (py - 0.5).max(t)).clamp(0.0, 1.0)
    }
    /// from where to where a line lies all inside (from edge to edge), its middle at y
    #[inline(always)] fn inner(&self, y: f32) -> (f32, f32) {
        let (l, t, r, b) = (self.r[0], self.r[1], self.r[2], self.r[3]); if y - 0.5 < t || y + 0.5 > b { return (1.0, 0.0) } let q = self.rad; let side = |top: f32, bot: f32| { let mut v: f32 = 0.0; if y < t + top { v = v.max(top) } if y > b - bot { v = v.max(bot) } v }; (l + side(q[0], q[3]), r - side(q[1], q[2]))
    }
    /// the pixels of a line that are all inside
    #[inline] fn solid(&self, y: i32) -> (i32, i32) {
        let (l, t, r, b) = (self.r[0], self.r[1], self.r[2], self.r[3]); let (y0, y1) = (y as f32, y as f32 + 1.0);
        if y0 < t || y1 > b { return (0, 0) }
        let q = self.rad;
        let side = |top: f32, bot: f32| -> f32 { let mut v: f32 = 0.0; if y0 < t + top { v = v.max(top) } if y1 > b - bot { v = v.max(bot) } v };
        ((l + side(q[0], q[3])).ceil() as i32, (r - side(q[1], q[2])).floor() as i32)
    }
}
#[allow(clippy::too_many_arguments)]
#[inline(always)] fn rect(buf: &mut [u32], up: usize, w: usize, c: [i32; 4], r: [f32; 4], rad: [f32; 4], fill: C, to: Option<&(Stops, bool)>, bw: f32, bc: C) {
    let out = Shape::new(r, rad);
    let flat = prem(fill); let bord = prem(bc); let long = [r[2] - r[0], r[3] - r[1]];
    let inn = Shape::new([r[0] + bw, r[1] + bw, r[2] - bw, r[3] - bw], rad.map(|q| (q - bw).max(0.0))); let has = bw > 0.0;
    let row_of: Option<Vec<[u32; 4]>> = match to { Some((st, true)) => Some((c[0]..c[2]).map(|x| prem(stop_at(st, (x as f32 + 0.5 - r[0]) / long[0]))).collect()), _ => None };
    for y in c[1]..c[3] {
        let (s0, s1) = if has { inn.solid(y) } else { out.solid(y) }; let row = &mut buf[(y as usize - up) * w..(y as usize - up + 1) * w];
        let line = match to { Some((st, false)) => prem(stop_at(st, (y as f32 + 0.5 - r[1]) / long[1])), _ => flat };
        let mut x = c[0];
        while x < c[2] {
            let col = match &row_of { Some(v) => v[(x - c[0]) as usize], None => line };
            if x >= s0 && x < s1 { if let Some(v) = &row_of { let e = s1.min(c[2]); for (d, s) in row[x as usize..e as usize].iter_mut().zip(&v[(x - c[0]) as usize..]) { lay(d, pack(*s), 255) } x = e } else { let e = s1.min(c[2]); span(&mut row[x as usize..e as usize], col); x = e } continue }
            let o = out.cov(x, y); let d = &mut row[x as usize];
            if has { let i = inn.cov(x, y); if i > 0.0 && col[3] > 0 { *d = over(*d, col, (i * 255.0 + 0.5) as u32) } let e = o - i; if e > 0.0 { *d = over(*d, bord, (e * 255.0 + 0.5) as u32) } }
            else { let k = (o * 255.0 + 0.5) as u32; if k > 0 { *d = over(*d, col, k) } }
            x += 1;
        }
    }
}
#[inline(always)] fn span(d: &mut [u32], s: [u32; 4]) {
    if s[3] == 255 { d.fill(pack(s)); return }
    if s[3] == 0 { return }
    let (n, p) = (255 - s[3], pack(s));
    // two channels at a time
    for v in d { let rb = (*v & 0x00ff00ff) * n + 0x00800080; let ag = ((*v >> 8) & 0x00ff00ff) * n + 0x00800080;
        *v = p + ((((rb + ((rb >> 8) & 0x00ff00ff)) >> 8) & 0x00ff00ff) | ((ag + ((ag >> 8) & 0x00ff00ff)) & 0xff00ff00)) }
}
#[allow(clippy::too_many_arguments)]
#[inline(always)] fn trail(buf: &mut [u32], up: usize, bw: usize, c: [i32; 4], ph: f32, h: [f32; 2], dir: [f32; 2], len: f32, w: f32, on: f32, glow: C, big: bool) {
    let px = 1.0 / ph; let cold = [0.45, 0.72, 1.0];
    for yy in c[1]..c[3] { for xx in c[0]..c[2] {
        let d = [(xx as f32 + 0.5) / ph - h[0], (yy as f32 + 0.5) / ph - h[1]];
        let al = -(d[0] * dir[0] + d[1] * dir[1]); let side = d[1] * dir[0] - d[0] * dir[1]; let hd2 = d[0] * d[0] + d[1] * d[1]; let hd = hd2.sqrt();
        let mut o = [0.0f32; 3];
        if al >= 0.0 && al <= len && side.abs() < w * 40.0 { let x = (al / len).clamp(0.0, 1.0); let ww = (w * (1.0 - x).powf(0.8)).max(px * 0.8);
            let v = (-side * side / (ww * ww)).exp() * (1.0 - x).powf(1.7) * 1.15 + (-side.abs() / (w * 5.0)).exp() * (1.0 - x).powf(2.2) * 0.26; let k = smooth(0.0, 0.34, x);
            for i in 0..3 { let cool = 1.0 + (((glow[i] * glow[i]) * 0.75 + cold[i] * 0.25) * 1.15 - 1.0) * k; o[i] += cool * v * on } }
        let hr = w * 1.25; let a = hr * hr / (hd2 + hr * hr * 0.6) * 0.9; let b = (-hd * if big { 42.0 } else { 90.0 }).exp() * if big { 0.42 } else { 0.24 };
        for i in 0..3 { o[i] += (a + (glow[i] * 0.6 + 0.4) * b) * on }
        light(&mut buf[(yy as usize - up) * bw + xx as usize], o);
    } }
}
