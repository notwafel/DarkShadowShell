//! MediaPlayer, AudioOutput and VideoOutput: ffmpeg takes the file apart, pacat (or pw-cat) makes the sound, the pictures are painted by us.
//! One clock runs for both; a pause or a jump ends the programs and starts them again at the new place.
use crate::{eng::{self, alive, cell, e, emit, num, ob, peek, set_raw, yes}, gfx::Img, io, js::{self, at, Id, JSValue, V}, types::{Nat, A, T}};
use std::{cell::RefCell, collections::VecDeque, io::{Read, Write}, os::fd::AsRawFd, process::{Child, Command, Stdio}, sync::{atomic::{AtomicBool, AtomicU32, Ordering::Relaxed}, Arc, Mutex}, time::{Duration, Instant}};

const AHEAD: f64 = 0.08;
#[derive(Default, Clone, Debug)]
pub struct Info { dur: f64, w: i32, h: i32, fps: f64, video: bool, audio: bool, /// nobody wrote which colors these are: a large picture has those of television
    hd: bool, bad: String }
/// what the threads of one run share
struct Run { stop: AtomicBool, t0: Mutex<Option<Instant>>, ready: AtomicU32, need: u32, from: f64, rate: f64, vol: Arc<AtomicU32>, pics: Mutex<VecDeque<(f64, Arc<Img>)>>, kids: Mutex<Vec<Child>>, ended: AtomicU32, one: bool }
impl Run {
    fn here(&self) { if self.ready.fetch_add(1, Relaxed) + 1 == self.need { *self.t0.lock().unwrap() = Some(Instant::now() + Duration::from_secs_f64(AHEAD)) } }
    /// seconds of the file that went by since it started (below 0: not yet)
    fn went(&self) -> Option<f64> { self.t0.lock().unwrap().map(|t| { let n = Instant::now(); if n >= t { (n - t).as_secs_f64() } else { -(t - n).as_secs_f64() } }) }
    fn now(&self) -> f64 { self.from + self.went().unwrap_or(0.0).max(0.0) * self.rate }
    fn end(&self) { self.stop.store(true, Relaxed); for mut k in std::mem::take(&mut *self.kids.lock().unwrap()) { let _ = k.kill(); let _ = io::small().spawn(move || { let _ = k.wait(); }); } }
}
#[derive(Default)]
pub struct Player { info: Option<Info>, serial: u32, path: String, said: f64, want: bool, run: Option<Arc<Run>>, vol: Arc<AtomicU32>, pic: Option<(Arc<Img>, u64)>, still: Option<Arc<Run>>, next: Option<f64>, size: (i32, i32), wide: f64, ticking: bool }
thread_local! { static ALL: RefCell<Vec<Id>> = const { RefCell::new(vec![]) }; static N: std::cell::Cell<u64> = const { std::cell::Cell::new(1) }; }
fn me(i: Id) -> &'static mut Player { if let Nat::Play(p) = &mut ob(i).n { p } else { Box::leak(Default::default()) } }
fn set(i: Id, k: &str, v: V) { if let Some(c) = cell(i, at(k)) { set_raw(i, c, v) } }
fn state(i: Id, s: i32) { set(i, "playbackState", V::F(s as f64)); set(i, "playing", V::B(s == 1)); eng::flush_soon() }
fn status(i: Id, s: i32) { set(i, "mediaStatus", V::F(s as f64)); eng::flush_soon() }
fn tell_pos(i: Id, ms: f64) { me(i).said = ms; set(i, "position", V::F(ms)) }
fn st(i: Id) -> i32 { num(i, at("playbackState")) as i32 }

