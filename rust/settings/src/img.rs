//! Pictures: read and made smaller by threads of their own, kept while somebody shows them.
use crate::{eng::{self, alive, num, ob, peek, yes}, gfx::Img, io, js::{self, Id, V}, types::{Nat, A}};
use std::{cell::{Cell, RefCell}, collections::HashMap, rc::Rc, sync::{mpsc, Arc, Mutex, OnceLock}};

pub struct Shown { /// which file it was read from (without the size)
    file: u64, pub img: Arc<Img>, pub w: f64, pub h: f64, pub n: u64, mips: RefCell<Vec<Arc<Img>>>, whole: std::cell::OnceCell<bool> }
enum Slot { Coming(Vec<Id>), Here(Rc<Shown>), Not }
struct All { m: HashMap<String, Slot>, n: u64 }
thread_local! { static ALL: RefCell<All> = RefCell::new(All { m: HashMap::new(), n: 0 }); static CUT: Cell<f64> = const { Cell::new(0.0) };
    /// pictures whose size is changing: what each waits for (the last one counts), and the one that is done waiting
    static LATE: RefCell<HashMap<Id, u64>> = RefCell::new(HashMap::new()); static NOW: Cell<Id> = const { Cell::new(0) }; }
struct Job { key: String, path: String, rw: i32, rh: i32, mode: i32 }
static DONE: Mutex<Vec<(String, Option<Img>)>> = Mutex::new(vec![]);
static JOBS: OnceLock<Mutex<mpsc::Sender<Job>>> = OnceLock::new();
fn jobs() -> &'static Mutex<mpsc::Sender<Job>> { JOBS.get_or_init(|| { let (tx, rx) = mpsc::channel::<Job>(); let rx = Arc::new(Mutex::new(rx)); for _ in 0..3 { let rx = rx.clone(); let _ = std::thread::Builder::new().stack_size(2 << 20).spawn(move || { quiet(); loop { let j = { let r = rx.lock().unwrap(); r.recv() }; let Ok(j) = j else { break }; let k = j.key.clone(); let i = std::panic::catch_unwind(|| read(&j)).ok().flatten(); DONE.lock().unwrap().push((k.clone(), i)); io::tell(io::Ev::Image(k)) } }); } Mutex::new(tx) }) }

