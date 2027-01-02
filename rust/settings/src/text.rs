//! Letters: the same variable fonts, the same weights and the same line heights as Qt draws in the Quickshell version.
use crate::gfx::{over, split, C};
use memmap2::Mmap;
use std::{collections::HashMap, fs::File, process::Command, rc::Rc, sync::{Arc, OnceLock}};
use swash::{scale::{Render, ScaleContext, Source}, shape::ShapeContext, zeno::{Command as Cm, PathData, Vector}, CacheKey, FontRef};

struct Face { data: Mmap, off: u32, key: CacheKey, symbols: bool, var: bool, wt: u16, /// emoji as pictures: how large they are (pixels of the em, above and below the line)
    pics: Option<(f32, f32, f32)> }
impl Face { fn font(&self) -> FontRef<'_> { FontRef { data: &self.data, offset: self.off, key: self.key } }
    /// Qt takes the height of the whole line for the size of such a font, not the em
    fn size(&self, px: f32) -> f32 { self.pics.map(|(e, a, d)| px * e / (a + d)).unwrap_or(px) } }
#[derive(Clone, PartialEq)]
pub struct Font { pub fam: Rc<str>, pub px: f32, pub wt: u16, pub letter: f32, pub tnum: bool, pub rond: f32, /** how wide the letters are, in %; 0: as the font has them */ pub wdth: f32, pub caps: u8, pub italic: bool }
#[derive(Clone, Copy, PartialEq)]
pub struct Want { pub wide: f32, pub wrap: u8, pub elide: u8, pub max: usize, pub format: u8, pub lh: f32, pub tall: f32 }
#[derive(Clone, Copy)]
pub struct G { face: u16, id: u16, x: f32, st: u8 }
#[derive(Clone, Copy, PartialEq)]
pub struct Sty { pub wt: u16, pub px: f32, pub rond: u8, pub wdth: u16, pub slant: bool, pub col: Option<C>, pub under: bool }
pub struct Line { pub g: Vec<G>, pub w: f32, pub y: f32, pub ends: Vec<f32>, /// where it starts in the text
    pub from: usize }
pub struct Laid { pub w: f32, pub nat: f32, pub h: f32, pub key: u64, pub empty: bool, pub cut: bool, pub asc: f32, pub lh: f32, pub lines: Vec<Line>, pub st: Vec<Sty> }
pub struct Bits { l: i32, t: i32, w: i32, h: i32, d: Vec<u8>, /// an emoji: its own colors
    c: Vec<u32> }
type Key = (u16, u16, u32, u16, u8, u32);
struct Seg { t: String, st: u8 }
pub struct Text {
    faces: Vec<Face>, names: Option<HashMap<String, char>>, open: HashMap<(String, u32), u16>, fams: HashMap<(Rc<str>, u16), u16>, extra: HashMap<(char, u16, u16), u16>, order: HashMap<(Rc<str>, u16), Arc<Order>>, laid: HashMap<u64, Rc<Laid>>, bits: HashMap<Key, Arc<Bits>>, held: usize, shape: ShapeContext, scale: ScaleContext, /// outlines of whole texts (turned ones are drawn from them)
    lines: HashMap<(u64, u32, u8), Option<Rc<tiny_skia::Path>>>,
}
struct Known { fam: String, file: String, index: u32, wt: u16, var: bool, slant: bool, base: String }
static LIST: OnceLock<Vec<Known>> = OnceLock::new();
/// every font of the system, asked for once
fn list() -> &'static Vec<Known> { LIST.get_or_init(|| { let o = Command::new("fc-list").args(["-f", "%{family}|%{file}|%{index}|%{weight}|%{variable}|%{slant}\n", ":"]).output().map(|o| String::from_utf8_lossy(&o.stdout).into_owned()).unwrap_or_default(); let mut v = vec![];
    for l in o.lines() { let p: Vec<&str> = l.split('|').collect(); if p.len() < 6 { continue } let i: u32 = p[2].parse().unwrap_or(0); let var = p[4] == "True"; if i > 0xffff && !var { continue } let fc = p[3].trim_start_matches('[').split([' ', ']']).next().and_then(|w| w.parse::<f32>().ok()).unwrap_or(80.0); let css = [(0.0, 100.0), (40.0, 200.0), (50.0, 300.0), (80.0, 400.0), (100.0, 500.0), (180.0, 600.0), (200.0, 700.0), (205.0, 800.0), (210.0, 900.0)]; let wt = css.iter().min_by(|a, b| (a.0 - fc as f64).abs().total_cmp(&(b.0 - fc as f64).abs())).unwrap().1 as u16;
        for (k, f) in p[0].split(',').enumerate() { v.push(Known { fam: f.replace('\\', ""), file: p[1].to_string(), index: i & 0xffff, wt, var, slant: p[5].trim() != "0", base: if k == 0 { String::new() } else { p[0].split(',').next().unwrap().to_string() } }) } } v }) }
