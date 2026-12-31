//! The picture. A frame is a list of things to draw; each square of the window remembers what was drawn in it, and only the
//! squares where something changed are painted again. Everything is worked out by the processor, no graphics driver is loaded.
use crate::text::{Laid, Text};
use std::sync::Arc;

pub type C = [f32; 4]; // red, green, blue, alpha (straight, 0..1)
pub const TILE: i32 = 32;

pub fn a(c: C, k: f32) -> C { [c[0], c[1], c[2], k] }
pub fn mix(x: C, y: C, k: f32) -> C { [x[0] + (y[0] - x[0]) * k, x[1] + (y[1] - x[1]) * k, x[2] + (y[2] - x[2]) * k, x[3] + (y[3] - x[3]) * k] }
pub const WHITE: C = [1.0; 4];
pub const CLEAR: C = [0.0; 4];

pub struct Mask { pub w: i32, pub h: i32, pub d: Vec<u8> }
pub struct Img { pub w: i32, pub h: i32, pub d: Vec<u32> }

pub enum Cmd {
    Rect { r: [f32; 4], rad: [f32; 4], fill: C, to: Option<(C, bool)>, bw: f32, bc: C },
    Text { l: Arc<Laid>, x: f32, y: f32, s: f32, c: C, wide: f32, align: u8 },
    Mask { m: Arc<Mask>, x: i32, y: i32, c: C },
    Img { i: Arc<Img>, x: f32, y: f32, rad: f32, op: f32 },
    /// a star: light that is added (a small picture of it, and its color as bright as it is now)
    Star { m: Arc<Mask>, x: i32, y: i32, c: C },
    /// a line of light from the head back along the way it came
    Trail { hx: f32, hy: f32, dx: f32, dy: f32, len: f32, w: f32, on: f32, glow: C, big: bool },
    /// the dust across the sky, on a rough grid
    Dust { g: Arc<Vec<f32>>, gw: i32, step: f32, c: C },
}
pub struct Item { cmd: Cmd, clip: [i32; 4], bb: [i32; 4], hash: u64 }

#[derive(Clone, Copy)]
pub struct St { pub ox: f32, pub oy: f32, pub s: f32, pub op: f32, pub clip: [f32; 4] }

pub struct Canvas { pub items: Vec<Item>, pub st: St, stack: Vec<St>, pub pw: i32, pub ph: i32 }

#[inline] fn hh(h: &mut u64, v: u64) { *h = (h.rotate_left(5) ^ v).wrapping_mul(0x517cc1b727220a95) }
#[inline] fn hf(h: &mut u64, v: f32) { hh(h, (v * 64.0).round() as i64 as u64) }
fn hc(h: &mut u64, c: C) { for v in c { hh(h, (v * 255.0 + 0.5) as u64) } }
fn inter(a: [i32; 4], b: [i32; 4]) -> [i32; 4] { [a[0].max(b[0]), a[1].max(b[1]), a[2].min(b[2]), a[3].min(b[3])] }

