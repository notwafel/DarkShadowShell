//! Letters: the same variable fonts, the same weights and the same line heights as Qt draws in the Quickshell version.
use crate::gfx::{over, C};
use memmap2::Mmap;
use std::{collections::HashMap, fs::File, process::Command, sync::Arc};
use swash::{scale::{Render, ScaleContext, Source}, shape::ShapeContext, zeno::Vector, CacheKey, FontRef};

#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)]
pub enum Kind { Main, Title, Number, Reading, Mono, Icons, Symbols }

struct Face { data: Mmap, off: u32, key: CacheKey }
impl Face { fn font(&self) -> FontRef<'_> { FontRef { data: &self.data, offset: self.off, key: self.key } } }

#[derive(Clone, Copy)]
pub struct G { face: u16, id: u16, x: f32 }
pub struct Laid { pub w: f32, pub h: f32, pub key: u64, pub empty: bool, px: f32, wt: u16, asc: f32, lh: f32, lines: Vec<(Vec<G>, f32)> }
impl Laid { pub fn base(&self) -> f32 { self.asc } }

struct Bits { l: i32, t: i32, w: i32, h: i32, d: Vec<u8> }
pub struct Text {
    faces: Vec<Face>, kinds: HashMap<Kind, u16>, extra: HashMap<char, u16>, laid: HashMap<u64, Arc<Laid>>, bits: HashMap<(u16, u16, u32, u16, u8), Arc<Bits>>, held: usize,
    shape: ShapeContext, scale: ScaleContext, pub size: f32, pub round: bool, pub symbols: bool,
}

fn key(face: u16, id: u16, px: f32, wt: u16, x: f32, y: f32) -> (u16, u16, u32, u16, u8) { let (sx, sy) = ((x.rem_euclid(1.0) * 4.0) as u8 & 3, (y.rem_euclid(1.0) * 4.0) as u8 & 3); (face, id, (px * 64.0).round() as u32, wt, sx | sy << 2) }
fn fc(pattern: &str) -> Option<(String, String, u32)> {
    let o = Command::new("fc-match").args(["-f", "%{family}|%{file}|%{index}", pattern]).output().ok()?;
    let s = String::from_utf8_lossy(&o.stdout).to_string(); let mut p = s.split('|');
    Some((p.next()?.to_string(), p.next()?.to_string(), p.next()?.trim().parse().unwrap_or(0)))
}
fn hash(s: &str, px: f32, k: Kind, wt: u16, wide: f32, lines: usize, wrap: bool) -> u64 {
    let mut h = 0xcbf29ce484222325u64; let mut f = |v: u64| { h = (h.rotate_left(5) ^ v).wrapping_mul(0x517cc1b727220a95) };
    for c in s.as_bytes().chunks(8) { let mut b = [0u8; 8]; b[..c.len()].copy_from_slice(c); f(u64::from_le_bytes(b)) }
    f(s.len() as u64); f((px * 64.0) as u64); f(k as u64 + 1); f(wt as u64); f((wide * 16.0) as i64 as u64); f(lines as u64 * 2 + wrap as u64); h
}

impl Text {
    /// the families picked in Settings > Fonts; one that is not installed falls back like Fonts.qml does
    pub fn new(names: &dyn Fn(Kind) -> String) -> Self {
        let mut t = Text { faces: vec![], kinds: HashMap::new(), extra: HashMap::new(), laid: HashMap::new(), bits: HashMap::new(), held: 0, shape: ShapeContext::new(), scale: ScaleContext::new(), size: 1.0, round: false, symbols: false };
        let kinds = [Kind::Main, Kind::Title, Kind::Number, Kind::Reading, Kind::Mono, Kind::Icons, Kind::Symbols];
        let mut seen: HashMap<String, Option<(String, u32)>> = HashMap::new();
        let mut find = |n: &str| -> Option<(String, u32)> { if n.is_empty() { return None }
            seen.entry(n.to_string()).or_insert_with(|| fc(&format!("{n}:style=Regular")).filter(|(f, _, _)| f.split(',').any(|x| x.eq_ignore_ascii_case(n))).map(|(_, p, i)| (p, i & 0xffff))).clone() };
        let mut open: HashMap<(String, u32), u16> = HashMap::new();
        for k in kinds {
            let want = names(k); let nerd = "JetBrainsMono Nerd Font";
            let list: Vec<&str> = match k { Kind::Symbols => vec!["Material Symbols Rounded"], Kind::Mono | Kind::Icons => vec![&want, nerd, "monospace"], _ => vec![&want, "Google Sans Flex", "Rubik", "Inter", nerd] };
            let got = list.iter().find_map(|n| find(n)).or_else(|| if k == Kind::Symbols { None } else { fc("sans-serif").map(|(_, p, i)| (p, i & 0xffff)) });
            if let Some(g) = got { let id = match open.get(&g) { Some(i) => *i, None => { let Some(i) = t.load(&g.0, g.1) else { continue }; open.insert(g.clone(), i); i } }; t.kinds.insert(k, id); if k == Kind::Symbols { t.symbols = true } }
        }
        t
    }
    fn load(&mut self, path: &str, index: u32) -> Option<u16> {
        let f = File::open(path).ok()?; let data = unsafe { Mmap::map(&f).ok()? }; let r = FontRef::from_index(&data, index as usize)?; let (off, key) = (r.offset, r.key);
        self.faces.push(Face { data, off, key }); Some(self.faces.len() as u16 - 1)
    }
    fn face_of(&mut self, c: char, first: u16) -> u16 {
        if c.is_control() || c == ' ' || self.faces[first as usize].font().charmap().map(c) != 0 { return first }
        if let Some(f) = self.extra.get(&c) { return *f }
        for i in 0..self.faces.len() { if self.faces[i].font().charmap().map(c) != 0 { self.extra.insert(c, i as u16); return i as u16 } }
        let id = fc(&format!("sans-serif:charset={:x}", c as u32)).and_then(|(_, p, i)| self.load(&p, i & 0xffff)).unwrap_or(first); self.extra.insert(c, id); id
    }
    #[cfg(test)] pub fn width(&mut self, s: &str, k: Kind, px: f32, wt: u16) -> (f32, f32, f32) { let l = self.get(s, k, px, wt); (l.w, l.h, l.asc) }
    pub fn forget(&mut self) { self.laid.clear(); self.bits.clear(); self.held = 0 }
    pub fn get(&mut self, s: &str, k: Kind, px: f32, wt: u16) -> Arc<Laid> { self.lay(s, k, px, wt, f32::MAX, 1, false) }
    /// no wider than `wide`, three dots at the end when it does not fit
    pub fn cut(&mut self, s: &str, k: Kind, px: f32, wt: u16, wide: f32) -> Arc<Laid> { self.lay(s, k, px, wt, wide, 1, false) }
    pub fn wrap(&mut self, s: &str, k: Kind, px: f32, wt: u16, wide: f32, lines: usize) -> Arc<Laid> { self.lay(s, k, px, wt, wide, lines, true) }
    #[allow(clippy::too_many_arguments)]
    fn lay(&mut self, s: &str, k: Kind, px0: f32, wt: u16, wide: f32, max: usize, wrap: bool) -> Arc<Laid> {
        let own = matches!(k, Kind::Icons | Kind::Symbols); let px = if own { px0 } else { (px0 * self.size).round().max(6.0) };
        let key = hash(s, px, k, wt, if wide > 1e6 { -1.0 } else { wide }, max, wrap);
        if let Some(l) = self.laid.get(&key) { return l.clone() }
        if self.laid.len() > 3000 { self.laid.clear() }
        let first = self.kinds.get(&k).copied().unwrap_or(0);
        let m = self.faces[first as usize].font().metrics(&[]).scale(px);
        let f64th = |v: f32| (v * 64.0 + 0.001).floor() / 64.0; let (asc, lh) = (f64th(m.ascent), (f64th(m.ascent) + f64th(m.descent)).ceil());
        let mut lines: Vec<(Vec<G>, f32)> = vec![];
        for part in s.split('\n') {
            let (g, starts) = self.run(part, k, first, px, wt); let total = g.1;
            if total <= wide || (!wrap && wide > 1e6) { lines.push(g); continue }
            if !wrap { lines.push(self.dots(g, wide, k, first, px, wt)); continue }
            // words: a line ends after the last space that fits
            let (gl, _) = g; let mut from = 0usize; let n = gl.len(); let mut spaces: Vec<usize> = vec![]; for (i, c) in starts.iter().enumerate() { if *c == ' ' { spaces.push(i) } }
            while from < n {
                let x0 = gl[from].x; let end = |i: usize| if i < n { gl[i].x } else { total };
                let mut to = n;
                if total - x0 > wide { let mut best = None; for &sp in &spaces { if sp >= from && gl[sp].x - x0 <= wide { best = Some(sp + 1) } } to = best.unwrap_or_else(|| { let mut i = from + 1; while i < n && end(i + 1) - x0 <= wide { i += 1 } i }) }
                let last = lines.len() + 1 >= max && to < n;
                let mut v: Vec<G> = gl[from..if last { n } else { to }].iter().map(|q| G { x: q.x - x0, ..*q }).collect();
                let mut e = if last { total } else if to < n && starts[to - 1] == ' ' { gl[to - 1].x } else { end(to) } - x0;
                if last { let r = self.dots((v, e), wide, k, first, px, wt); v = r.0; e = r.1 }
                lines.push((v, e)); from = to; if last { break }
            }
        }
        let mut w = 0.0f32; for l in &mut lines { let o = self.over(&l.0, l.1, k, px, wt); w = w.max(l.1 + o); if own { for g in &mut l.0 { g.x += o / 2.0 } } } let w = if wide < 1e6 { w.min(wide.max(lines.iter().fold(0.0, |a, l| a.max(l.1)))) } else { w }; let empty = lines.iter().all(|l| l.0.is_empty());
        let l = Arc::new(Laid { w, h: if s.is_empty() { lh } else { lh * lines.len() as f32 }, key: key ^ self.round as u64, empty, px, wt, asc, lh, lines });
        self.laid.insert(key, l.clone()); l
    }
    fn dots(&mut self, (mut g, _): (Vec<G>, f32), wide: f32, k: Kind, first: u16, px: f32, wt: u16) -> (Vec<G>, f32) {
        let (d, _) = self.run("\u{2026}", k, first, px, wt); let mut e = 0.0; 
        while let Some(l) = g.last() { e = l.x; g.pop(); if e + d.1 <= wide { break } }
        for q in d.0 { g.push(G { x: q.x + e, ..q }) } (g, e + d.1)
    }
    fn axes(k: Kind, wt: u16, round: bool) -> [(&'static str, f32); 2] { [("wght", wt as f32), ("ROND", if round && !matches!(k, Kind::Mono | Kind::Icons | Kind::Symbols) { 100.0 } else { 0.0 })] }
    fn run(&mut self, s: &str, k: Kind, first: u16, px: f32, wt: u16) -> ((Vec<G>, f32), Vec<char>) {
        let (mut out, mut chars) = (vec![], vec![]); let mut x = 0.0f32; let mut i = 0; let cs: Vec<(usize, char)> = s.char_indices().collect();
        while i < cs.len() {
            let f = self.face_of(cs[i].1, first); let mut j = i + 1; while j < cs.len() && self.face_of(cs[j].1, first) == f { j += 1 }
            let part = &s[cs[i].0..if j < cs.len() { cs[j].0 } else { s.len() }];
            let font = self.faces[f as usize].font(); let up = font.metrics(&[]).units_per_em as f64; let fix = (px as f64 * 64.0 * 65536.0 / up).round(); let mut sh = self.shape.builder(font).size(px).variations(&Self::axes(k, wt, self.round)).build(); sh.add_str(part);
            sh.shape_with(|c| { let ch = part[c.source.start as usize..].chars().next().unwrap_or(' '); for q in c.glyphs { out.push(G { face: f, id: q.id, x: x + q.x }); chars.push(ch); x += ((((q.advance as f64) * up / px as f64).round() * fix / 65536.0).floor() / 64.0) as f32 } });
            i = j;
        }
        ((out, x), chars)
    }
    /// Qt counts what the last letter reaches out over its own width, in whole pixels
    fn over(&mut self, g: &[G], e: f32, k: Kind, px: f32, wt: u16) -> f32 {
        let Some(l) = g.last() else { return 0.0 }; let font = self.faces[l.face as usize].font(); let mut sc = self.scale.builder(font).size(px).hint(false).variations(&Self::axes(k, wt, self.round)).build();
        let Some(o) = sc.scale_outline(l.id) else { return 0.0 }; if o.is_empty() { return 0.0 } (o.bounds().max.x.ceil() - (e - l.x) - 0.03).round().max(0.0)
    }
    #[allow(clippy::too_many_arguments)]
    pub fn paint(&self, buf: &mut [u32], up: usize, w: usize, c: [i32; 4], l: &Laid, x: f32, y: f32, s: f32, col: C, wide: f32, align: u8) {
        let k = col[3].clamp(0.0, 1.0); let q = |v: f32| (v.clamp(0.0, 1.0) * k * 255.0 + 0.5) as u32; let p = [q(col[0]), q(col[1]), q(col[2]), (k * 255.0 + 0.5) as u32];
        for (n, (gs, lw)) in l.lines.iter().enumerate() {
            let base = y + (l.asc + l.lh * n as f32) * s; let x0 = x + if align == 1 { (wide - lw * s) / 2.0 } else { 0.0 };
            for g in gs {
                let Some(b) = self.bits.get(&key(g.face, g.id, l.px * s, l.wt, x0 + g.x * s, base)) else { continue }; let (gx, gy) = ((x0 + g.x * s).floor() as i32 + b.l, base.floor() as i32 - b.t);
                for yy in gy.max(c[1])..(gy + b.h).min(c[3]) { let row = ((yy - gy) * b.w) as usize;
                    for xx in gx.max(c[0])..(gx + b.w).min(c[2]) { let v = b.d[row + (xx - gx) as usize]; if v > 0 { let d = &mut buf[(yy as usize - up) * w + xx as usize]; *d = over(*d, p, v as u32) } } }
            }
        }
    }
    /// make the letters a picture needs; painting itself only reads them (several threads at once)
    #[allow(clippy::too_many_arguments)]
    pub fn ready(&mut self, l: &Laid, x: f32, y: f32, s: f32, wide: f32, align: u8) {
        for (n, (gs, lw)) in l.lines.iter().enumerate() { let base = y + (l.asc + l.lh * n as f32) * s; let x0 = x + if align == 1 { (wide - lw * s) / 2.0 } else { 0.0 }; for g in gs { self.glyph(g.face, g.id, l.px * s, l.wt, x0 + g.x * s, base) } }
    }
    pub fn tidy(&mut self) { if self.held > 3_000_000 { self.bits.clear(); self.held = 0 } }
    fn glyph(&mut self, face: u16, id: u16, px: f32, wt: u16, x: f32, y: f32) {
        let key = key(face, id, px, wt, x, y); let (sx, sy) = (key.4 & 3, key.4 >> 2);
        if self.bits.contains_key(&key) { return }
        let k = if self.kinds.get(&Kind::Symbols) == Some(&face) { Kind::Symbols } else { Kind::Main };
        let font = self.faces[face as usize].font(); let mut sc = self.scale.builder(font).size(px).hint(false).variations(&Self::axes(k, wt, self.round)).build();
        // bold is made bolder once more, as FreeType does it for Qt
        let em = if wt >= 700 { px / 48.0 } else { 0.0 }; let im = Render::new(&[Source::Outline]).embolden(em).offset(Vector::new(sx as f32 / 4.0 + 0.125, -(sy as f32 / 4.0 + 0.125))).render(&mut sc, id);
        let b = Arc::new(match im { Some(i) => Bits { l: i.placement.left, t: i.placement.top, w: i.placement.width as i32, h: i.placement.height as i32, d: i.data }, None => Bits { l: 0, t: 0, w: 0, h: 0, d: vec![] } });
        self.held += b.d.len() + 64; self.bits.insert(key, b);
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    /// what Qt 6.11 measured with the same fonts (RICE_FONTS: a folder with them)
    #[test]
    fn as_wide_as_qt() {
        let Ok(d) = std::env::var("RICE_FONTS") else { return }; let mut t = Text { faces: vec![], kinds: HashMap::new(), extra: HashMap::new(), laid: HashMap::new(), bits: HashMap::new(), held: 0, shape: ShapeContext::new(), scale: ScaleContext::new(), size: 1.0, round: false, symbols: true };
        for (k, f) in [(Kind::Main, "GoogleSansFlex-Variable.ttf"), (Kind::Symbols, "MaterialSymbolsRounded.ttf"), (Kind::Icons, "JetBrainsMonoNerdFont-Regular.ttf")] { let i = t.load(&format!("{d}/{f}"), 0).unwrap(); t.kinds.insert(k, i); }
        for (k, px, wt, s, w, h) in [(Kind::Main, 11.0, 400, "Działa od 1m AVATAR Wy", 120.375, 14.0), (Kind::Main, 14.0, 400, "Działa od 1m AVATAR Wy", 154.281, 18.0), (Kind::Main, 38.0, 400, "Działa od 1m AVATAR Wy", 416.328, 48.0), (Kind::Main, 14.0, 500, "Blokada i logowanie", 128.156, 18.0), (Kind::Main, 14.0, 600, "Blokada i logowanie", 132.094, 18.0), (Kind::Main, 14.0, 700, "Blokada i logowanie", 136.078, 18.0), (Kind::Main, 32.0, 500, "Dobry wieczór, Shadow", 346.5, 41.0), (Kind::Main, 29.0, 700, "Dynamiczna wyspa", 272.109, 37.0), (Kind::Main, 12.0, 400, "a\nb\nc", 7.219, 45.0), (Kind::Symbols, 16.0, 400, "\u{e9b2}", 15.984, 20.0), (Kind::Symbols, 22.0, 400, "\u{e9b2}", 21.984, 27.0), (Kind::Icons, 13.0, 400, "\u{f31b}", 12.797, 18.0)] {
            let r = t.width(s, k, px, wt); println!("{px} {wt} {s:?} {} (Qt {w}) {} (Qt {h})", r.0, r.1); assert!((r.0 - w).abs() < 0.26 && r.1 == h, "{s} {px}");
        }
    }
}