pub fn preload() { std::thread::spawn(|| { list(); }); }
pub fn families() -> Vec<String> { let mut v: Vec<String> = list().iter().filter(|k| k.base.is_empty() || true).map(|k| k.fam.clone()).collect(); v.sort(); v.dedup(); v }
/// the fonts that stand in for a letter a font does not have, one after the other: file, number in it, its letters
type Order = Vec<(String, u32, String)>;
static ORDERS: std::sync::Mutex<Option<HashMap<(String, i32), Arc<Order>>>> = std::sync::Mutex::new(None);
fn class(wt: u16) -> i32 { match wt { 0..=250 => 40, 251..=350 => 50, 351..=450 => 80, 451..=550 => 100, 551..=650 => 180, 651..=750 => 200, 751..=850 => 205, _ => 210 } }
/// fontconfig is asked once for each kind of font and how bold it is. That takes a moment, so all of them are asked for ahead of time (`ahead`)
fn order_of(fam: &str, w: i32) -> Arc<Order> {
    let k = (fam.to_string(), w); if let Some(o) = ORDERS.lock().unwrap().as_ref().and_then(|m| m.get(&k).cloned()) { return o } let n = if fam.is_empty() { "sans-serif" } else { fam };
    let o = Command::new("fc-match").args(["-a", "-f", "%{file}|%{index}|%{charset}\n", &format!("{}:weight={w}", n.replace('-', "\\-"))]).output().map(|o| String::from_utf8_lossy(&o.stdout).into_owned()).unwrap_or_default();
    let mut v: Order = vec![]; for l in o.lines() { let mut p = l.splitn(3, '|'); if let (Some(f), Some(i), Some(s)) = (p.next(), p.next(), p.next()) { let i = i.parse::<u32>().unwrap_or(0) & 0xffff; if !v.iter().any(|x| x.0 == f && x.1 == i) { v.push((f.into(), i, s.into())) } } }
    let o = Arc::new(v); ORDERS.lock().unwrap().get_or_insert_with(HashMap::new).entry(k).or_insert(o).clone()
}
fn ahead(fam: &str) {
    static SEEN: std::sync::Mutex<Vec<String>> = std::sync::Mutex::new(vec![]); { let mut s = SEEN.lock().unwrap(); if s.iter().any(|f| f == fam) { return } s.push(fam.to_string()) }
    let f = fam.to_string(); let _ = std::thread::Builder::new().name("fonts".into()).stack_size(1 << 20).spawn(move || { extern "C" { fn nice(n: i32) -> i32; } unsafe { nice(10); } for w in [80, 100, 180, 200, 50, 210] { order_of(&f, w); } });
}
fn fc(pattern: &str) -> Option<(String, u32)> { let o = Command::new("fc-match").args(["-f", "%{file}|%{index}", pattern]).output().ok()?; let s = String::from_utf8_lossy(&o.stdout).to_string(); let (f, i) = s.split_once('|')?; Some((f.to_string(), i.trim().parse::<u32>().unwrap_or(0) & 0xffff)) }
fn mixh(h: &mut u64, v: u64) { *h = (h.rotate_left(5) ^ v).wrapping_mul(0x517cc1b727220a95) }
fn hash(s: &str, f: &Font, w: &Want) -> u64 { let mut h = 0xcbf29ce484222325u64; for c in s.as_bytes().chunks(8) { let mut b = [0u8; 8]; b[..c.len()].copy_from_slice(c); mixh(&mut h, u64::from_le_bytes(b)) } mixh(&mut h, s.len() as u64); for c in f.fam.as_bytes().chunks(8) { let mut b = [0u8; 8]; b[..c.len()].copy_from_slice(c); mixh(&mut h, u64::from_le_bytes(b)) }
    for v in [(f.px * 64.0) as u64, f.wt as u64, (f.letter * 64.0) as i64 as u64, f.tnum as u64 | (f.caps as u64) << 1 | (f.italic as u64) << 4, f.rond as u64 | ((f.wdth * 32.0) as u64) << 16, if w.wide > 1e6 { u64::MAX } else { (w.wide * 64.0) as i64 as u64 }, w.wrap as u64 | (w.elide as u64) << 4 | (w.format as u64) << 8, w.max as u64, (w.lh * 1000.0) as u64, if w.tall > 1e6 { u64::MAX } else { (w.tall * 8.0) as u64 }] { mixh(&mut h, v) } h }
fn key(g: &G, s: &Sty, k: f32, x: f32, y: f32) -> Key { let (sx, sy) = ((x.rem_euclid(1.0) * 4.0) as u8 & 3, (y.rem_euclid(1.0) * 4.0) as u8 & 3); (g.face, g.id, (s.px * k * 64.0).round() as u32, s.wt, sx | sy << 2, s.rond as u32 | (s.slant as u32) << 7 | (s.wdth as u32) << 8) }