impl Canvas {
    pub fn new() -> Self { Canvas { items: vec![], st: St { ox: 0.0, oy: 0.0, s: 1.0, op: 1.0, clip: [0.0; 4] }, stack: vec![], pw: 0, ph: 0 } }
    pub fn begin(&mut self, pw: i32, ph: i32, scale: f32) {
        self.items.clear(); self.stack.clear(); self.pw = pw; self.ph = ph;
        self.st = St { ox: 0.0, oy: 0.0, s: scale, op: 1.0, clip: [0.0, 0.0, pw as f32, ph as f32] };
    }
    pub fn save(&mut self) { self.stack.push(self.st) }
    pub fn restore(&mut self) { if let Some(s) = self.stack.pop() { self.st = s } }
    pub fn moved(&mut self, x: f32, y: f32) { self.st.ox += x * self.st.s; self.st.oy += y * self.st.s }
    pub fn fade(&mut self, k: f32) { self.st.op *= k.clamp(0.0, 1.0) }
    /// larger or smaller around a point
    pub fn zoom(&mut self, k: f32, cx: f32, cy: f32) { let s = self.st.s; self.st.ox += cx * s * (1.0 - k); self.st.oy += cy * s * (1.0 - k); self.st.s *= k }
    pub fn px(&self, x: f32, y: f32) -> (f32, f32) { (self.st.ox + x * self.st.s, self.st.oy + y * self.st.s) }
    pub fn clip(&mut self, x: f32, y: f32, w: f32, h: f32) {
        let (l, t) = self.px(x, y); let (r, b) = self.px(x + w, y + h); let c = self.st.clip;
        self.st.clip = [c[0].max(l), c[1].max(t), c[2].min(r), c[3].min(b)];
    }
    fn push(&mut self, cmd: Cmd, bb: [f32; 4], mut hash: u64) {
        let c = self.st.clip;
        let clip = [c[0].round() as i32, c[1].round() as i32, c[2].round() as i32, c[3].round() as i32];
        let bb = inter([bb[0].floor() as i32, bb[1].floor() as i32, bb[2].ceil() as i32, bb[3].ceil() as i32], clip);
        if bb[2] <= bb[0] || bb[3] <= bb[1] { return }
        for v in bb { hh(&mut hash, v as u64) }
        self.items.push(Item { cmd, clip, bb, hash });
    }
    pub fn rect(&mut self, x: f32, y: f32, w: f32, h: f32, r: f32, c: C) { self.rect4(x, y, w, h, [r; 4], c, None, 0.0, CLEAR) }
    pub fn border(&mut self, x: f32, y: f32, w: f32, h: f32, r: f32, c: C, bw: f32, bc: C) { self.rect4(x, y, w, h, [r; 4], c, None, bw, bc) }
    pub fn grad(&mut self, x: f32, y: f32, w: f32, h: f32, r: f32, c: C, to: C, side: bool) { self.rect4(x, y, w, h, [r; 4], c, Some((to, side)), 0.0, CLEAR) }
    /// corners: top left, top right, bottom right, bottom left
    #[allow(clippy::too_many_arguments)]
    pub fn rect4(&mut self, x: f32, y: f32, w: f32, h: f32, rad: [f32; 4], mut fill: C, mut to: Option<(C, bool)>, bw: f32, mut bc: C) {
        let o = self.st.op;
        fill[3] *= o; bc[3] *= o; if let Some(t) = &mut to { t.0[3] *= o }
        if w <= 0.0 || h <= 0.0 || (fill[3] < 0.002 && (bw == 0.0 || bc[3] < 0.002) && to.is_none()) { return }
        let (l, t) = self.px(x, y); let s = self.st.s; let r = [l, t, l + w * s, t + h * s];
        let m = (w.min(h) / 2.0) * s; let rad = rad.map(|v| (v * s).clamp(0.0, m));
        let mut k = 1u64; for v in r { hf(&mut k, v) } for v in rad { hf(&mut k, v) } hc(&mut k, fill); hf(&mut k, bw * s); hc(&mut k, bc); if let Some(t) = to { hc(&mut k, t.0) }
        self.push(Cmd::Rect { r, rad, fill, to, bw: bw * s, bc }, [r[0] - 1.0, r[1] - 1.0, r[2] + 1.0, r[3] + 1.0], k);
    }
    pub fn text(&mut self, l: &Arc<Laid>, x: f32, y: f32, mut c: C) { let w = l.w; self.text_in(l, x, y, w, 0, { c[3] *= 1.0; c }) }
    /// align: 0 left, 1 the lines in the middle of `wide`
    pub fn text_in(&mut self, l: &Arc<Laid>, x: f32, y: f32, wide: f32, align: u8, mut c: C) {
        c[3] *= self.st.op; if c[3] < 0.004 || l.empty { return }
        let (px, py) = self.px(x, y); let s = self.st.s;
        let mut k = 2u64; hh(&mut k, l.key); hf(&mut k, px); hf(&mut k, py); hf(&mut k, s * 16.0); hc(&mut k, c); hf(&mut k, wide);
        let pad = 0.35 * l.h * s;
        self.push(Cmd::Text { l: l.clone(), x: px, y: py, s, c, wide: wide * s, align }, [px - pad, py - pad, px + wide.max(l.w) * s + pad, py + l.h * s + pad], k);
    }
    pub fn mask(&mut self, m: &Arc<Mask>, key: u64, x: i32, y: i32, mut c: C) {
        c[3] *= self.st.op; if c[3] < 0.004 { return }
        let mut k = 3u64; hh(&mut k, key); hc(&mut k, c);
        self.push(Cmd::Mask { m: m.clone(), x, y, c }, [x as f32, y as f32, (x + m.w) as f32, (y + m.h) as f32], k);
    }
    pub fn img(&mut self, i: &Arc<Img>, key: u64, x: f32, y: f32, rad: f32) {
        let (px, py) = self.px(x, y); let op = self.st.op; let mut k = 4u64; hh(&mut k, key); hf(&mut k, op * 4.0);
        let (px, py) = (px.round(), py.round());
        self.push(Cmd::Img { i: i.clone(), x: px, y: py, rad: rad * self.st.s, op }, [px, py, px + i.w as f32, py + i.h as f32], k);
    }
    pub fn raw(&mut self, cmd: Cmd, bb: [f32; 4], parts: &[f32]) { let mut k = 5u64; for p in parts { hf(&mut k, *p * 8.0) } self.push(cmd, bb, k) }