fn probe(p: &str) -> Info {
    let o = Command::new("ffprobe").args(["-v", "error", "-show_entries", "stream=codec_type,width,height,avg_frame_rate,r_frame_rate,color_space:stream_disposition=attached_pic:stream_side_data=rotation:format=duration", "-of", "default=nw=0", p]).stdin(Stdio::null()).output(); let mut r = Info { fps: 30.0, ..Default::default() };
    let o = match o { Ok(o) => o, Err(_) => { r.bad = "ffmpeg is missing".into(); return r } }; let t = String::from_utf8_lossy(&o.stdout).into_owned(); let rate = |v: &str| { let (a, b) = v.split_once('/').unwrap_or((v, "1")); let (a, b) = (a.parse::<f64>().unwrap_or(0.0), b.parse::<f64>().unwrap_or(0.0)); if b > 0.0 { a / b } else { 0.0 } };
    for s in t.split("[STREAM]").skip(1) { let g = |k: &str| s.lines().find_map(|l| l.trim().strip_prefix(k)).unwrap_or("").to_string(); match g("codec_type=").as_str() { "audio" => r.audio = true, "video" if g("DISPOSITION:attached_pic=") != "1" && !r.video => { r.video = true; r.w = g("width=").parse().unwrap_or(0); r.h = g("height=").parse().unwrap_or(0); let f = rate(&g("avg_frame_rate=")); let f = if f > 0.0 { f } else { rate(&g("r_frame_rate=")) }; r.fps = if f > 0.0 { f.min(60.0) } else { 30.0 }; r.hd = r.h > 576 && matches!(g("color_space=").as_str(), "" | "unknown"); let turn = g("rotation=").parse::<f64>().unwrap_or(0.0).abs() as i32 % 180; if turn == 90 { std::mem::swap(&mut r.w, &mut r.h) } } _ => {} } }
    r.dur = t.split("[FORMAT]").nth(1).and_then(|f| f.lines().find_map(|l| l.trim().strip_prefix("duration="))).and_then(|d| d.parse().ok()).unwrap_or(0.0); if !r.audio && !r.video { r.bad = String::from_utf8_lossy(&o.stderr).lines().next().map(|l| l.rsplit(": ").next().unwrap_or(l).to_string()).filter(|l| !l.is_empty()).unwrap_or("Could not open file".into()) } r
}
fn ff(from: f64, path: &str) -> Command { let mut c = Command::new("ffmpeg"); c.args(["-v", "error", "-nostdin"]); if from > 0.0 { c.args(["-ss", &format!("{from:.3}")]); } c.args(["-i", path]).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::null()); c }
fn sink() -> Option<Child> {
    for a in [&["pacat", "--playback", "--raw", "--format=s16le", "--rate=48000", "--channels=2", "--latency-msec=60", "--client-name=DarkShadow Player", "--stream-name=Player"][..], &["pw-cat", "--playback", "--raw", "--format=s16", "--rate=48000", "--channels=2", "--latency=60ms", "-"][..]] { if let Ok(k) = Command::new(a[0]).args(&a[1..]).stdin(Stdio::piped()).stdout(Stdio::null()).stderr(Stdio::null()).spawn() { return Some(k) } } None
}
extern "C" { fn fcntl(fd: i32, c: i32, v: i32) -> i32; }
/// the sound: a piece goes out a little before it is time for it
fn sound(r: Arc<Run>, path: String) {
    let mut c = ff(r.from, &path); c.args(["-vn", "-map", "0:a:0"]); if (r.rate - 1.0).abs() > 0.001 { let (mut k, mut f) = (r.rate, vec![]); while k < 0.5 { f.push("atempo=0.5".to_string()); k *= 2.0 } f.push(format!("atempo={k:.4}")); c.args(["-af", &f.join(",")]); } c.args(["-f", "s16le", "-ac", "2", "-ar", "48000", "pipe:1"]);
    let Ok(mut k) = c.spawn() else { r.here(); r.ended.fetch_add(1, Relaxed); return }; let mut out = k.stdout.take().unwrap(); r.kids.lock().unwrap().push(k); let mut to = None; let mut b = vec![0u8; 48000 / 50 * 4]; let mut n = 0u64; let mut first = true;
    while !r.stop.load(Relaxed) {
        let mut got = 0; while got < b.len() { match out.read(&mut b[got..]) { Ok(0) | Err(_) => break, Ok(n) => got += n } } if first { first = false; if got > 0 { if let Some(mut s) = sink() { to = s.stdin.take(); if let Some(f) = &to { unsafe { fcntl(f.as_raw_fd(), 1031, 4096); } } r.kids.lock().unwrap().push(s) } } r.here() } if got == 0 { break }
        while r.t0.lock().unwrap().is_none() { if r.stop.load(Relaxed) { return } std::thread::sleep(Duration::from_millis(2)) }
        let due = n as f64 / 192000.0 - AHEAD; loop { let Some(w) = r.went() else { break }; if w >= due || r.stop.load(Relaxed) { break } std::thread::sleep(Duration::from_secs_f64((due - w).min(0.02))) } if r.stop.load(Relaxed) { return }
        let v = f32::from_bits(r.vol.load(Relaxed)); if v < 0.9999 { for s in b[..got].chunks_exact_mut(2) { let x = (i16::from_ne_bytes([s[0], s[1]]) as f32 * v) as i16; s.copy_from_slice(&x.to_ne_bytes()) } } if let Some(w) = &mut to { if w.write_all(&b[..got]).is_err() { to = None } } n += got as u64; if got < b.len() { break }
    }
    // what is still on its way is heard to its end
    let end = n as f64 / 192000.0; while !r.stop.load(Relaxed) && r.went().unwrap_or(end) < end { std::thread::sleep(Duration::from_millis(10)) } r.ended.fetch_add(1, Relaxed);
}
/// the pictures, each with its time
fn sight(r: Arc<Run>, path: String, w: i32, h: i32, fps: f64, hd: bool) {
    let mut c = ff(r.from, &path); let mut f = String::new(); if (r.rate - 1.0).abs() > 0.001 { f += &format!("setpts=PTS/{:.4},", r.rate) } if !r.one { f += &format!("fps={fps:.3},") } f += &format!("scale={w}:{h}:flags=bilinear{},format=bgra", if hd { ":in_color_matrix=bt709" } else { "" }); c.args(["-an", "-sn", "-map", "0:v:0", "-vf", &f]); if r.one { c.args(["-frames:v", "1"]); } c.args(["-f", "rawvideo", "pipe:1"]);
    let Ok(mut k) = c.spawn() else { r.here(); r.ended.fetch_add(1, Relaxed); return }; let mut out = k.stdout.take().unwrap(); unsafe { fcntl(out.as_raw_fd(), 1031, 1 << 20); } r.kids.lock().unwrap().push(k); let len = (w * h) as usize; let mut n = 0u64;
    while !r.stop.load(Relaxed) {
        let mut d = vec![0u32; len]; { let b = unsafe { std::slice::from_raw_parts_mut(d.as_mut_ptr() as *mut u8, len * 4) }; if out.read_exact(b).is_err() { break } } let t = n as f64 / fps; n += 1; let first = n == 1; let late = !first && r.went().is_some_and(|w| w > t + 1.5 / fps) && !r.pics.lock().unwrap().is_empty();
        if !late { while !r.stop.load(Relaxed) && r.pics.lock().unwrap().len() > 2 { std::thread::sleep(Duration::from_millis(2)) } r.pics.lock().unwrap().push_back((t, Arc::new(Img { w, h, d }))) } if first { r.here(); io::tell(io::Ev::Call(Box::new(tick))) }
    }
    if n == 0 { r.here() } let end = n as f64 / fps; while !r.stop.load(Relaxed) && !r.one && r.went().unwrap_or(end) < end { std::thread::sleep(Duration::from_millis(5)) } r.ended.fetch_add(1, Relaxed); if r.one { io::tell(io::Ev::Call(Box::new(tick))) }
}

