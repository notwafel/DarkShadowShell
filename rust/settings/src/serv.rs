//! What services.js is made of: objects whose properties can be listened to, later, pictures from memory, programs, Hyprland's sockets.
use crate::{eng::{self, alive, cell, e, ob}, gfx::Img, io::{self, Do, Ev}, js::{self, arg, at, Id, Jv, JSValue, V}, types::{self, T}};
use rquickjs_sys as q;
use std::{cell::RefCell, collections::HashMap, ffi::c_int, io::{BufRead, BufReader, Read, Write}, os::unix::net::UnixStream, process::{Command, Stdio}, sync::Mutex, time::Duration};

macro_rules! f { ($n:ident, $a:ident, $b:block) => { unsafe extern "C" fn $n(_: *mut js::JSContext, _: JSValue, n: c_int, a: *mut JSValue) -> JSValue { let $a = js::args(n, a); $b } } }
fn dup(v: JSValue) -> Jv { unsafe { Jv(q::JS_DupValue(js::cx(), v)) } }
fn words(v: JSValue) -> Vec<String> { (0..js::len(v)).map(|i| js::to_text(js::idx(v, i as u32).0)).collect() }

// functions that wait for an answer of a thread: a thread only knows the number
thread_local! { static WAIT: RefCell<(u32, HashMap<u32, Jv>)> = RefCell::new((0, HashMap::new())); static IDLE: RefCell<Vec<(Id, u32, bool, Option<Jv>)>> = const { RefCell::new(vec![]) }; static ASKS: RefCell<Vec<(u32, String)>> = const { RefCell::new(vec![]) }; static TOPS: RefCell<Option<Jv>> = const { RefCell::new(None) }; static APPS: RefCell<Option<Jv>> = const { RefCell::new(None) }; static EARS: RefCell<Option<Jv>> = const { RefCell::new(None) }; }
fn hold(v: JSValue) -> u32 { WAIT.with(|w| { let mut w = w.borrow_mut(); w.0 += 1; let n = w.0; w.1.insert(n, dup(v)); n }) }
fn say(n: u32, keep: bool, a: &[JSValue]) { let f = WAIT.with(|w| if keep { w.borrow().1.get(&n).cloned() } else { w.borrow_mut().1.remove(&n) }); if let Some(f) = f { run(&f, a) } }
fn run(f: &Jv, a: &[JSValue]) { if let Err(m) = eng::quiet(|| js::call(f.0, js::UNDEF, a)) { eng::say(&format!("services: {m}")) } eng::flush_soon() }

f!(thing, a, { let t = match a.get(1).map(|v| js::to_text(*v)).as_deref() { Some("MprisPlayer") => T::MprisPlayer, Some("Battery") => T::Battery, Some("PwAudio") => T::PwAudio, _ => T::Data }; let c = ob(e().root.max(1)).ctx.clone(); let i = eng::alloc(t, &c, 0, "service"); ob(i).done = true; if let Some(o) = a.first() { for (k, v) in crate::view::pairs(*o) { fresh(i, &k, v) } } eng::wrap(i) });
fn fresh(i: Id, k: &str, v: V) { let n = at(k); match cell(i, n) { Some(c) => eng::set_raw(i, c, types::conv(eng::pr(i, c).ty, v).unwrap_or(V::U)), None => eng::say_prop(i, n, v) } }
f!(drop_, a, { let i = arg(a, 0).o(); if i != 0 { io::soon(0.0, Do::Kill(i)) } js::UNDEF });
f!(soon, a, { if let Some(g) = a.get(1) { io::soon(arg(a, 0).num(), Do::Js(dup(*g), vec![])) } js::UNDEF });
f!(quiet, a, { if let Some(g) = a.first() { let f = dup(*g); if let Err(m) = eng::quiet(|| js::call(f.0, js::UNDEF, &[])) { eng::say(&format!("services: {m}")) } } js::UNDEF });