    /// what every square of the window shows, as a number
    pub fn tiles(&self) -> Vec<u64> {
        let (tw, th) = ((self.pw + TILE - 1) / TILE, (self.ph + TILE - 1) / TILE);
        let mut v = vec![0x9e3779b97f4a7c15u64; (tw * th) as usize];
        for i in &self.items {
            for ty in i.bb[1] / TILE..=(i.bb[3] - 1) / TILE { for tx in i.bb[0] / TILE..=(i.bb[2] - 1) / TILE {
                if tx < tw && ty < th { hh(&mut v[(ty * tw + tx) as usize], i.hash) } } }
        }
        v
    }
    /// paint one part of the window anew
    pub fn paint(&self, buf: &mut [u32], areas: &[[i32; 4]], tx: &mut Text) {
        tx.tidy(); let size: i32 = areas.iter().map(|a| (a[2] - a[0]) * (a[3] - a[1])).sum(); let hits = |b: [i32; 4]| areas.iter().any(|a| b[0] < a[2] && a[0] < b[2] && b[1] < a[3] && a[1] < b[3]);
        for i in &self.items { if let Cmd::Text { l, x, y, s, wide, align, .. } = &i.cmd { if hits(i.bb) { tx.ready(l, *x, *y, *s, *wide, *align) } } }
        let n = if size < 160_000 { 1 } else { std::thread::available_parallelism().map(|n| n.get()).unwrap_or(1).min(4) as i32 }; let w = self.pw as usize; let tx = &*tx;
        if n < 2 { for a in areas { self.part(buf, 0, *a, tx) } return }
        // bands of the window, one after another to whoever is free
        let high = 48; let bands: std::sync::Mutex<Vec<(i32, &mut [u32])>> = std::sync::Mutex::new(buf.chunks_mut(w * high).enumerate().map(|(i, b)| (i as i32 * high as i32, b)).collect());
        let work = || loop { let Some((top, b)) = bands.lock().unwrap().pop() else { break }; let end = top + (b.len() / w) as i32; for a in areas { let c = [a[0], a[1].max(top), a[2], a[3].min(end)]; if c[1] < c[3] { self.part(b, top, c, tx) } } };
        std::thread::scope(|s| { for _ in 1..n { s.spawn(work); } work() });
    }
    /// `buf` begins with line `top` of the window
    fn part(&self, buf: &mut [u32], top: i32, area: [i32; 4], tx: &Text) {
        let w = self.pw as usize; let up = top as usize;
        for y in area[1]..area[3] { let o = (y as usize - up) * w; buf[o + area[0] as usize..o + area[2] as usize].fill(0) }
        for i in &self.items {
            let c = inter(inter(i.bb, area), i.clip);
            if c[2] <= c[0] || c[3] <= c[1] { continue }
            match &i.cmd {
                Cmd::Rect { r, rad, fill, to, bw, bc } => rect(buf, up, w, c, *r, *rad, *fill, *to, *bw, *bc),
                Cmd::Text { l, x, y, s, c: col, wide, align } => tx.paint(buf, up, w, c, l, *x, *y, *s, *col, *wide, *align),
                Cmd::Mask { m, x, y, c: col } => { let p = prem(*col); for yy in c[1]..c[3] { let row = ((yy - y) * m.w) as usize; for xx in c[0]..c[2] { let v = m.d[row + (xx - x) as usize]; if v > 0 { let d = &mut buf[(yy as usize - up) * w + xx as usize]; *d = over(*d, p, v as u32) } } } }
                Cmd::Img { i: im, x, y, rad, op } => { let (x0, y0) = (*x as i32, *y as i32); let sh = Shape::new([*x, *y, *x + im.w as f32, *y + im.h as f32], [*rad; 4]);
                    for yy in c[1]..c[3] { for xx in c[0]..c[2] { let k = (sh.cov(xx, yy) * op * 255.0 + 0.5) as u32; if k == 0 { continue } let s = im.d[((yy - y0) * im.w + xx - x0) as usize]; let d = &mut buf[(yy as usize - up) * w + xx as usize]; *d = over(*d, split(s), k) } } }
                Cmd::Star { m, x, y, c: col } => { let k = [col[0], col[1], col[2]].map(|v| (v.clamp(0.0, 1.0) * 256.0) as u32);
                    for yy in c[1]..c[3] { let o = ((yy - y) * m.w - x) as isize; let row = &mut buf[(yy as usize - up) * w + c[0] as usize..(yy as usize - up) * w + c[2] as usize];
                        for (xx, p) in (c[0]..c[2]).zip(row) { let v = m.d[(o + xx as isize) as usize] as u32; if v > 0 { add(p, [(v * k[0] + 128) >> 8, (v * k[1] + 128) >> 8, (v * k[2] + 128) >> 8]) } } } }
                Cmd::Trail { hx, hy, dx, dy, len, w: tw, on, glow, big } => trail(buf, up, w, c, self.ph as f32, [*hx, *hy], [*dx, *dy], *len, *tw, *on, *glow, *big),
                Cmd::Dust { g, gw, step, c: col } => dust(buf, up, w, c, g, *gw, *step, *col),
            }
        }
    }
}

