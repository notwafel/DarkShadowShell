//! A whole screen that is bent: the two black holes (hole.frag, horizon.frag). What bends it is smooth, so it is worked out at the corners
//! of small cells (finer where there is fire, coarse far away); in between every pixel only looks up the picture, in whole numbers.
use crate::gfx::Img;
pub type V2 = (f32, f32); pub type V3 = [f32; 3];
/// what is known at a corner: where in the picture (0..1), what it is multiplied with, what light comes on top
#[derive(Clone, Copy, Default)] pub struct Node { pub su: V2, pub mul: V3, pub add: V3 }
pub trait Bend: Sync {
    fn node(&self, uv: V2) -> Node;
    /// how large the cells may be around here (1, 2, 4, 8 or 16 pixels wide and high); half: the half of a block, in heights
    fn cells(&self, uv: V2, half: f32) -> (usize, usize);
    /// how far the picture is drawn out along a line here, in heights (x, y): six looks
    fn streak(&self, _uv: V2, _su: V2) -> V2 { (0.0, 0.0) }
    /// beyond its edge the picture is mirrored (or it is dark there)
    const MIRROR: bool;
}
const B: usize = 16;
#[inline(always)] pub fn floor(v: f32) -> f32 { let i = v as i32 as f32; if i > v { i - 1.0 } else { i } }
#[inline(always)] fn fr(v: f32) -> f32 { v - floor(v) }
#[inline(always)] pub fn hash(x: f32, y: f32) -> f32 { let (a, b) = (fr(x * 123.34), fr(y * 456.21)); let d = a * (a + 45.32) + b * (b + 45.32); fr((a + d) * (b + d)) }
#[inline(always)] pub fn noise(x: f32, y: f32) -> f32 { let (i, j) = (floor(x), floor(y)); let (f, g) = (x - i, y - j); let (f, g) = (f * f * (3.0 - 2.0 * f), g * g * (3.0 - 2.0 * g)); let (a, b, c, d) = (hash(i, j), hash(i + 1.0, j), hash(i, j + 1.0), hash(i + 1.0, j + 1.0)); let (p, q) = (a + (b - a) * f, c + (d - c) * f); p + (q - p) * g }
#[inline(always)] fn two(p: u32, q: u32, a: u32) -> u32 { let rb = ((p & 0xff00ff) * (256 - a) + (q & 0xff00ff) * a + 0x800080) >> 8 & 0xff00ff; let g = ((p >> 8 & 0xff) * (256 - a) + (q >> 8 & 0xff) * a + 0x80) >> 8; rb | g << 8 }
struct Pic<'a> { d: &'a [u32], w: i32, h: i32 }
impl Pic<'_> {
    #[inline(always)] fn at(&self, x: i32, y: i32) -> u32 { let (x, y) = (x.clamp(0, self.w - 1), y.clamp(0, self.h - 1)); self.d[(y * self.w + x) as usize] }
    #[inline(always)] fn soft(&self, u: i32, v: i32) -> u32 { let (u, v) = (u - 0x8000, v - 0x8000); let (x, y, a, b) = (u >> 16, v >> 16, (u >> 8 & 255) as u32, (v >> 8 & 255) as u32); if x >= 0 && y >= 0 && x < self.w - 1 && y < self.h - 1 { let p = (y * self.w + x) as usize; let (r, s) = (&self.d[p..p + 2], &self.d[p + self.w as usize..p + self.w as usize + 2]); two(two(r[0], r[1], a), two(s[0], s[1], a), b) } else { two(two(self.at(x, y), self.at(x + 1, y), a), two(self.at(x, y + 1), self.at(x + 1, y + 1), a), b) } }
}
type Row = [i32; 8];
fn band<T: Bend>(t: &T, im: &Pic, out: &mut [u32], y0: usize, pw: usize, ph: usize) {
    let rows = out.len() / pw; let (fw, fh) = (1.0 / pw as f32, 1.0 / ph as f32); let (iw, ih) = (im.w as f32, im.h as f32); let half = 0.5 * B as f32 * fh * 1.415; let mut up = [([0i32; 8], 0.0f32); B + 1]; let mut low = up; let z = [iw * 65536.0, ih * 65536.0, 65536.0, 65536.0, 65536.0, 255.0 * 65536.0, 255.0 * 65536.0, 255.0 * 65536.0];
    for x0 in (0..pw).step_by(B) {
        let (bw, bh) = (B.min(pw - x0), B.min(rows)); let c = ((x0 as f32 + bw as f32 * 0.5) * fw, (y0 as f32 + bh as f32 * 0.5) * fh); let (sx, sy) = t.cells(c, half); let (lx, ly) = (sx.trailing_zeros(), sy.trailing_zeros()); let n = bw.div_ceil(sx);
        // everything in whole numbers from here (65536 is one), and how far inside the picture it is
        let line = |y: usize, l: &mut [(Row, f32)]| for (k, o) in l[..=n].iter_mut().enumerate() { let n = t.node(((x0 + k * sx) as f32 * fw, (y0 + y) as f32 * fh)); let v = [n.su.0, n.su.1, n.mul[0], n.mul[1], n.mul[2], n.add[0], n.add[1], n.add[2]]; for q in 0..8 { o.0[q] = (v[q] * z[q]) as i32 } o.1 = n.su.0.min(1.0 - n.su.0).min(n.su.1.min(1.0 - n.su.1)) };
        line(0, &mut up); let mut y = 0; while y < bh {
            line(y + sy, &mut low); for k in 0..n {
                let (a, b, c, d) = (&up[k], &up[k + 1], &low[k], &low[k + 1]); let (cx, cy) = (x0 + k * sx, y0 + y); let (ex, ey) = (sx.min(bw - k * sx), sy.min(bh - y));
                // does the picture reach into this cell, and is its edge in it?
                let (lo, hi) = (a.1.min(b.1).min(c.1.min(d.1)), a.1.max(b.1).max(c.1.max(d.1))); let lit = [a, b, c, d].iter().any(|n| n.0[2].max(n.0[3]).max(n.0[4]) > 100); let seen = lit && (T::MIRROR || hi > -0.002); let edge = !T::MIRROR && lo < 0.004;
                let (px, py) = if seen { let m = |q: usize, s: f32| (a.0[q] as f32 + d.0[q] as f32) * 0.5 / 65536.0 / s; let s = t.streak(((cx as f32 + sx as f32 * 0.5) * fw, (cy as f32 + sy as f32 * 0.5) * fh), (m(0, iw), m(1, ih))); (s.0 * iw, s.1 * ih) } else { (0.0, 0.0) }; let far = px.abs().max(py.abs()); let (tx, ty) = ((px * 0.4 * 65536.0) as i32, (py * 0.4 * 65536.0) as i32);
                let room = (far + 2.0) / iw.min(ih); let free = lo > room; // nothing in this cell looks beyond the picture
                let (mut l, mut r) = (a.0, b.0); let (mut dl, mut dr) = ([0i32; 8], [0i32; 8]); for q in 0..8 { dl[q] = (c.0[q] - a.0[q]) >> ly; dr[q] = (d.0[q] - b.0[q]) >> ly; l[q] += dl[q] >> 1; r[q] += dr[q] >> 1 }
                let mut look = [0u32; B]; for j in 0..ey { let (mut p, mut s) = (l, [0i32; 8]); for q in 0..8 { s[q] = (r[q] - l[q]) >> lx; p[q] += s[q] >> 1; l[q] += dl[q]; r[q] += dr[q] }
                    let row = &mut out[(y + j) * pw + cx..][..ex]; let look = &mut look[..ex];
                    if seen { let (mut u, mut v, du, dv) = (p[0], p[1], s[0], s[1]); if far < 1.25 { for o in look.iter_mut() { *o = if free { im.soft(u, v) } else if T::MIRROR { im.soft(turn(u, im.w), turn(v, im.h)) } else { im.soft(u, v) }; u += du; v += dv } }
                        else { let (a0, b0) = (tx * 2 + tx / 2, ty * 2 + ty / 2); for o in look.iter_mut() { let (mut rb, mut g) = (0u32, 0u32); let (mut a, mut b) = (u - a0, v - b0); if free { for _ in 0..6 { let c = im.d[((b >> 16) * im.w + (a >> 16)) as usize]; rb += c & 0xff00ff; g += c >> 8 & 0xff; a += tx; b += ty } } else { for _ in 0..6 { let c = im.at(a >> 16, b >> 16); rb += c & 0xff00ff; g += c >> 8 & 0xff; a += tx; b += ty } } *o = ((rb >> 16) * 10923 + 32768 >> 16) << 16 | ((rb & 0xffff) * 10923 + 32768 >> 16) | (g * 10923 + 32768 >> 16) << 8; u += du; v += dv } }
                        if edge { let (mut u, mut v) = (p[0], p[1]); for o in look.iter_mut() { let (x, y) = (u as f32 / 65536.0 / iw, v as f32 / 65536.0 / ih); let e = x.min(1.0 - x).min(y.min(1.0 - y)); let k = ((e + 0.002) / 0.006).clamp(0.0, 1.0); *o = two(0, *o, (k * k * (3.0 - 2.0 * k) * 256.0) as u32); u += du; v += dv } }
                        for (o, c) in row.iter_mut().zip(look.iter()) { let w = |v: u32, m: i32, a: i32| ((v & 255) as i32 * m + a + 0x8000 >> 16).min(255) as u32; *o = 0xff000000 | w(c >> 16, p[2], p[5]) << 16 | w(c >> 8, p[3], p[6]) << 8 | w(*c, p[4], p[7]); for q in 2..8 { p[q] += s[q] } } }
                    else { for o in row.iter_mut() { let w = |a: i32| (a + 0x8000 >> 16).min(255) as u32; *o = 0xff000000 | w(p[5]) << 16 | w(p[6]) << 8 | w(p[7]); for q in 5..8 { p[q] += s[q] } } } }
            } std::mem::swap(&mut up, &mut low); y += sy }
    }
}
#[inline(always)] fn turn(v: i32, n: i32) -> i32 { let n = n << 16; if (v as u32) < n as u32 { return v } let v = v.rem_euclid(2 * n); if v >= n { 2 * n - 1 - v } else { v } }
pub fn cores() -> usize { thread_local! { static N: usize = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(1) } N.with(|n| *n) }
pub fn screen<T: Bend>(t: &T, im: &Img, pw: i32, ph: i32) -> Img {
    let (w, h) = (pw as usize, ph as usize); let mut d = vec![0u32; w * h]; let p = Pic { d: &im.d, w: im.w, h: im.h }; let rows = std::sync::Mutex::new(d.chunks_mut(w * B).enumerate()); let go = || loop { let Some((k, r)) = rows.lock().unwrap().next() else { break }; band(t, &p, r, k * B, w, h) };
    std::thread::scope(|s| { for _ in 1..cores().min(12) { s.spawn(go); } go() }); drop(rows); Img { w: pw, h: ph, d }
}
/// light on top, in a small round place: (x, y) and r in pixels
pub fn spot(o: &mut Img, x: f32, y: f32, r: f32, f: impl Fn(f32, f32) -> V3) { for q in ((y - r).max(0.0) as i32)..((y + r + 1.0) as i32).min(o.h) { for p in ((x - r).max(0.0) as i32)..((x + r + 1.0) as i32).min(o.w) { let l = f(p as f32 + 0.5 - x, q as f32 + 0.5 - y); let c = &mut o.d[(q * o.w + p) as usize]; let g = |k: u32, v: f32| ((*c >> k & 255) + (v * 255.0 + 0.5) as u32).min(255) << k; *c = 0xff000000 | g(16, l[0]) | g(8, l[1]) | g(0, l[2]) } } }