// ---------- pictures that come as they are ----------
static PICS: Mutex<Vec<(u32, std::sync::Arc<Img>)>> = Mutex::new(vec![]);
static NPIC: std::sync::atomic::AtomicU32 = std::sync::atomic::AtomicU32::new(1);
pub fn pic(n: u32) -> Option<std::sync::Arc<Img>> { PICS.lock().unwrap().iter().find(|p| p.0 == n).map(|p| p.1.clone()) }
f!(pic_, a, {
    let mut len = 0 as _; let p = a.first().map(|v| q::JS_GetArrayBuffer(js::cx(), &mut len, *v)).unwrap_or(std::ptr::null_mut()); if p.is_null() { let _ = js::error(); return js::int(0) } let b = std::slice::from_raw_parts(p, len as usize); let (w, h, st, k) = (arg(a, 1).num() as usize, arg(a, 2).num() as usize, arg(a, 3).num() as usize, arg(a, 4).num() as i32);
    let im = if k == 9 { image::load_from_memory(b).ok().map(|d| { let d = d.into_rgba8(); Img { w: d.width() as i32, h: d.height() as i32, d: d.as_raw().chunks_exact(4).map(|p| crate::img::pre(p[0], p[1], p[2], p[3])).collect() } }) } else if w == 0 || h == 0 || w > 4096 || h > 4096 { None } else { let px = if k == 3 { 3 } else { 4 }; let mut d = Vec::with_capacity(w * h); for y in 0..h { for x in 0..w { let o = y * st + x * px; let Some(c) = b.get(o..o + px) else { d.push(0); continue }; d.push(match k { 0 => crate::img::pre(c[1], c[2], c[3], c[0]), 3 => crate::img::pre(c[0], c[1], c[2], 255), _ => crate::img::pre(c[0], c[1], c[2], c[3]) }) } } Some(Img { w: w as i32, h: h as i32, d }) };
    let Some(mut im) = im else { return js::int(0) }; while im.w > 720 || im.h > 720 { im = crate::img::half(&im) } let n = NPIC.fetch_add(1, std::sync::atomic::Ordering::Relaxed); PICS.lock().unwrap().push((n, std::sync::Arc::new(im))); js::int(n as i32)
});
f!(unpic, a, { let n = arg(a, 0).num() as u32; PICS.lock().unwrap().retain(|p| p.0 != n); js::UNDEF });

// ---------- programs ----------
static KIDS: Mutex<Vec<u32>> = Mutex::new(vec![]);
/// pw-dump -m: a list of things each time, and only some of them are of interest
f!(dump, a, {
    let cmd = words(a[0]); let (on, end) = (hold(a[1]), hold(a[2])); let _ = io::small().spawn(move || {
        if let Ok(mut k) = Command::new(&cmd[0]).args(&cmd[1..]).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::null()).spawn() { KIDS.lock().unwrap().push(k.id()); let out = k.stdout.take().unwrap(); let (mut all, mut one, mut want) = (String::from("["), String::new(), false);
            for l in BufReader::with_capacity(16 << 10, out).lines().map_while(Result::ok) { if l == "]" { if all.len() > 1 { let mut t = std::mem::replace(&mut all, "[".into()); t.push(']'); io::tell(Ev::Call(Box::new(move || { let s = Jv(js::text(&t)); drop(t); say(on, true, &[s.0]) }))) } continue } if l == "[" { continue } if l == "  {" { one.clear(); want = false } let t = l.trim_start(); if t.starts_with("\"type\": \"PipeWire:Interface:") && l.starts_with("    \"") { want = t.contains("Node\"") || t.contains("Device\"") || t.contains("Metadata\"") } if t.starts_with("\"info\": null") { want = true } one.push_str(t); if l == "  }" || l == "  }," { if want { if all.len() > 1 { all.push(',') } all.push_str(one.trim_end_matches(',')) } one = String::new() } }
            let _ = k.kill(); let _ = k.wait(); let id = k.id(); KIDS.lock().unwrap().retain(|p| *p != id) } io::tell(Ev::Call(Box::new(move || { say(end, false, &[]); WAIT.with(|w| { w.borrow_mut().1.remove(&on); }) }))) }); js::UNDEF
});
pub fn stop() { for p in KIDS.lock().unwrap().iter() { io::end_pid(*p as i32) } }
f!(done, a, { let cmd = words(a[0]); let n = hold(a[1]); let _ = io::small().spawn(move || { let _ = Command::new(&cmd[0]).args(&cmd[1..]).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).status(); io::tell(Ev::Call(Box::new(move || say(n, false, &[])))) }); js::UNDEF });