fn screen(i: Id) -> Id { peek(i, at("videoOutput")).o() }
/// how large the pictures have to be for the place they are shown in
fn fit(i: Id) -> (i32, i32) { let f = me(i).info.clone().unwrap_or_default(); if f.w <= 0 || f.h <= 0 { return (0, 0) } let o = screen(i); let (mut k, m) = (1.0f64, crate::wl::scale()); if alive(o) { let (w, h) = eng::quiet(|| (num(o, A().width), num(o, A().height))); if w > 1.0 && h > 1.0 { let (a, b) = (w * m / f.w as f64, h * m / f.h as f64); k = if num(o, A().fillMode) as i32 == 2 { a.max(b) } else { a.min(b) } } else { k = 640.0 / f.w as f64 } } let k = k.min(1.0); (((f.w as f64 * k).round() as i32).max(2), ((f.h as f64 * k).round() as i32).max(2)) }
fn halt(i: Id) { let p = me(i); if let Some(r) = p.run.take() { r.end() } if let Some(r) = p.still.take() { r.end() } p.next = None }
fn loud(i: Id) { let o = peek(i, at("audioOutput")).o(); let v = if !alive(o) || yes(o, at("muted")) { 0.0 } else { num(o, at("volume")).clamp(0.0, 1.0) }; me(i).vol.store((v as f32).to_bits(), Relaxed) }
fn go(i: Id, from: f64) {
    halt(i); loud(i); let (w, h) = fit(i); let p = me(i); let Some(f) = p.info.clone() else { return }; let seen = f.video && w > 0; let need = f.audio as u32 + seen as u32; if need == 0 { return } let rate = num(i, at("playbackRate")).clamp(0.1, 8.0); p.size = (w, h);
    let r = Arc::new(Run { stop: AtomicBool::new(false), t0: Mutex::new(None), ready: AtomicU32::new(0), need, from, rate, vol: p.vol.clone(), pics: Default::default(), kids: Default::default(), ended: AtomicU32::new(0), one: false }); p.run = Some(r.clone()); let path = p.path.clone();
    if f.audio { let (r, path) = (r.clone(), path.clone()); let _ = std::thread::Builder::new().stack_size(256 << 10).spawn(move || sound(r, path)); } if seen { let _ = std::thread::Builder::new().stack_size(256 << 10).spawn(move || sight(r, path, w, h, f.fps, f.hd)); } keep(i)
}
/// one picture, while it does not play
fn still(i: Id, at_: f64) { let (w, h) = fit(i); let p = me(i); let Some(f) = p.info.clone() else { return }; if !f.video || w <= 0 { return } if p.still.is_some() { p.next = Some(at_); return } p.size = (w, h); let from = at_.min((f.dur - 1.0 / f.fps).max(0.0)); let r = Arc::new(Run { stop: AtomicBool::new(false), t0: Mutex::new(None), ready: AtomicU32::new(0), need: 1, from, rate: 1.0, vol: p.vol.clone(), pics: Default::default(), kids: Default::default(), ended: AtomicU32::new(0), one: true }); p.still = Some(r.clone()); let path = p.path.clone(); let _ = std::thread::Builder::new().stack_size(256 << 10).spawn(move || sight(r, path, w, h, f.fps, f.hd)); }
/// it is looked at now and then, also when nobody sees the window
fn keep(i: Id) { if std::mem::replace(&mut me(i).ticking, true) { return } io::later_do(40.0, Box::new(move || { if !alive(i) { return } me(i).ticking = false; if me(i).run.is_some() { look(i); if alive(i) && me(i).run.is_some() { keep(i) } } })) }