impl Line {
    /// where letter number k of the line begins
    pub fn x(&self, k: usize) -> f32 { self.g.get(k).map(|g| g.x).unwrap_or(self.w) }
    pub fn len(&self) -> usize { self.g.len() }
}
impl Text {
    pub fn new() -> Self { Text { faces: vec![], names: None, open: HashMap::new(), fams: HashMap::new(), extra: HashMap::new(), order: HashMap::new(), laid: HashMap::new(), bits: HashMap::new(), held: 0, shape: ShapeContext::new(), scale: ScaleContext::new(), lines: HashMap::new() } }
    pub fn load(&mut self, path: &str, index: u32, var: bool, wt: u16) -> Option<u16> { let k = (path.to_string(), index); if let Some(i) = self.open.get(&k) { return Some(*i) } let f = File::open(path).ok()?; let data = unsafe { Mmap::map(&f).ok()? }; let r = FontRef::from_index(&data, index as usize)?; let (off, key) = (r.offset, r.key); let symbols = path.contains("MaterialSymbols"); let var = var || r.variations().len() > 0;
        let pics = r.table(swash::tag_from_bytes(b"CBLC")).filter(|t| t.len() >= 56).map(|t| { let n = u32::from_be_bytes([t[4], t[5], t[6], t[7]]) as usize; (0..n).filter_map(|k| t.get(8 + k * 48..56 + k * 48)).map(|s| (s[45] as f32, (s[16] as i8).max(0) as f32, -(s[17] as i8).min(0) as f32)).fold((0.0, 0.0, 0.0), |a: (f32, f32, f32), b| if b.0 > a.0 { b } else { a }) }).filter(|p| p.0 > 0.0 && p.1 + p.2 > 0.0);
        self.faces.push(Face { data, off, key, symbols, var, wt, pics }); let i = self.faces.len() as u16 - 1; self.open.insert(k, i); Some(i) }
    fn family(&mut self, n: &Rc<str>, wt: u16) -> u16 {
        if let Some(i) = self.fams.get(&(n.clone(), wt)) { return *i }
        let best = list().iter().filter(|k| k.fam.eq_ignore_ascii_case(n)).min_by_key(|k| (k.slant, if k.var { 0 } else { (k.wt as i32 - wt as i32).abs() }));
        let got = best.map(|k| (k.file.clone(), k.index, k.var, k.wt)).or_else(|| fc(if n.is_empty() { "sans-serif" } else { n }).map(|(f, i)| (f, i, false, 400))); let id = got.and_then(|(f, i, v, w)| self.load(&f, i, v, w)).or_else(|| list().first().and_then(|k| self.load(&k.file, k.index, k.var, k.wt))).unwrap_or(0); self.fams.insert((n.clone(), wt), id); if !cfg!(test) && !self.faces.get(id as usize).is_none_or(|f| f.symbols) { ahead(n) } id
    }
    /// a letter this font does not have: the first one that has it, in the order fontconfig puts all of them in beside this font (like Qt)
    fn face_of(&mut self, c: char, first: u16, fam: &Rc<str>, wt: u16) -> u16 {
        if c.is_control() || c == ' ' || c == '\u{a0}' || self.faces[first as usize].font().charmap().map(c) != 0 { return first } if let Some(f) = self.extra.get(&(c, first, wt)) { return *f }
        let k = (fam.clone(), wt); let order = match self.order.get(&k) { Some(o) => o.clone(), None => { let o = order_of(fam, class(wt)); self.order.insert(k, o.clone()); o } };
        let n = c as u32; let has = |s: &str| s.split(' ').any(|r| { let (a, b) = r.split_once('-').unwrap_or((r, r)); let h = |x| u32::from_str_radix(x, 16).unwrap_or(u32::MAX); h(a) <= n && n <= h(b) && h(b) != u32::MAX }); let l: Vec<(String, u32)> = order.iter().filter(|x| has(&x.2)).take(4).map(|x| (x.0.clone(), x.1)).collect();
        for (p, i) in l { if let Some(i) = self.load(&p, i, false, wt).filter(|i| self.faces[*i as usize].font().charmap().map(c) != 0) { self.extra.insert((c, first, wt), i); return i } }
        let id = (0..self.faces.len()).find(|i| !self.faces[*i].symbols && self.faces[*i].font().charmap().map(c) != 0).map(|i| i as u16).unwrap_or(first); self.extra.insert((c, first, wt), id); id
    }
    pub fn metrics(&mut self, f: &Font) -> (f32, f32, f32) { let i = self.family(&f.fam, f.wt); if let Some((_, a, d)) = self.faces[i as usize].pics { let k = f.px / (a + d); return (a * k, d * k, f.px.ceil()) } let m = self.faces[i as usize].font().metrics(&[]).scale(f.px); let q = |v: f32| (v * 64.0 + 0.001).floor() / 64.0; (q(m.ascent), q(m.descent), (q(m.ascent) + q(m.descent)).ceil()) }
    pub fn lay(&mut self, s: &str, f: &Font, w: &Want) -> Rc<Laid> {
        let key = hash(s, f, w); if let Some(l) = self.laid.get(&key) { return l.clone() } if self.laid.len() > 4000 { self.laid.retain(|_, l| Rc::strong_count(l) > 1) }
        let first = self.family(&f.fam, f.wt); let (asc, _, lh0) = self.metrics(f); let sym = self.faces[first as usize].symbols; let rond = if sym { 0 } else { f.rond.min(100.0) as u8 };
        let base = Sty { wt: f.wt, px: f.px, rond, wdth: if sym { 0 } else { (f.wdth * 32.0) as u16 }, slant: f.italic, col: None, under: false }; let mut st = vec![base];
        // names of Material Symbols are written as words: one letter for each
        let symbol = if sym { self.symbol(first, s) } else { None }; let s = symbol.as_deref().unwrap_or(s);
        let rich = w.format == 1 || w.format == 4 || (w.format == 2 && looks_rich(s)); let segs = if rich { styled(s, &mut st) } else { vec![Seg { t: s.to_string(), st: 0 }] };
        let mut paras: Vec<Vec<Seg>> = vec![vec![]]; for q in segs { for (k, p) in q.t.split(['\n', '\u{2028}']).enumerate() { if k > 0 { paras.push(vec![]) } if !p.is_empty() { paras.last_mut().unwrap().push(Seg { t: match f.caps { 1 => p.to_uppercase(), 2 => p.to_lowercase(), 4 => { let mut up = true; p.chars().flat_map(|c| { let r: Vec<char> = if up { c.to_uppercase().collect() } else { vec![c] }; up = c.is_whitespace(); r }).collect() } _ => p.to_string() }, st: q.st }) } } }
        let lh = lh0 * w.lh; let max = w.max.max(1).min(if w.elide != 3 && w.tall < 1e6 && w.wrap != 0 { ((w.tall + 0.01) / lh).floor().max(1.0) as usize } else { usize::MAX }); let mut lines: Vec<(Vec<G>, f32, Vec<f32>)> = vec![]; let (mut froms, mut base_): (Vec<usize>, usize) = (vec![], 0); let (mut nat, mut cut) = (0.0f32, false); let np = paras.len();
        for (pi, part) in paras.iter().enumerate() {
            let start = base_; base_ += part.iter().map(|q| q.t.chars().count()).sum::<usize>() + 1; froms.resize(lines.len(), start);
            if lines.len() >= max { cut = true; if w.elide == 1 { let l = lines.pop().unwrap(); lines.push(self.dots(l, w.wide, f, first, &st)) } break }
            let (gl, total, cs, ends) = self.run(part, f, first, &st); let o = self.over(&gl, total, &st); nat = nat.max(total + o);
            if total <= w.wide || (w.wrap == 0 && (w.elide == 3 || w.wide > 1e6)) { froms.resize(lines.len(), start); froms.push(start); lines.push((gl, total, ends)); continue }
            if w.wrap == 0 { cut = true; lines.push(if w.elide == 1 { self.dots((gl, total, vec![]), w.wide, f, first, &st) } else { self.middle(gl, total, w.wide, w.elide == 0, f, first, &st) }); continue }
            let mut from = 0usize; let n = gl.len();
            while from < n {
                let x0 = gl[from].x; let end = |i: usize| if i < n { gl[i].x } else { total }; let mut to = n;
                if total - x0 > w.wide { let mut best = None; if w.wrap != 3 { for k in from..n { let brk = cs[k] == ' ' || (matches!(cs[k], '-' | '/' | '\u{2013}' | '\u{2014}') && k + 1 < n && cs[k + 1] != ' ' && !(cs[k] == '-' && k > 0 && cs[k - 1] == ' ') && !cs[k + 1].is_ascii_digit()); if brk { let e = if cs[k] == ' ' { gl[k].x } else { end(k + 1) }; if e - x0 <= w.wide { best = Some(k + 1) } else { break } } } }
                    to = best.unwrap_or_else(|| if w.wrap == 1 { (from..n).find(|k| cs[*k] == ' ').map(|k| k + 1).unwrap_or(n) } else { let mut i = from + 1; while i < n && end(i + 1) - x0 <= w.wide { i += 1 } i }) }
                let last = lines.len() + 1 >= max && (to < n || pi + 1 < np); let stop = if last && w.elide == 1 && to < n { n } else { to };
                let mut v: Vec<G> = gl[from..stop].iter().map(|q| G { x: q.x - x0, ..*q }).collect(); let mut e = if stop < n && cs[stop - 1] == ' ' { gl[stop - 1].x } else { end(stop) } - x0;
                if last && to < n { cut = true; if w.elide == 1 { let r = self.dots((v, e, vec![]), w.wide, f, first, &st); v = r.0; e = r.1 } }
                froms.resize(lines.len(), start); froms.push(start + from); lines.push((v, e, vec![])); from = to; if last { cut = true; break }
            }
        }
        let mut wide = 0.0f32; for l in &lines { let o = self.over(&l.0, l.1, &st); wide = wide.max(l.1 + o) } if w.wide < 1e6 && w.wide > 0.0 { wide = wide.min(w.wide.max(lines.iter().fold(0.0, |a, l| a.max(l.1)))) }
        let empty = lines.iter().all(|l| l.0.is_empty()); let n = lines.len().max(1); let lines = lines.into_iter().enumerate().map(|(i, (g, w, ends))| Line { g, w, y: i as f32 * lh, ends, from: froms.get(i).copied().unwrap_or(0) }).collect();
        let l = Rc::new(Laid { w: wide, nat, h: if empty && n == 1 { lh0 } else { lh * n as f32 }, key, empty, cut, asc, lh: lh0, lines, st }); self.laid.insert(key, l.clone()); l
    }
    /// the letter behind a name of Material Symbols, read from the font's own list of ligatures
    fn symbol(&mut self, face: u16, s: &str) -> Option<String> {
        if s.len() < 2 || !s.is_ascii() { return None } if self.names.is_none() { self.names = Some(ligatures(self.faces[face as usize].font()).unwrap_or_default()) } self.names.as_ref().unwrap().get(s).map(|c| c.to_string())
    }
    fn dots(&mut self, (mut g, mut w, _): (Vec<G>, f32, Vec<f32>), wide: f32, f: &Font, first: u16, st: &[Sty]) -> (Vec<G>, f32, Vec<f32>) {
        let k = g.last().map(|g| g.st).unwrap_or(0); let (d, dw, _, _) = self.run(&[Seg { t: "\u{2026}".into(), st: k }], f, first, st); if g.is_empty() || w + dw > wide { while let Some(l) = g.last() { w = l.x; g.pop(); if w + dw <= wide { break } } } for q in d { g.push(G { x: q.x + w, ..q }) } (g, w + dw, vec![]) }
    fn middle(&mut self, g: Vec<G>, total: f32, wide: f32, left: bool, f: &Font, first: u16, st: &[Sty]) -> (Vec<G>, f32, Vec<f32>) { let (d, dw, _, _) = self.run(&[Seg { t: "\u{2026}".into(), st: 0 }], f, first, st); let room = (wide - dw).max(0.0); let a = if left { 0.0 } else { room / 2.0 }; let mut o: Vec<G> = vec![]; let mut x = 0.0; for (i, q) in g.iter().enumerate() { let e = g.get(i + 1).map(|n| n.x).unwrap_or(total); if e <= a { o.push(*q); x = e } else { break } } let from = g.iter().position(|q| total - q.x <= room - x).unwrap_or(g.len()); for q in d { o.push(G { x: q.x + x, ..q }) } x += dw; if from < g.len() { let x0 = g[from].x; for q in &g[from..] { o.push(G { x: q.x - x0 + x, ..*q }) } x += total - x0 } (o, x, vec![]) }
    fn axes(s: &Sty) -> [(&'static str, f32); 3] { [("wght", s.wt as f32), ("ROND", s.rond as f32), ("wdth", if s.wdth == 0 { 100.0 } else { s.wdth as f32 / 32.0 })] }
    /// letters in a row: where each is, how long all are, what they were, and where each written letter ends
    fn run(&mut self, segs: &[Seg], f: &Font, first0: u16, st: &[Sty]) -> (Vec<G>, f32, Vec<char>, Vec<f32>) {
        let (mut out, mut chars, mut ends) = (vec![], vec![], vec![]); let mut x = 0.0f32;
        for q in segs { let sty = st[q.st as usize]; let s = &q.t; let first = if sty.wt == st[0].wt { first0 } else { self.family(&f.fam, sty.wt) }; let mut i = 0; let cs: Vec<(usize, char)> = s.char_indices().collect();
            while i < cs.len() {
                let fc = self.face_of(cs[i].1, first, &f.fam, sty.wt); let mut j = i + 1; while j < cs.len() && (matches!(cs[j].1, '\u{200d}' | '\u{fe0f}' | '\u{1f3fb}'..='\u{1f3ff}') || cs[j - 1].1 == '\u{200d}' && self.faces[fc as usize].font().charmap().map(cs[j].1) != 0 || self.face_of(cs[j].1, first, &f.fam, sty.wt) == fc) { j += 1 } let part = &s[cs[i].0..if j < cs.len() { cs[j].0 } else { s.len() }];
                let font = self.faces[fc as usize].font(); let px = self.faces[fc as usize].size(sty.px); let up = font.metrics(&[]).units_per_em as f64; let fix = (px as f64 * 64.0 * 65536.0 / up).round(); let mut b = self.shape.builder(font).size(px).variations(&Self::axes(&sty)); if f.tnum { b = b.features(&[("tnum", 1)]) } let mut sh = b.build(); sh.add_str(part);
                sh.shape_with(|c| { let ch = part[c.source.start as usize..].chars().next().unwrap_or(' '); let n = part[c.source.start as usize..c.source.end as usize].chars().count().max(1); let x0 = x; for g in c.glyphs { out.push(G { face: fc, id: g.id, x: x + g.x, st: q.st }); chars.push(ch); if ch == '\t' { out.last_mut().unwrap().id = 0xffff; x = ((x + 0.01) / 80.0).floor() * 80.0 + 80.0; continue } x += ((((g.advance as f64) * up / px as f64).round() * fix / 65536.0).floor() / 64.0) as f32 } if f.letter != 0.0 { x += f.letter } for k in 1..=n { ends.push(x0 + (x - x0) * k as f32 / n as f32) } }); i = j;
            } } (out, x, chars, ends)
    }
    /// Qt counts what the last letter reaches out over its own width, in whole pixels
    fn over(&mut self, g: &[G], e: f32, st: &[Sty]) -> f32 { let Some(l) = g.last() else { return 0.0 }; let s = st[l.st as usize]; let font = self.faces[l.face as usize].font(); let mut sc = self.scale.builder(font).size(s.px).hint(false).variations(&Self::axes(&s)).build(); let Some(o) = sc.scale_outline(l.id) else { return 0.0 }; if o.is_empty() { return 0.0 } /* (letters made bolder by hand: FreeType puts whole pixels to both the letter and its width) */ let b = self.bold(l.face, s.wt, s.px, s.px) * 2.0; (( o.bounds().max.x - 0.002).ceil() + b.ceil() - (e - l.x + 0.5).floor() - (b - 0.5).ceil()).max(0.0) }
    /// where a line begins: align 1 left, 2 right, 4 middle
    #[inline] fn left(lw: f32, wide: f32, align: u8) -> f32 { match align { 2 => wide - lw, 4 => (wide - lw) / 2.0, _ => 0.0 } }
    #[allow(clippy::too_many_arguments)]
    #[inline(always)]
    pub fn paint(&self, buf: &mut [u32], up: usize, w: usize, c: [i32; 4], l: &Laid, x: f32, y: f32, s: f32, col: C, wide: f32, align: u8) {
        let pm = |col: C| { let k = col[3].clamp(0.0, 1.0); let q = |v: f32| (v.clamp(0.0, 1.0) * k * 255.0 + 0.5) as u32; [q(col[0]), q(col[1]), q(col[2]), (k * 255.0 + 0.5) as u32] }; let own: Vec<[u32; 4]> = l.st.iter().map(|t| pm(t.col.map(|t| [t[0], t[1], t[2], t[3] * col[3]]).unwrap_or(col))).collect();
        for ln in &l.lines { let base = y + (l.asc + ln.y) * s; let x0 = x + Self::left(ln.w * s, wide, align);
            for g in &ln.g { let t = &l.st[g.st as usize]; let Some(b) = self.bits.get(&key(g, t, s, x0 + g.x * s, base)) else { continue }; let p = own[g.st as usize]; let (gx, gy) = ((x0 + g.x * s).floor() as i32 + b.l, base.floor() as i32 - b.t);
                for yy in gy.max(c[1])..(gy + b.h).min(c[3]) { let row = ((yy - gy) * b.w) as usize; if !b.c.is_empty() { for xx in gx.max(c[0])..(gx + b.w).min(c[2]) { let v = b.c[row + (xx - gx) as usize]; if v >> 24 > 0 { let d = &mut buf[(yy as usize - up) * w + xx as usize]; *d = over(*d, split(v), p[3]) } } continue } for xx in gx.max(c[0])..(gx + b.w).min(c[2]) { let v = b.d[row + (xx - gx) as usize]; if v > 0 { let d = &mut buf[(yy as usize - up) * w + xx as usize]; *d = over(*d, p, v as u32) } } } } }
    }
    /// make the letters a picture needs; painting itself only reads them (several threads at once)
    #[allow(clippy::too_many_arguments)]
    pub fn ready(&mut self, l: &Laid, x: f32, y: f32, s: f32, wide: f32, align: u8) { for ln in &l.lines { let base = y + (l.asc + ln.y) * s; let x0 = x + Self::left(ln.w * s, wide, align); for g in &ln.g { let t = l.st[g.st as usize]; self.glyph(g, &t, s, x0 + g.x * s, base) } } }
    pub fn tidy(&mut self) { if self.held > 4_000_000 { self.bits.clear(); self.held = 0 } }
    /// (Qt draws letters of 64 pixels and more by their outline, and those it leaves as they are; `size` is what the file asks for, `px` what is drawn)
    fn bold(&self, face: u16, wt: u16, size: f32, px: f32) -> f32 { let f = &self.faces[face as usize]; if size >= 64.0 { 0.0 } else if wt >= 700 && (f.var || f.wt < 600) && !f.symbols { px / 48.0 } else if !f.var && wt >= 600 && f.wt < 600 { px / 48.0 } else { 0.0 } }
    fn glyph(&mut self, g: &G, t: &Sty, k: f32, x: f32, y: f32) {
        let key = key(g, t, k, x, y); let (sx, sy) = (key.4 & 3, key.4 >> 2); if self.bits.contains_key(&key) { return } let px = t.px * k; let em = self.bold(g.face, t.wt, t.px, px);
        // an emoji of a font with pictures: read as large as it is in the font and laid down to the quarter of a pixel
        { let font = self.faces[g.face as usize].font(); let has = font.table(swash::tag_from_bytes(b"CBDT")).is_some() || font.table(swash::tag_from_bytes(b"sbix")).is_some(); if let Some(pp) = if has { font.color_strikes().map(|s| s.ppem()).max() } else { None } { let mut sc = self.scale.builder(font).size(pp as f32).hint(false).build();
            if let Some(im) = Render::new(&[Source::ColorBitmap(swash::scale::StrikeWith::LargestSize)]).render(&mut sc, g.id).filter(|i| i.data.len() == (i.placement.width * i.placement.height * 4) as usize && !i.data.is_empty()) { let k = self.faces[g.face as usize].size(px) / pp as f32; let (w, h) = (im.placement.width as i32, im.placement.height as i32); let (l, t) = (im.placement.left as f32 * k + sx as f32 / 4.0 + 0.125, -im.placement.top as f32 * k + sy as f32 / 4.0 + 0.125); let (x0, y0) = (l.floor(), t.floor()); let (nw, nh) = ((l + w as f32 * k).ceil() as i32 - x0 as i32, (t + h as f32 * k).ceil() as i32 - y0 as i32); let mut c = Vec::with_capacity((nw * nh) as usize);
                let side = |n: i32, o: f32, of: i32| (0..n).map(|q| { let a = ((o.floor() + q as f32 - o) / k).max(0.0); let b = ((o.floor() + q as f32 + 1.0 - o) / k).min(of as f32); (a, b.max(a)) }).collect::<Vec<_>>(); let (xs, ys) = (side(nw, l, w), side(nh, t, h)); let all = (1.0 / k) * (1.0 / k);
                for &(ya, yb) in &ys { for &(xa, xb) in &xs { let mut s = [0.0f32; 4]; for y in ya as i32..(yb.ceil() as i32).min(h) { let fy = (yb.min(y as f32 + 1.0) - ya.max(y as f32)).max(0.0); for x in xa as i32..(xb.ceil() as i32).min(w) { let f = (xb.min(x as f32 + 1.0) - xa.max(x as f32)).max(0.0) * fy; let p = &im.data[((y * w + x) * 4) as usize..][..4]; let a = p[3] as f32 * f; for i in 0..3 { s[i] += p[i] as f32 * a / 255.0 } s[3] += a } } let q = |v: f32| (v / all + 0.5).min(255.0) as u32; let a = q(s[3]); c.push(a << 24 | q(s[0]).min(a) << 16 | q(s[1]).min(a) << 8 | q(s[2]).min(a)) } }
                let b = Arc::new(Bits { l: x0 as i32, t: -(y0 as i32), w: nw, h: nh, d: vec![], c }); self.held += b.c.len() * 4 + 64; self.bits.insert(key, b); return } } }
        let font = self.faces[g.face as usize].font(); let mut sc = self.scale.builder(font).size(px).hint(false).variations(&Self::axes(&t)).build();
        let mut src = vec![Source::Outline]; if font.table(swash::tag_from_bytes(b"CBDT")).is_some() || font.table(swash::tag_from_bytes(b"COLR")).is_some() { src.push(Source::Bitmap(swash::scale::StrikeWith::BestFit)) }
        let slant = if t.slant { Some(swash::zeno::Transform::skew(swash::zeno::Angle::from_degrees(12.0), swash::zeno::Angle::from_degrees(0.0))) } else { None };
        let im = Render::new(&src).embolden(em).transform(slant).offset(Vector::new(sx as f32 / 4.0 + 0.125, -(sy as f32 / 4.0 + 0.125))).render(&mut sc, g.id);
        let b = Arc::new(match im { Some(i) if i.data.len() == (i.placement.width * i.placement.height) as usize => Bits { l: i.placement.left, t: i.placement.top, w: i.placement.width as i32, h: i.placement.height as i32, d: i.data, c: vec![] }, _ => Bits { l: 0, t: 0, w: 0, h: 0, d: vec![], c: vec![] } }); self.held += b.d.len() + 64; self.bits.insert(key, b);
    }
    /// there is an emoji in it that is a picture
    pub fn pictured(&self, l: &Laid) -> bool { l.lines.iter().any(|n| n.g.iter().any(|g| self.faces[g.face as usize].pics.is_some())) }
    /// the letters as outlines, for text that is turned or squeezed
    pub fn path(&mut self, l: &Laid, wide: f32, align: u8) -> Option<Rc<tiny_skia::Path>> { let k = (l.key, (wide * 16.0) as i32 as u32, align); if let Some(p) = self.lines.get(&k) { return p.clone() } if self.lines.len() > 300 { self.lines.clear() } let p = self.outline(l, wide, align).map(Rc::new); self.lines.insert(k, p.clone()); p }
    fn outline(&mut self, l: &Laid, wide: f32, align: u8) -> Option<tiny_skia::Path> {
        let mut pb = tiny_skia::PathBuilder::new(); for ln in &l.lines { let x0 = Self::left(ln.w, wide, align); for g in &ln.g { let t = l.st[g.st as usize]; let em = self.bold(g.face, t.wt, t.px, t.px); let font = self.faces[g.face as usize].font(); let mut sc = self.scale.builder(font).size(t.px).hint(false).variations(&Self::axes(&t)).build(); let Some(mut o) = sc.scale_outline(g.id) else { continue }; if em > 0.0 { o.embolden(em, em) } let (dx, dy) = (x0 + g.x, l.asc + ln.y);
            for c in o.path().commands() { match c { Cm::MoveTo(p) => pb.move_to(p.x + dx, dy - p.y), Cm::LineTo(p) => pb.line_to(p.x + dx, dy - p.y), Cm::QuadTo(a, p) => pb.quad_to(a.x + dx, dy - a.y, p.x + dx, dy - p.y), Cm::CurveTo(a, b, p) => pb.cubic_to(a.x + dx, dy - a.y, b.x + dx, dy - b.y, p.x + dx, dy - p.y), Cm::Close => pb.close() } } } } pb.finish()
    }
}
fn ligatures(f: FontRef) -> Option<HashMap<String, char>> {
    let t = f.table(swash::tag_from_bytes(b"GSUB"))?; let u = |o: usize| t.get(o..o + 2).map(|b| u16::from_be_bytes([b[0], b[1]]) as usize); let u32_ = |o: usize| t.get(o..o + 4).map(|b| u32::from_be_bytes(b.try_into().unwrap()) as usize);
    let mut back: HashMap<u16, char> = HashMap::new(); let mut pua: HashMap<u16, char> = HashMap::new(); f.charmap().enumerate(|c, g| if let Some(c) = char::from_u32(c) { if c.is_ascii() { back.insert(g, c); } else { pua.insert(g, c); } });
    let mut out = HashMap::new(); let ll = u(8)?; for i in 0..u(ll)? { let l = ll + u(ll + 2 + i * 2)?; let ty = u(l)?; for s in 0..u(l + 4)? { let mut st = l + u(l + 6 + s * 2)?; let mut ty = ty; if ty == 7 { ty = u(st + 2)?; st += u32_(st + 4)? } if ty != 4 { continue }
        let cov = st + u(st + 2)?; let mut firsts = vec![]; match u(cov)? { 1 => for k in 0..u(cov + 2)? { firsts.push(u(cov + 4 + k * 2)? as u16) }, _ => for k in 0..u(cov + 2)? { let r = cov + 4 + k * 6; for g in u(r)?..=u(r + 2)? { firsts.push(g as u16) } } }
        for k in 0..u(st + 4)? { let set = st + u(st + 6 + k * 2)?; let Some(a) = firsts.get(k).and_then(|g| back.get(g)) else { continue }; for q in 0..u(set)? { let lg = set + u(set + 2 + q * 2)?; let g = u(lg)? as u16; let n = u(lg + 2)?; let mut w = String::from(*a); let mut ok = true; for c in 1..n { match back.get(&(u(lg + 2 + c * 2)? as u16)) { Some(c) => w.push(*c), None => { ok = false; break } } } if ok { if let Some(c) = pua.get(&g) { out.insert(w, *c); } } } } } } Some(out)
}
fn looks_rich(s: &str) -> bool { let Some(i) = s.find('<') else { return false }; if !s[i..].contains('>') { return false } let t = &s[i + 1..]; let t = t.strip_prefix('/').unwrap_or(t); let n: String = t.chars().take_while(|c| c.is_ascii_alphanumeric()).collect(); matches!(n.to_ascii_lowercase().as_str(), "b" | "i" | "u" | "s" | "a" | "p" | "br" | "font" | "span" | "strong" | "em" | "h1" | "h2" | "h3" | "table" | "img" | "ul" | "li" | "ol" | "div" | "pre" | "code" | "small" | "sub" | "sup" | "center") }
fn styled(s: &str, st: &mut Vec<Sty>) -> Vec<Seg> {
    let mut out: Vec<Seg> = vec![]; let mut stack: Vec<(String, Sty)> = vec![]; let mut cur = st[0]; let mut t = String::new(); let mut i = 0; let b = s.as_bytes();
    let push = |t: &mut String, cur: Sty, st: &mut Vec<Sty>, out: &mut Vec<Seg>| { if t.is_empty() { return } let k = st.iter().position(|x| *x == cur).unwrap_or_else(|| { st.push(cur); st.len() - 1 }); out.push(Seg { t: std::mem::take(t), st: k as u8 }) };
    while i < b.len() {
        if b[i] == b'<' { if let Some(e) = s[i..].find('>') { let tag = &s[i + 1..i + e]; i += e + 1; push(&mut t, cur, st, &mut out); let close = tag.starts_with('/'); let n: String = tag.trim_start_matches('/').chars().take_while(|c| c.is_ascii_alphanumeric()).collect::<String>().to_ascii_lowercase();
            if n == "br" { t.push('\n'); continue } if close { if let Some(p) = stack.iter().rposition(|x| x.0 == n) { cur = stack[p].1; stack.truncate(p) } if n == "p" || n == "div" { t.push('\n') } continue } stack.push((n.clone(), cur));
            match n.as_str() { "b" | "strong" => cur.wt = cur.wt.max(700), "i" | "em" => cur.slant = true, "u" | "a" => cur.under = true, "font" | "span" => { let l = tag; for k in ["color='", "color=\"", "color:"] { if let Some(p) = l.find(k) { let v: String = l[p + k.len()..].trim_start().chars().take_while(|c| !matches!(c, '\'' | '"' | ';')).collect(); if let Some(c) = crate::qt::color(&v) { cur.col = Some(c) } break } } } _ => {} } continue } }
        if b[i] == b'&' { if let Some(e) = s[i..].find(';').filter(|e| *e < 9) { let r = match &s[i + 1..i + e] { "amp" => Some('&'), "lt" => Some('<'), "gt" => Some('>'), "quot" => Some('"'), "nbsp" => Some('\u{a0}'), "apos" => Some('\''), x => x.strip_prefix('#').and_then(|n| n.parse().ok()).and_then(char::from_u32) }; if let Some(c) = r { t.push(c); i += e + 1; continue } } }
        let c = s[i..].chars().next().unwrap(); if c == '\n' { if !t.ends_with(' ') { t.push(' ') } } else { t.push(c) } i += c.len_utf8()
    } push(&mut t, cur, st, &mut out); out
}
#[cfg(test)]
mod tests {
    use super::*;
    /// what Qt 6.11 measured with the same fonts (RICE_FONTS: a folder with them)
    #[test]
    fn as_wide_as_qt() {
        let Ok(d) = std::env::var("RICE_FONTS") else { return }; let mut t = Text::new(); for (k, f) in [("a", "GoogleSansFlex-Variable.ttf"), ("b", "MaterialSymbolsRounded.ttf"), ("c", "JetBrainsMonoNerdFont-Regular.ttf")] { for w in [400, 500, 600, 700] { let i = t.load(&format!("{d}/{f}"), 0, k != "c", 400).unwrap(); t.fams.insert((k.into(), w), i); } }
        for (k, px, wt, s, w, h) in [("a", 11.0, 400, "Działa od 1m AVATAR Wy", 120.375, 14.0), ("a", 14.0, 400, "Działa od 1m AVATAR Wy", 154.281, 18.0), ("a", 38.0, 400, "Działa od 1m AVATAR Wy", 416.328, 48.0), ("a", 14.0, 500, "Blokada i logowanie", 128.156, 18.0), ("a", 14.0, 600, "Blokada i logowanie", 132.094, 18.0), ("a", 14.0, 700, "Blokada i logowanie", 136.078, 18.0), ("a", 29.0, 700, "Dynamiczna wyspa", 272.109, 37.0), ("a", 12.0, 400, "a\nb\nc", 7.219, 45.0), ("b", 16.0, 400, "home", 15.984, 20.0), ("b", 22.0, 400, "home", 21.984, 27.0), ("c", 13.0, 400, "\u{f31b}", 12.797, 18.0)] {
            let l = t.lay(s, &Font { fam: k.into(), px, wt, letter: 0.0, tnum: false, rond: 0.0, wdth: 0.0, caps: 0, italic: false }, &Want { wide: f32::MAX, wrap: 0, elide: 3, max: 99, format: 0, lh: 1.0, tall: f32::MAX }); println!("{px} {wt} {s:?} {} (Qt {w}) {} (Qt {h})", l.w, l.h); assert!((l.w - w).abs() < 0.26 && l.h == h, "{s} {px}"); }
    }
}