// ---------- Hyprland ----------
fn sockets() -> Option<String> { let s = std::env::var("HYPRLAND_INSTANCE_SIGNATURE").ok()?; [std::env::var("XDG_RUNTIME_DIR").map(|d| format!("{d}/hypr/{s}")).unwrap_or_default(), format!("/tmp/hypr/{s}")].into_iter().find(|d| std::path::Path::new(d).join(".socket.sock").exists()) }
fn ask(d: &str, c: &str) -> Option<String> { let mut s = UnixStream::connect(format!("{d}/.socket.sock")).ok()?; s.set_read_timeout(Some(Duration::from_secs(2))).ok()?; s.write_all(c.as_bytes()).ok()?; let mut b = vec![]; s.read_to_end(&mut b).ok()?; Some(String::from_utf8_lossy(&b).into_owned()) }
f!(hypr, a, { let l = words(a[0]); let n = hold(a[1]); let _ = io::small().spawn(move || { let r: Option<Vec<String>> = sockets().and_then(|d| l.iter().map(|c| ask(&d, c)).collect()); io::tell(Ev::Call(Box::new(move || { let v = Jv(match r { Some(r) => js::array(r.iter().map(|t| js::text(t)).collect()), None => q::JS_NULL }); say(n, false, &[v.0]) }))) }); js::UNDEF });
f!(hypr_events, a, { let n = hold(a[0]); if std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_none() { return js::UNDEF } let tell = move |l: Option<String>| io::tell(Ev::Call(Box::new(move || { let v = Jv(match l { Some(l) => js::text(&l), None => q::JS_NULL }); say(n, true, &[v.0]) }))); let _ = io::small().spawn(move || loop { if let Some(c) = sockets().and_then(|d| UnixStream::connect(format!("{d}/.socket2.sock")).ok()) { tell(None); for l in BufReader::new(c).split(b'\n').map_while(Result::ok) { tell(Some(String::from_utf8_lossy(&l).into_owned())) } } std::thread::sleep(Duration::from_secs(2)) }); js::UNDEF });