fn load_size(o: (u32, u32), r: (i32, i32), mode: i32, svg: bool) -> Option<(u32, u32)> { if (r.0 <= 0 && r.1 <= 0) || o.0 == 0 || o.1 == 0 { return None } let keep = mode == 1 || mode == 2; let mut q = 0.0f64; if r.0 > 0 && (keep || svg || (r.0 as u32) < o.0) { q = r.0 as f64 / o.0 as f64 } if r.1 > 0 && (keep || svg || (r.1 as u32) < o.1) { let h = r.1 as f64 / o.1 as f64; if q == 0.0 { q = h } else if !keep && h < q { q = h } else if mode == 2 { q = q.max(h) } else if mode == 1 { q = q.min(h) } } if q > 0.0 { Some((((o.0 as f64 * q).round() as u32).max(1), ((o.1 as f64 * q).round() as u32).max(1))) } else { None } }
fn read(j: &Job) -> Option<Img> {
    if let Some(n) = j.path.strip_prefix("image://rs/") { let p = crate::serv::pic(n.parse().ok()?)?; let Some((w, h)) = load_size((p.w as u32, p.h as u32), (j.rw, j.rh), j.mode, false).filter(|s| *s != (p.w as u32, p.h as u32)) else { return Some(Img { w: p.w, h: p.h, d: p.d.clone() }) }; let b: Vec<u8> = p.d.iter().flat_map(|v| v.to_ne_bytes()).collect(); let r = scaled::<4>(&b, p.w as usize, p.h as usize, w as usize, h as usize); return Some(Img { w: w as i32, h: h as i32, d: r.chunks_exact(4).map(|c| u32::from_ne_bytes([c[0], c[1], c[2], c[3]])).collect() }) }
    if let Some(n) = j.path.strip_prefix("icon:") { let s = format!("{}/iconfile.sh", crate::view::path("")); let o = std::process::Command::new("bash").args([&s, n]).stdin(std::process::Stdio::null()).stderr(std::process::Stdio::null()).output().ok()?; let p = String::from_utf8_lossy(&o.stdout).lines().find_map(|l| l.split_once('\t').map(|x| x.1.trim().to_string())).filter(|p| !p.is_empty())?; return read(&Job { key: String::new(), path: p, rw: j.rw, rh: j.rh, mode: j.mode }) }
    if let Some(t) = j.path.strip_prefix("data:image/svg+xml") { return svg(t.split_once(',')?.1.as_bytes(), j) } let b = std::fs::read(&j.path).ok()?; if let Some((w, h, d)) = plain(&b) { return Some(match load_size((w as u32, h as u32), (j.rw, j.rh), j.mode, false).filter(|s| *s != (w as u32, h as u32)) { Some((nw, nh)) => Img { w: nw as i32, h: nh as i32, d: scaled::<3>(d, w, h, nw as usize, nh as usize).chunks_exact(3).map(|p| pre(p[0], p[1], p[2], 255)).collect() }, None => Img { w: w as i32, h: h as i32, d: d.chunks_exact(3).map(|p| 0xff000000 | (p[0] as u32) << 16 | (p[1] as u32) << 8 | p[2] as u32).collect() } }) } let head = String::from_utf8_lossy(&b[..b.len().min(400)]).into_owned(); if j.path.ends_with(".svg") || j.path.ends_with(".svgz") || head.contains("<svg") || (head.starts_with("<?xml") && !head.contains("<html")) { return svg(&b, j) }
    let r = image::ImageReader::new(std::io::Cursor::new(&b)).with_guessed_format().ok()?; let d = match r.decode() { Ok(d) => d, Err(_) => other(&j.path)? }; if let Some((w, h)) = load_size((d.width(), d.height()), (j.rw, j.rh), j.mode, false) { if (w, h) != (d.width(), d.height()) { let (a, b, w, h) = (d.width() as usize, d.height() as usize, w as usize, h as usize); let o = Some(Img { w: w as i32, h: h as i32, d: if let image::DynamicImage::ImageRgb8(r) = &d { scaled::<3>(r.as_raw(), a, b, w, h).chunks_exact(3).map(|p| pre(p[0], p[1], p[2], 255)).collect() } else { scaled::<4>(d.into_rgba8().as_raw(), a, b, w, h).chunks_exact(4).map(|p| pre(p[0], p[1], p[2], p[3])).collect() } }); return o } }
    let d = d.into_rgba8(); let (w, h) = (d.width() as i32, d.height() as i32); Some(Img { w, h, d: d.as_raw().chunks_exact(4).map(|p| pre(p[0], p[1], p[2], p[3])).collect() })
}
/// a PPM (what grim writes quickest): how wide, how high, and its points
fn plain(b: &[u8]) -> Option<(usize, usize, &[u8])> {
    let mut at = b.strip_prefix(b"P6").map(|_| 2)?; let mut v = [0usize; 3];
    for n in &mut v { loop { match *b.get(at)? { b'#' => while *b.get(at)? != b'\n' { at += 1 }, c if c.is_ascii_whitespace() => at += 1, _ => break } } while let Some(c) = b.get(at).filter(|c| c.is_ascii_digit()) { *n = n.checked_mul(10)?.checked_add((c - b'0') as usize)?; at += 1 } }
    let (w, h) = (v[0], v[1]); if v[2] != 255 || w == 0 || h == 0 || w > 32768 || h > 32768 { return None } Some((w, h, b.get(at + 1..at + 1 + w * h * 3)?))
}
/// what reads pictures gives way to what draws the window
fn quiet() { extern "C" { fn nice(n: i32) -> i32; } unsafe { nice(10); } }
/// a picture of N bytes for each pixel in another size (a triangle when it gets smaller, Catmull-Rom when it gets larger): up and down first, then across
fn scaled<const N: usize>(d: &[u8], w: usize, h: usize, nw: usize, nh: usize) -> Vec<u8> {
    let cubic = nw >= w; let parts = |from: usize, to: usize| -> Vec<(usize, Vec<f32>)> { let ratio = from as f32 / to as f32; let s = ratio.max(1.0); let reach = if cubic { 2.0 } else { 1.0 } * s;
        let k = |x: f32| { let a = x.abs(); if !cubic { (1.0 - a).max(0.0) } else if a < 1.0 { (1.5 * a - 2.5) * a * a + 1.0 } else if a < 2.0 { ((-0.5 * a + 2.5) * a - 4.0) * a + 2.0 } else { 0.0 } };
        (0..to).map(|o| { let x = (o as f32 + 0.5) * ratio; let l = ((x - reach).floor().max(0.0) as usize).min(from - 1); let r = ((x + reach).ceil() as usize).clamp(l + 1, from); let x = x - 0.5; let v: Vec<f32> = (l..r).map(|i| k((i as f32 - x) / s)).collect(); let t: f32 = v.iter().sum(); (l, v.iter().map(|q| q / t).collect()) }).collect() };
    let (ys, xs) = (parts(h, nh), parts(w, nw)); let mut out = Vec::with_capacity(nw * nh * N); let mut row = vec![0.0f32; w * N];
    for (top, v) in &ys { row.fill(0.0); for (i, k) in v.iter().enumerate() { for (a, b) in row.iter_mut().zip(&d[(top + i) * w * N..][..w * N]) { *a += *b as f32 * k } }
        for (left, v) in &xs { let mut s = [0.0f32; N]; for (p, k) in row[left * N..].chunks_exact(N).zip(v) { for n in 0..N { s[n] += p[n] * k } } out.extend(s.map(|q| (q + 0.5).clamp(0.0, 255.0) as u8)) } } out
}
/// kinds of pictures this program does not read itself (AVIF, HEIC, JPEG XL ...): ffmpeg does
fn other(p: &str) -> Option<image::DynamicImage> { if !p.starts_with('/') { return None } let o = std::process::Command::new("ffmpeg").args(["-v", "error", "-nostdin", "-i", p, "-frames:v", "1", "-c:v", "png", "-f", "image2pipe", "-"]).stdin(std::process::Stdio::null()).stderr(std::process::Stdio::null()).output().ok()?; image::load_from_memory_with_format(&o.stdout, image::ImageFormat::Png).ok() }
pub fn open(p: &str) -> Option<Img> { read(&Job { key: String::new(), path: p.into(), rw: 0, rh: 0, mode: 0 }) }
#[inline] pub fn pre(r: u8, g: u8, b: u8, a: u8) -> u32 { let q = |v: u8| (v as u32 * a as u32 + 127) / 255; (a as u32) << 24 | q(r) << 16 | q(g) << 8 | q(b) }
fn svg(b: &[u8], j: &Job) -> Option<Img> { let o = resvg::usvg::Options { resources_dir: std::path::Path::new(&j.path).parent().map(|p| p.to_path_buf()), ..Default::default() }; let t = resvg::usvg::Tree::from_data(b, &o).ok()?; let s = t.size(); let (ow, oh) = (s.width().round().max(1.0) as u32, s.height().round().max(1.0) as u32); let (w, h) = load_size((ow, oh), (j.rw, j.rh), j.mode, true).unwrap_or((ow, oh)); let mut p = tiny_skia::Pixmap::new(w.min(4096), h.min(4096))?; resvg::render(&t, tiny_skia::Transform::from_scale(w as f32 / s.width(), h as f32 / s.height()), &mut p.as_mut()); Some(from_pixmap(&p)) }
pub fn from_pixmap(p: &tiny_skia::Pixmap) -> Img { Img { w: p.width() as i32, h: p.height() as i32, d: p.data().chunks_exact(4).map(|c| (c[3] as u32) << 24 | (c[0] as u32) << 16 | (c[1] as u32) << 8 | c[2] as u32).collect() } }