pub fn changed(i: Id, a: js::Atom) {
    match ob(i).ty {
        T::AudioOutput => { for p in ALL.with(|a| a.borrow().clone()) { if alive(p) { loud(p) } } }
        T::MediaPlayer => { if !ob(i).done { return } ALL.with(|a| { let mut a = a.borrow_mut(); if !a.contains(&i) { a.push(i) } });
            if a == A().position { let v = num(i, A().position); if (v - me(i).said).abs() < 0.01 { return } seek(i, v) }
            else if a == at("playbackRate") { if let Some(r) = me(i).run.clone() { let n = r.now(); go(i, n) } }
            else if a == A().source || a == 0 { let s = peek(i, A().source).s(); let path = crate::img::file_of(&s); if path == me(i).path && a != 0 && !path.is_empty() && me(i).info.as_ref().is_some_and(|f| f.bad.is_empty()) { halt(i); state(i, 0); tell_pos(i, 0.0); status(i, 2); return } load(i, path) } }
        _ => {}
    }
}
fn load(i: Id, path: String) {
    halt(i); let p = me(i); p.serial += 1; p.path = path.clone(); p.info = None; p.pic = None; p.wide = 0.0; let n = p.serial; if st(i) != 0 { state(i, 0) } tell_pos(i, 0.0); set(i, "duration", V::F(0.0)); if path.is_empty() { status(i, 0); return } status(i, 1);
    let _ = std::thread::Builder::new().stack_size(256 << 10).spawn(move || { let f = probe(&path); io::tell(io::Ev::Call(Box::new(move || { if !alive(i) || me(i).serial != n { return } let ok = f.bad.is_empty(); me(i).info = Some(f.clone()); set(i, "hasVideo", V::B(f.video)); set(i, "hasAudio", V::B(f.audio)); set(i, "seekable", V::B(ok)); let o = screen(i); if alive(o) { eng::poke(o, A().implicitWidth); eng::poke(o, A().implicitHeight); eng::poke(o, at("contentRect")) }
        if !ok { me(i).want = false; status(i, 7); set(i, "error", V::F(2.0)); set(i, "errorString", V::S(f.bad.as_str().into())); let m = js::Jv(js::text(&f.bad)); emit(i, at("errorOccurred"), &[js::to(&V::F(2.0)), m.0]); return } set(i, "duration", V::F((f.dur * 1000.0).round())); eng::flush_soon(); status(i, 2); if !alive(i) { return } let at_ = num(i, A().position) / 1000.0; if std::mem::take(&mut me(i).want) { go(i, at_); if st(i) != 1 { state(i, 1) } status(i, 5) } else if me(i).pic.is_none() && me(i).still.is_none() { still(i, at_) } }))) });
}
fn seek(i: Id, ms: f64) { let Some(f) = me(i).info.clone() else { me(i).said = ms; return }; let s = (ms / 1000.0).clamp(0.0, f.dur.max(0.0)); tell_pos(i, s * 1000.0); if num(i, at("mediaStatus")) as i32 == 6 { status(i, 2) } if !alive(i) { return } if me(i).run.is_some() { go(i, s) } else { still(i, s) } }
pub fn call(i: Id, n: &str, a: &[JSValue]) -> JSValue {
    match n {
        "play" => { ALL.with(|a| { let mut a = a.borrow_mut(); if !a.contains(&i) { a.push(i) } }); match &me(i).info { None => { me(i).want = !me(i).path.is_empty() || !peek(i, A().source).s().is_empty(); if me(i).want { state(i, 1) } } Some(f) if f.bad.is_empty() => { if me(i).run.is_some() { return js::UNDEF } let mut s = num(i, A().position) / 1000.0; if num(i, at("mediaStatus")) as i32 == 6 { s = 0.0; tell_pos(i, 0.0) } go(i, s); status(i, 5); if alive(i) { state(i, 1) } } _ => {} } }
        "pause" => { me(i).want = false; if let Some(r) = me(i).run.clone() { look(i); let s = r.now(); halt(i); tell_pos(i, (s * 1000.0).min(num(i, at("duration")))) } if me(i).path.is_empty() { return js::UNDEF } state(i, 2) }
        "stop" => { me(i).want = false; halt(i); tell_pos(i, 0.0); if !me(i).path.is_empty() && num(i, at("mediaStatus")) as i32 > 2 { status(i, 2) } if alive(i) { state(i, 0) } }
        "setPosition" => { let v = js::arg(a, 0).num(); eng::put(i, A().position, V::F(v)); } _ => {}
    } js::UNDEF
}
/// the picture for now, the time, and whether it is over
fn look(i: Id) {
    let p = me(i); if let Some(r) = p.still.clone() { if let Some((_, im)) = r.pics.lock().unwrap().pop_front() { show(i, im) } if r.ended.load(Relaxed) > 0 { r.end(); let p = me(i); p.still = None; if let Some(n) = p.next.take() { still(i, n) } } }
    let Some(r) = me(i).run.clone() else { return }; let mut new = None; if let Some(w) = r.went() { let mut q = r.pics.lock().unwrap(); while q.front().is_some_and(|f| f.0 <= w + 0.004) { new = q.pop_front() } } let fresh = new.is_some(); if let Some((_, im)) = new { show(i, im) }
    let dur = me(i).info.as_ref().map(|f| f.dur).unwrap_or(0.0); let now = r.now(); let now = if dur > 0.0 { now.min(dur) } else { now };
    if r.ended.load(Relaxed) >= r.need { halt(i); tell_pos(i, (dur * 1000.0).round()); eng::flush_soon(); if alive(i) { state(i, 0) } if alive(i) { status(i, 6) } return }
    if fresh || (now * 1000.0 - me(i).said).abs() > 35.0 { tell_pos(i, (now * 1000.0).round()); eng::flush_soon() } if !alive(i) { return }
    // the place became much larger: the pictures too
    let s = fit(i); let p = me(i); if p.size.0 > 0 && (s.0 as f64) > p.size.0 as f64 * 1.15 && p.run.is_some() { if p.wide == s.0 as f64 { go(i, now) } p.wide = s.0 as f64 }
}
fn show(i: Id, im: Arc<Img>) { let n = N.with(|n| { n.set(n.get() + 1); n.get() }); me(i).pic = Some((im, n ^ 0x3c6e_f372 << 24)); e().redraw = true }
pub fn tick() { for i in ALL.with(|a| a.borrow().clone()) { if alive(i) && (me(i).run.is_some() || me(i).still.is_some()) { look(i) } } eng::flush_soon() }
/// pictures come: the window looks for a new one every time it can show one
pub fn busy() -> bool { ALL.with(|a| a.borrow().iter().any(|i| alive(*i) && me(*i).run.as_ref().is_some_and(|_| me(*i).size.0 > 0))) }
pub fn gone(i: Id) { if ob(i).ty == T::MediaPlayer { halt(i); ALL.with(|a| a.borrow_mut().retain(|x| *x != i)) } }
pub fn ready(i: Id) { if let Nat::Play(_) = ob(i).n { changed(i, 0) } }