pub fn smooth(e0: f32, e1: f32, x: f32) -> f32 { let t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0); t * t * (3.0 - 2.0 * t) }
#[inline] fn prem(c: C) -> [u32; 4] { let k = c[3].clamp(0.0, 1.0); let q = |v: f32| (v.clamp(0.0, 1.0) * k * 255.0 + 0.5) as u32; [q(c[0]), q(c[1]), q(c[2]), (k * 255.0 + 0.5) as u32] }
#[inline] fn split(s: u32) -> [u32; 4] { [(s >> 16) & 255, (s >> 8) & 255, s & 255, s >> 24] }
#[inline] fn pack(p: [u32; 4]) -> u32 { p[3] << 24 | p[0] << 16 | p[1] << 8 | p[2] }
#[inline] fn d255(v: u32) -> u32 { (v + 128 + ((v + 128) >> 8)) >> 8 }
/// a color over what is there; k: how much of the pixel it covers (0..255)
#[inline] pub fn over(d: u32, s: [u32; 4], k: u32) -> u32 {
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
fn dust(buf: &mut [u32], up: usize, w: usize, c: [i32; 4], g: &[f32], gw: i32, step: f32, col: C) {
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
    #[inline] fn cov(&self, x: i32, y: i32) -> f32 {
        let (l, t, r, b) = (self.r[0], self.r[1], self.r[2], self.r[3]); let (px, py) = (x as f32 + 0.5, y as f32 + 0.5);
        let c = |cx: f32, cy: f32, q: f32| { let (dx, dy) = (px - cx, py - cy); (q + 0.5 - (dx * dx + dy * dy).sqrt()).clamp(0.0, 1.0) };
        let q = self.rad;
        if q[0] > 0.0 && px < l + q[0] && py < t + q[0] { return c(l + q[0], t + q[0], q[0]) }
        if q[1] > 0.0 && px > r - q[1] && py < t + q[1] { return c(r - q[1], t + q[1], q[1]) }
        if q[2] > 0.0 && px > r - q[2] && py > b - q[2] { return c(r - q[2], b - q[2], q[2]) }
        if q[3] > 0.0 && px < l + q[3] && py > b - q[3] { return c(l + q[3], b - q[3], q[3]) }
        ((px + 0.5).min(r) - (px - 0.5).max(l)).clamp(0.0, 1.0) * ((py + 0.5).min(b) - (py - 0.5).max(t)).clamp(0.0, 1.0)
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
fn rect(buf: &mut [u32], up: usize, w: usize, c: [i32; 4], r: [f32; 4], rad: [f32; 4], fill: C, to: Option<(C, bool)>, bw: f32, bc: C) {
    let out = Shape::new(r, rad);
    let flat = prem(fill);
    if bw > 0.0 {
        let inn = Shape::new([r[0] + bw, r[1] + bw, r[2] - bw, r[3] - bw], rad.map(|q| (q - bw).max(0.0))); let b = prem(bc);
        for y in c[1]..c[3] { let (s0, s1) = inn.solid(y); let row = &mut buf[(y as usize - up) * w..(y as usize - up + 1) * w];
            let mut x = c[0];
            while x < c[2] {
                if x >= s0 && x < s1 { let e = s1.min(c[2]); if flat[3] > 0 { span(&mut row[x as usize..e as usize], flat) } x = e; continue }
                let (o, i) = (out.cov(x, y), inn.cov(x, y)); let d = &mut row[x as usize];
                if i > 0.0 && flat[3] > 0 { *d = over(*d, flat, (i * 255.0 + 0.5) as u32) }
                let e = o - i; if e > 0.0 { *d = over(*d, b, (e * 255.0 + 0.5) as u32) }
                x += 1;
            } }
        return;
    }
    let long = [r[2] - r[0], r[3] - r[1]];
    for y in c[1]..c[3] {
        let (s0, s1) = out.solid(y); let row = &mut buf[(y as usize - up) * w..(y as usize - up + 1) * w];
        let line = match to { Some((t, false)) => prem(mix(fill, t, ((y as f32 + 0.5 - r[1]) / long[1]).clamp(0.0, 1.0))), _ => flat };
        let mut x = c[0];
        while x < c[2] {
            let col = match to { Some((t, true)) => prem(mix(fill, t, ((x as f32 + 0.5 - r[0]) / long[0]).clamp(0.0, 1.0))), _ => line };
            if x >= s0 && x < s1 { if let Some((_, true)) = to { let d = &mut row[x as usize]; *d = over(*d, col, 255); x += 1 } else { let e = s1.min(c[2]); span(&mut row[x as usize..e as usize], col); x = e } continue }
            let k = (out.cov(x, y) * 255.0 + 0.5) as u32; if k > 0 { let d = &mut row[x as usize]; *d = over(*d, col, k) }
            x += 1;
        }
    }
}
#[inline] fn span(d: &mut [u32], s: [u32; 4]) {
    if s[3] == 255 { d.fill(pack(s)); return }
    if s[3] == 0 { return }
    let (n, p) = (255 - s[3], pack(s));
    // two channels at a time
    for v in d { let rb = (*v & 0x00ff00ff) * n + 0x00800080; let ag = ((*v >> 8) & 0x00ff00ff) * n + 0x00800080;
        *v = p + ((((rb + ((rb >> 8) & 0x00ff00ff)) >> 8) & 0x00ff00ff) | ((ag + ((ag >> 8) & 0x00ff00ff)) & 0xff00ff00)) }
}
#[allow(clippy::too_many_arguments)]
fn trail(buf: &mut [u32], up: usize, bw: usize, c: [i32; 4], ph: f32, h: [f32; 2], dir: [f32; 2], len: f32, w: f32, on: f32, glow: C, big: bool) {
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