// ---------- windows, idle, apps, and what the shell says ----------
f!(tops, a, { TOPS.with(|t| *t.borrow_mut() = Some(dup(a[0]))); crate::wl::tops_again(); js::UNDEF });
/// a window changed (title: None: it is gone)
pub fn told(id: u32, w: Option<(&str, &str, u32)>) { let Some(f) = TOPS.with(|t| t.borrow().clone()) else { return }; let v = match w { Some((t, a, s)) => vec![Jv(js::int(id as i32)), Jv(js::text(t)), Jv(js::text(a)), Jv(js::int(s as i32))], None => vec![Jv(js::int(id as i32)), Jv(q::JS_NULL)] }; run(&f, &v.iter().map(|v| v.0).collect::<Vec<_>>()) }
f!(top, a, { let x = (arg(a, 0).num() as u32, arg(a, 1).s().to_string()); ASKS.with(|l| l.borrow_mut().push(x)); js::UNDEF });
pub fn asked() -> Vec<(u32, String)> { ASKS.with(|a| std::mem::take(&mut *a.borrow_mut())) }
f!(idle, a, { let (i, ms, r) = (arg(a, 0).o(), arg(a, 1).num() as u32, arg(a, 2).b()); let f = a.get(3).filter(|_| ms > 0).map(|f| dup(*f)); IDLE.with(|l| l.borrow_mut().push((i, ms, r, f))); js::UNDEF });
pub fn idles() -> Vec<(Id, u32, bool, Option<Jv>)> { IDLE.with(|a| std::mem::take(&mut *a.borrow_mut())) }
pub fn idle_says(f: &Jv, on: bool) { let v = Jv(js::to(&V::B(on))); run(f, &[v.0]) }
/// the folders with the .desktop files: an app that comes or goes is known without a restart
f!(appdirs, a, { let first = APPS.with(|t| t.borrow_mut().replace(dup(a[0]))).is_none(); if first { let home = crate::home(); let mut d = vec![std::env::var("XDG_DATA_HOME").unwrap_or(format!("{home}/.local/share"))]; d.extend(std::env::var("XDG_DATA_DIRS").unwrap_or("/usr/local/share:/usr/share".into()).split(':').map(String::from)); d.push(format!("{home}/.local/share/flatpak/exports/share")); d.push("/var/lib/flatpak/exports/share".into()); for x in d { io::watch_apps(&format!("{}/applications", x.trim_end_matches('/'))) } } js::UNDEF });
pub fn apps_changed() { if let Some(f) = APPS.with(|t| t.borrow().clone()) { run(&f, &[]) } }
/// Rust.listen(f): every line that comes in on this program's input (the shell writes there); at the end of it the shell is gone
f!(listen, a, { let first = EARS.with(|t| t.borrow_mut().replace(dup(a[0]))).is_none(); if first { let _ = io::small().spawn(|| { for l in BufReader::new(std::io::stdin()).lines().map_while(Result::ok) { io::tell(Ev::Call(Box::new(move || { if let Some(f) = EARS.with(|t| t.borrow().clone()) { let v = Jv(js::text(&l)); run(&f, &[v.0]) } }))) } io::tell(Ev::Call(Box::new(|| e().quit = true))) }); } js::UNDEF });

f!(hear, a, { if let Some(f) = EARS.with(|t| t.borrow().clone()) { run(&f, &[a[0]]) } js::UNDEF });
pub fn start(o: JSValue) { for (k, f) in [("thing", thing as js::Cfn), ("drop", drop_), ("soon", soon), ("quiet", quiet), ("pic", pic_), ("unpic", unpic), ("dump", dump), ("done", done), ("hypr", hypr), ("hyprEvents", hypr_events), ("tops", tops), ("top", top), ("idle", idle), ("appdirs", appdirs), ("listen", listen), ("hear", hear)] { js::def(o, k, 0, f) } crate::bus::start(o) }
/// services.js answers for a type that is its own (a property changed, it is ready, it is gone)
pub fn hook(i: Id, what: &str) { let g = js::eval("globalThis.__hooks", "").unwrap(); let n = format!("{:?}", ob(i).ty); let f = js::gets(g.0, &n); if js::is_fn(f.0) { let me = Jv(eng::wrap(i)); let w = Jv(js::text(what)); if let Err(m) = eng::quiet(|| js::call(f.0, js::UNDEF, &[me.0, w.0])) { eng::say(&format!("services: {m}")) } eng::flush_soon() } }
pub fn owns(t: T) -> bool { matches!(t, T::PwAudio | T::MprisPlayer | T::QsMenuOpener | T::NotificationServer | T::IdleMonitor) }
/// a player: where it is by now; what it is told to do
pub fn player(i: Id, what: &str, v: V) { if !alive(i) { return } let me = Jv(eng::wrap(i)); let r = if what == "now" { js::eval("(function(p) { if (!p.__now) return; const v = p.__now(); p.__srv = v; p.position = v })", "").and_then(|f| eng::quiet(|| js::call(f.0, js::UNDEF, &[me.0]))) } else { let w = Jv(js::text(what)); let v = Jv(js::to(&v)); js::eval("(function(p, m, v) { if (p.__do) p.__do(m, v) })", "").and_then(|f| eng::quiet(|| js::call(f.0, js::UNDEF, &[me.0, w.0, v.0]))) }; if let Err(m) = r { eng::say(&format!("services: {m}")) } }