// ---------- where it is shown ----------
fn player_of(o: Id) -> Option<Id> { ALL.with(|a| a.borrow().iter().copied().find(|i| alive(*i) && screen(*i) == o)) }
/// the size of the video itself
pub fn natural(o: Id) -> (f64, f64) { player_of(o).and_then(|i| me(i).info.as_ref().filter(|f| f.video).map(|f| (f.w as f64, f.h as f64))).unwrap_or((0.0, 0.0)) }
/// the part of the item the picture fills
pub fn place(o: Id) -> [f64; 4] { let (w, h) = (num(o, A().width), num(o, A().height)); let (vw, vh) = natural(o); if vw <= 0.0 || vh <= 0.0 || w <= 0.0 || h <= 0.0 { return [0.0, 0.0, w, h] } let k = match num(o, A().fillMode) as i32 { 0 => return [0.0, 0.0, w, h], 2 => (w / vw).max(h / vh), _ => (w / vw).min(h / vh) }; [(w - vw * k) / 2.0, (h - vh * k) / 2.0, vw * k, vh * k] }
pub fn rect(o: Id) -> V { let r = place(o); let j = js::obj(); for (k, v) in ["x", "y", "width", "height"].iter().zip(r) { js::set(j, k, js::to(&V::F(v))) } V::J(js::Jv(j)) }
pub fn picture(o: Id) -> Option<(Arc<Img>, u64)> { player_of(o).and_then(|i| me(i).pic.clone()) }