fn asked(i: Id) -> (String, i32, i32, i32) {
    let a = A(); let s = peek(i, a.source).s(); if ob(i).ty == crate::types::T::IconImage { let n = (num(i, a.width).min(num(i, a.height)) * crate::wl::scale()).round() as i32; return (s.to_string(), n, n, 1) } let mut w = num(i, a.sw) as i32; let mut h = num(i, a.sh) as i32; if let V::J(j) = peek(i, a.ssize) { w = js::from(js::gets(j.0, "width").0).num() as i32; h = js::from(js::gets(j.0, "height").0).num() as i32 } (s.to_string(), w, h, num(i, a.fillMode) as i32)
}
pub fn file_of(s: &str) -> String { if let Some(n) = s.strip_prefix("image://icon/") { return crate::qt::icon(n.split('?').next().unwrap()) } if s.is_empty() { return String::new() } let p = crate::view::path(s); if p.contains('%') { let b = p.as_bytes(); let mut o = vec![]; let mut k = 0; while k < b.len() { if b[k] == b'%' && k + 2 < b.len() { if let Ok(v) = u8::from_str_radix(&p[k + 1..k + 3], 16) { o.push(v); k += 3; continue } } o.push(b[k]); k += 1 } let q = String::from_utf8_lossy(&o).into_owned(); if !std::path::Path::new(&p).exists() { return q } } p }
/// what an Image shows now; asks for it when it is another one
pub fn state(i: Id) -> V {
    let (s, w, h, mode) = asked(i); let old = eng::pr(i, eng::cell(i, A().img).unwrap()).val.num(); let next = V::F(old + 1.0); if s.is_empty() { ob(i).n = Nat::None; return next } if s.starts_with("itemgrabber:") { match crate::draw::grabbed(&s) { Some(m) => shown_(i, m), None => if !matches!(ob(i).n, Nat::Image(_)) { ob(i).n = Nat::Conn(2) } } return next } let keep = yes(i, A().keep);
    let path = if s.starts_with("data:") || s.starts_with("image://rs/") { s.to_string() } else { let p = file_of(&s); p.split('?').next().unwrap_or("").to_string() }; let stamp = if yes(i, eng_at("cache")) { String::new() } else { std::fs::metadata(&path).and_then(|m| m.modified()).ok().and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok()).map(|d| d.as_millis().to_string()).unwrap_or_default() }; let rev = s.split_once('?').map(|x| x.1).unwrap_or(""); let key = format!("{path}|{w}|{h}|{}|{stamp}|{rev}", if w > 0 || h > 0 { mode } else { 0 });
    // the same file in another size: what is there stays until the new one has come, and it is only asked for when the size has stopped changing
    let file = file_no(&key); let same = matches!(&ob(i).n, Nat::Image(r) if r.file == file);
    if same && yes(i, A().async_) && NOW.get() != i && !ALL.with(|a| matches!(a.borrow().m.get(&key), Some(Slot::Here(_)))) {
        let n = LATE.with(|l| { let mut l = l.borrow_mut(); let n = l.get(&i).copied().unwrap_or(0) + 1; l.insert(i, n); n });
        io::later_do(110.0, Box::new(move || { if LATE.with(|l| l.borrow().get(&i) != Some(&n)) { return } LATE.with(|l| l.borrow_mut().remove(&i)); if alive(i) { NOW.set(i); eng::poke(i, A().img); num(i, A().img); NOW.set(0); eng::flush(); eng::e().redraw = true } })); return V::F(old)
    }
    LATE.with(|l| l.borrow_mut().remove(&i));
    ALL.with(|a| { let mut a = a.borrow_mut(); match a.m.get_mut(&key) { Some(Slot::Here(r)) => { ob(i).n = Nat::Image(r.clone()) } Some(Slot::Coming(v)) => { if !v.contains(&i) { v.push(i) } if !keep && !same { ob(i).n = Nat::Conn(1) } } Some(Slot::Not) => ob(i).n = Nat::Conn(2), None => {
        if !yes(i, A().async_) { /* (ready again: Qt says so, though it was ready before) */ if matches!(ob(i).n, Nat::Image(_)) { io::later_do(0.0, Box::new(move || if alive(i) && status(i) == 1.0 { eng::emit(i, eng::changed_name(A().status), &[]) })) } let r = read(&Job { key: key.clone(), path: path.clone(), rw: w, rh: h, mode }); finish(&mut a, &key, r); if let Some(Slot::Here(r)) = a.m.get(&key) { ob(i).n = Nat::Image(r.clone()) } else { ob(i).n = Nat::Conn(2) } }
        else { a.m.insert(key.clone(), Slot::Coming(vec![i])); if !(keep || same) || !matches!(ob(i).n, Nat::Image(_)) { ob(i).n = Nat::Conn(1) } let _ = jobs().lock().unwrap().send(Job { key: key.clone(), path, rw: w, rh: h, mode }); } } } }); next
}
/// a picture that comes from somewhere else (ScreencopyView)
pub fn shown(i: Id, m: Img) { shown_(i, Arc::new(m)) }
fn shown_(i: Id, m: Arc<Img>) { let n = ALL.with(|a| { let mut a = a.borrow_mut(); a.n += 1; a.n }); ob(i).n = Nat::Image(Rc::new(Shown { file: 0, w: m.w as f64, h: m.h as f64, img: m, n, mips: RefCell::new(vec![]), whole: Default::default() })) }
/// path, time and the rest of a key, without the size and the way it is fitted
fn file_no(key: &str) -> u64 { use std::hash::{Hash, Hasher}; let mut h = std::hash::DefaultHasher::new(); let p: Vec<&str> = key.rsplitn(6, '|').collect(); if p.len() < 6 { return 0 } (p[5], p[1], p[0]).hash(&mut h); h.finish() | 1 }
fn eng_at(s: &str) -> js::Atom { js::at(s) }
fn finish(a: &mut All, key: &str, r: Option<Img>) { a.n += 1; let n = a.n; a.m.insert(key.to_string(), match r { Some(i) => { let (w, h) = (i.w as f64, i.h as f64); Slot::Here(Rc::new(Shown { file: file_no(key), img: Arc::new(i), w, h, n, mips: RefCell::new(vec![]), whole: Default::default() })) } None => Slot::Not }); }
pub fn arrived(_: &str) { let v = std::mem::take(&mut *DONE.lock().unwrap()); for (k, r) in v { let who = ALL.with(|a| { let mut a = a.borrow_mut(); let w = if let Some(Slot::Coming(w)) = a.m.remove(&k) { w } else { vec![] }; finish(&mut a, &k, r); w }); for i in who { if alive(i) { eng::poke(i, A().img); num(i, A().status); } } } }
/// pictures nobody shows any more
pub fn tidy() { ALL.with(|a| a.borrow_mut().m.retain(|_, s| match s { Slot::Here(r) => Rc::strong_count(r) > 1, Slot::Not => false, _ => true })) }
pub fn size(i: Id) -> (f64, f64) { match &ob(i).n { Nat::Image(s) => (s.w, s.h), _ => { let (_, w, h, _) = asked(i); if !matches!(ob(i).n, Nat::None) { (w.max(0) as f64, h.max(0) as f64) } else { (0.0, 0.0) } } } }
pub fn status(i: Id) -> f64 { match &ob(i).n { Nat::Image(_) => 1.0, Nat::Conn(1) => 2.0, Nat::Conn(2) => 3.0, _ => 0.0 } }
pub fn painted(i: Id) -> (f64, f64) { num(i, A().img); let (w, h) = (num(i, A().width), num(i, A().height)); let (iw, ih) = size(i); if iw <= 0.0 || ih <= 0.0 { return (0.0, 0.0) } match num(i, A().fillMode) as i32 { 1 => { let k = (w / iw).min(h / ih); (iw * k, ih * k) } 2 => { let k = (w / iw).max(h / ih); (iw * k, ih * k) } 6 => (iw, ih), _ => (w, h) } }
impl Shown {
    /// no pixel of it lets anything through
    pub fn whole(&self) -> bool { *self.whole.get_or_init(|| self.img.d.iter().all(|p| p >> 24 == 255)) }
    /// the picture itself, or a smaller one made of it when it is shown much smaller
    pub fn at(&self, scale: f32) -> (Arc<Img>, f32, u64) {
        let mut l = 0; let mut s = scale; while s < 0.6 && l < 8 { s *= 2.0; l += 1 } if l == 0 || self.img.w < 4 || self.img.h < 4 { return (self.img.clone(), 1.0, self.n * 16) }
        let mut m = self.mips.borrow_mut(); while m.len() < l { let p = m.last().unwrap_or(&self.img).clone(); if p.w < 2 || p.h < 2 { break } m.push(Arc::new(half(&p))) } let l = l.min(m.len()); let p = m[l - 1].clone(); let k = p.w as f32 / self.img.w as f32; (p, k, self.n * 16 + l as u64)
    }
}
pub fn half(p: &Img) -> Img { let (w, h) = (((p.w + 1) / 2).max(1), ((p.h + 1) / 2).max(1)); let mut d = Vec::with_capacity((w * h) as usize); let pw = p.w as usize; let m = 0x00ff00ffu32;
    for y in 0..h { let y0 = (y as i64 * p.h as i64 / h as i64) as i32; let y1 = (y0 + 1).min(p.h - 1); let (a, b) = (&p.d[y0 as usize * pw..][..pw], &p.d[y1 as usize * pw..][..pw]);
        for x in 0..w { let x0 = (x as i64 * p.w as i64 / w as i64) as usize; let x1 = (x0 + 1).min(pw - 1); let q = [a[x0], a[x1], b[x0], b[x1]]; let (mut rb, mut ag) = (0x00020002, 0x00020002); for v in q { rb += v & m; ag += v >> 8 & m } d.push((rb >> 2 & m) | (ag >> 2 & m) << 8) } } Img { w, h, d } }

#[cfg(test)] mod tests {
    #[test] fn ppm() { let mut b = b"P6\n# grim\n2 1\n255\n".to_vec(); b.extend([1, 2, 3, 250, 251, 252]); assert_eq!(super::plain(&b), Some((2, 1, &[1u8, 2, 3, 250, 251, 252][..]))); b.pop(); assert_eq!(super::plain(&b), None); assert_eq!(super::plain(b"P6 9"), None) }
    #[test] fn sizes() { let (w, h) = (97usize, 61usize); let d: Vec<u8> = (0..w * h * 3).map(|i| (i * 7919 % 251) as u8).collect(); let b = image::RgbImage::from_raw(w as u32, h as u32, d.clone()).unwrap(); for (nw, nh) in [(31usize, 20usize), (96, 61), (200, 130)] { let t = if nw < w { image::imageops::FilterType::Triangle } else { image::imageops::FilterType::CatmullRom }; let a = image::imageops::resize(&b, nw as u32, nh as u32, t); let o = super::scaled::<3>(&d, w, h, nw, nh); assert_eq!(a.as_raw().len(), o.len()); for (x, y) in a.as_raw().iter().zip(&o) { assert!((*x as i32 - *y as i32).abs() <= 1, "{x} {y}") } } }
}

/// a picture into a PNG file (a screenshot, a sketch); light packing: a whole screen has to be quick
pub fn write(m: &Img, path: &str) -> bool {
    use image::{codecs::png::{CompressionType, FilterType, PngEncoder}, ImageEncoder}; let path = file_of(path); let path = path.split('?').next().unwrap_or(""); if m.w <= 0 || m.h <= 0 || path.is_empty() { return false }
    let solid = m.d.iter().all(|c| c >> 24 == 255); let mut d = Vec::with_capacity(m.d.len() * if solid { 3 } else { 4 });
    for c in &m.d { let (a, r, g, b) = (c >> 24, c >> 16 & 255, c >> 8 & 255, c & 255); if solid { d.extend([r as u8, g as u8, b as u8]) } else { let u = |v: u32| if a == 0 { 0 } else { ((v * 255 + a / 2) / a).min(255) as u8 }; d.extend([u(r), u(g), u(b), a as u8]) } }
    let Ok(o) = std::fs::File::create(path) else { return false }; let mut o = std::io::BufWriter::with_capacity(1 << 18, o); let ok = PngEncoder::new_with_quality(&mut o, CompressionType::Fast, FilterType::Sub).write_image(&d, m.w as u32, m.h as u32, if solid { image::ExtendedColorType::Rgb8 } else { image::ExtendedColorType::Rgba8 }).is_ok(); std::io::Write::flush(&mut o).is_ok() && ok
}
