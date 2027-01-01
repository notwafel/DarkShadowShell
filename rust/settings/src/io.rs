//! Programs, files, clocks: everything that comes from outside or later.
use crate::{eng::{self, alive, cell, e, emit, get, num, ob, peek, pr, put, set_raw, yes, Hand}, js::{self, at, name, Atom, Id, Jv, JSValue, V}, types::{Nat, A, T}};
use std::{cell::RefCell, collections::HashMap, ffi::CString, io::{Read, Write}, os::{fd::{FromRawFd, OwnedFd}, unix::{ffi::OsStrExt, process::CommandExt}}, process::{Child, ChildStdin, Command, Stdio}, sync::{mpsc, Arc, Mutex, OnceLock}, thread};

pub enum Ev { Piece(Id, u32, u8, String), End(Id, u32, i32, String, String), File(String), Folder(String), Image(String), Show(String), Dropped(u32, String), Call(Box<dyn FnOnce() + Send>) }
type Tell = Box<dyn Fn(Ev) + Send>;
static TX: OnceLock<Mutex<Tell>> = OnceLock::new();
pub fn listen(f: Tell) { let _ = TX.set(Mutex::new(f)); }
pub fn tell(e: Ev) { if let Some(t) = TX.get() { t.lock().unwrap()(e) } }
extern "C" { fn mallopt(p: i32, v: i32) -> i32; fn malloc_trim(n: usize) -> i32; fn kill(pid: i32, sig: i32) -> i32; fn setsid() -> i32; fn inotify_init1(f: i32) -> i32; fn inotify_add_watch(fd: i32, p: *const std::ffi::c_char, m: u32) -> i32; }
pub fn small() -> thread::Builder { thread::Builder::new().stack_size(96 << 10) }

pub enum Do { Run(Box<dyn FnOnce()>), Kill(Id), Call(Jv), Loaded(Id, u32), Js(Jv, Vec<Jv>) }
#[derive(Default)]
struct All { timers: Vec<(Id, f64)>, soon: Vec<(f64, u64, Do)>, n: u64, now: f64, files: HashMap<String, Vec<Id>>, folders: HashMap<Id, String>, apps: Vec<String>, dirs: HashMap<String, i32>, fd: i32, wd: Arc<Mutex<HashMap<i32, String>>> }
thread_local! { static ALL: RefCell<All> = RefCell::new(Default::default()); }
fn all<R>(f: impl FnOnce(&mut All) -> R) -> R { ALL.with(|a| f(&mut a.borrow_mut())) }
pub fn set_now(t: f64) { all(|a| a.now = t) }
pub fn soon(ms: f64, d: Do) { all(|a| { a.n += 1; let (t, n) = (a.now + ms / 1000.0, a.n); a.soon.push((t, n, d)) }) }
/// the object of this function is gone: what it still wanted to do later is too, as in Qt
pub fn forget(f: &Jv) { all(|a| a.soon.retain(|s| !matches!(&s.2, Do::Js(g, _) if unsafe { g.0.u.ptr == f.0.u.ptr }))) }
pub fn later_do(ms: f64, f: Box<dyn FnOnce()>) { soon(ms, Do::Run(f)) }
/// Qt.callLater: the same function only once
pub fn later(f: Jv, args: Vec<Jv>) { all(|a| { let same = |x: &Do| matches!(x, Do::Js(g, _) if unsafe { g.0.u.ptr == f.0.u.ptr }); a.soon.retain(|s| !same(&s.2)); a.n += 1; let (t, n) = (a.now, a.n); a.soon.push((t, n, Do::Js(f, args))) }) }
/// when something wants to happen next
pub fn next() -> f64 { all(|a| a.timers.iter().map(|t| t.1).chain(a.soon.iter().map(|t| t.0)).fold(f64::MAX, f64::min)) }
pub fn due(now: f64) {
    set_now(now); for _ in 0..200 { let Some(d) = all(|a| { let k = a.soon.iter().enumerate().filter(|(_, s)| s.0 <= now).min_by(|(_, x), (_, y)| x.0.total_cmp(&y.0).then(x.1.cmp(&y.1))).map(|(k, _)| k)?; Some(a.soon.remove(k).2) }) else { break };
        match d { Do::Run(f) => eng::quiet(f), Do::Kill(i) => eng::kill(i), Do::Call(f) => { if let Err(m) = eng::quiet(|| js::call(f.0, js::UNDEF, &[])) { eng::say(&m) } } Do::Js(f, a) => { let v: Vec<JSValue> = a.iter().map(|x| x.0).collect(); if let Err(m) = eng::quiet(|| js::call(f.0, js::UNDEF, &v)) { eng::say(&m) } } Do::Loaded(i, n) => if alive(i) { let ok = match &ob(i).n { Nat::File(f) if f.serial == n => f.ok, _ => continue }; if let Some(c) = cell(i, A().loadedp) { set_raw(i, c, V::B(ok)) } if ok { emit(i, at("loaded"), &[]) } else { emit(i, at("loadFailed"), &[js::to(&V::F(1.0))]) } } } eng::flush_soon() }
    let ready: Vec<Id> = all(|a| a.timers.iter().filter(|t| t.1 <= now).map(|t| t.0).collect());
    for i in ready { if !alive(i) { all(|a| a.timers.retain(|t| t.0 != i)); continue } if !all(|a| a.timers.iter().any(|t| t.0 == i)) { continue } if yes(i, A().repeat) { let ms = num(i, A().interval).max(1.0) / 1000.0; all(|a| for t in &mut a.timers { if t.0 == i { t.1 = if now - t.1 > ms { now + ms } else { t.1 + ms } } }) } else { all(|a| a.timers.retain(|t| t.0 != i)); set_raw(i, cell(i, A().running).unwrap(), V::B(false)) } emit(i, at("triggered"), &[]); eng::flush_soon() }
}

pub fn changed(i: Id, a: Atom) {
    if !ob(i).done { return } match ob(i).ty {
        T::Timer => { let on = yes(i, A().running); let has = all(|q| q.timers.iter().any(|t| t.0 == i)); if !on { all(|q| q.timers.retain(|t| t.0 != i)) } else if !has || a == A().interval { let ms = num(i, A().interval).max(0.0) / 1000.0; let now = all(|q| q.now.max(crate::anim::now())); all(|q| { q.timers.retain(|t| t.0 != i); q.timers.push((i, now + ms)) }); if !has && yes(i, A().tstart) { emit(i, at("triggered"), &[]) } } }
        T::Process => if a == A().running || a == 0 { if yes(i, A().running) { spawn(i) } else { end(i) } },
        T::FileView => { if a == A().path || a == 0 { let p = peek(i, A().path).s(); if !p.is_empty() { if let Nat::File(f) = &mut ob(i).n { if a == 0 && f.serial > 0 { watch(i); return } } load(i, true) } } watch(i) }
        _ => {}
    }
}
/// a whole folder is watched ("": not any more)
pub fn watch_apps(d: &str) { let d = d.to_string(); all(|a| { a.apps.push(d.clone()); look_at(a, d) }) }
pub fn watch_dir(i: Id, d: &str) { if all(|a| a.folders.remove(&i)).is_some() {} if d.is_empty() { return } let d = if d == "/" { d } else { d.trim_end_matches('/') }.to_string(); all(|a| { a.folders.insert(i, d.clone()); look_at(a, d) }) }
pub fn gone(i: Id) { all(|a| { a.folders.remove(&i); a.timers.retain(|t| t.0 != i); for v in a.files.values_mut() { v.retain(|x| *x != i) } }); if ob(i).ty == T::Process { end(i) } if ob(i).ty == T::Connections { let t = if let Nat::Conn(t) = ob(i).n { t } else { 0 }; if alive(t) { ob(t).hands.retain(|h| !matches!(h.1, Hand::Via(c, _) if c == i)) } } if ob(i).ty == T::Binding { unbind(i) } }

// ---------- programs ----------
#[derive(Default)]
pub struct Proc { serial: u32, pid: i32, stdin: Option<ChildStdin> }
pub fn parts(v: &V) -> Vec<String> { match v { V::J(j) if js::is_array(j.0) => (0..js::len(j.0)).map(|k| js::from(js::idx(j.0, k as u32).0).s().to_string()).collect(), V::S(s) => vec![s.to_string()], _ => vec![] } }
fn command(v: &[String]) -> Command { let mut c = Command::new(&v[0]); c.args(&v[1..]); c }
pub fn detached(v: &V) { let (a, env, cwd) = match v { V::J(j) if !js::is_array(j.0) => (parts(&js::from(js::gets(j.0, "command").0)), Some(js::gets(j.0, "environment")), js::from(js::gets(j.0, "workingDirectory").0).s().to_string()), v => (parts(v), None, String::new()) }; if a.is_empty() { return } let mut c = command(&a); if let Some(e) = env { envs(&mut c, e.0) } if !cwd.is_empty() { c.current_dir(cwd); } c.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()); unsafe { c.pre_exec(|| { setsid(); Ok(()) }); } if std::env::var_os("RICE_RS_DRY").is_some() { eprintln!("would run {:?}", a); return } if let Ok(mut k) = c.spawn() { let _ = small().spawn(move || { let _ = k.wait(); }); } }
fn envs(c: &mut Command, o: JSValue) { if unsafe { !rquickjs_sys::JS_IsObject(o) } { return } if let Ok(k) = js::eval("(function(o){return Object.keys(o)})", "").and_then(|f| js::call(f.0, js::UNDEF, &[o])) { for n in parts(&V::J(k)) { match js::from(js::gets(o, &n).0) { V::N => { c.env_remove(&n); } v => { c.env(&n, &*v.s()); } } } } }
fn spawn(i: Id) {
    let a = parts(&peek(i, A().command)); let (busy, serial) = if let Nat::Proc(p) = &mut ob(i).n { if p.pid != 0 { (true, 0) } else { p.serial += 1; (false, p.serial) } } else { return }; if busy { return } if a.is_empty() || a[0].is_empty() { set_raw(i, cell(i, A().running).unwrap(), V::B(false)); return }
    let mut c = command(&a); if let V::J(j) = peek(i, A().env) { envs(&mut c, j.0) } let d = peek(i, A().cwd).s(); if !d.is_empty() { c.current_dir(&*d); } let (o, er) = (peek(i, A().stdout).o(), peek(i, A().stderr).o()); c.stdin(if yes(i, A().stdin) { Stdio::piped() } else { Stdio::null() }).stdout(if o != 0 { Stdio::piped() } else { Stdio::null() }).stderr(if er != 0 { Stdio::piped() } else { Stdio::null() });
    let Ok(mut k) = c.spawn() else { eng::say(&format!("{} does not start", a[0])); set_raw(i, cell(i, A().running).unwrap(), V::B(false)); return }; let pid = k.id() as i32; if let Nat::Proc(p) = &mut ob(i).n { p.pid = pid; p.stdin = k.stdin.take() } if let Some(c) = cell(i, A().pid) { set_raw(i, c, V::F(pid as f64)) }
    let split = |s: Id| if s != 0 && ob(s).ty == T::SplitParser { Some(peek(s, A().marker).s().to_string()) } else { None }; let (so, se) = (split(o), split(er)); let (out, err) = (k.stdout.take(), k.stderr.take()); let _ = small().spawn(move || wait(i, serial, k, out.map(|x| Box::new(x) as Box<dyn Read + Send>), err.map(|x| Box::new(x) as Box<dyn Read + Send>), so, se)); emit(i, at("started"), &[])
}
type Pipe = Option<Box<dyn Read + Send>>;
fn wait(i: Id, serial: u32, mut k: Child, out: Pipe, err: Pipe, so: Option<String>, se: Option<String>) {
    let (tx, rx) = mpsc::channel(); let mut n = 0; let texts = [Arc::new(Mutex::new(Vec::new())), Arc::new(Mutex::new(Vec::new()))];
    for (w, (p, s)) in [(out, so), (err, se)].into_iter().enumerate() { let Some(mut p) = p else { continue }; n += 1; let (tx, t) = (tx.clone(), texts[w].clone()); let _ = small().spawn(move || { let mut b = vec![0u8; 16 << 10]; let mut rest: Vec<u8> = vec![]; loop { match p.read(&mut b) { Ok(0) | Err(_) => break, Ok(n) => if let Some(m) = &s { rest.extend_from_slice(&b[..n]); if m.is_empty() { tell(Ev::Piece(i, serial, w as u8, String::from_utf8_lossy(&rest).into_owned())); rest.clear(); continue } let m = m.as_bytes(); let mut from = 0; while let Some(q) = rest[from..].windows(m.len()).position(|x| x == m) { tell(Ev::Piece(i, serial, w as u8, String::from_utf8_lossy(&rest[from..from + q]).into_owned())); from += q + m.len() } rest.drain(..from); } else { t.lock().unwrap().extend_from_slice(&b[..n]) } } } if s.is_some() && !rest.is_empty() { tell(Ev::Piece(i, serial, w as u8, String::from_utf8_lossy(&rest).into_owned())) } let _ = tx.send(()); }); }
    let code = k.wait().ok().and_then(|s| s.code()).unwrap_or(-1); for _ in 0..n { let _ = rx.recv_timeout(std::time::Duration::from_millis(120)); } let s = |k: usize| String::from_utf8_lossy(&std::mem::take(&mut *texts[k].lock().unwrap())).into_owned(); tell(Ev::End(i, serial, code, s(0), s(1)))
}
pub fn end_pid(p: i32) { if p > 1 { unsafe { kill(p, 15); } } }
fn end(i: Id) { if let Nat::Proc(p) = &mut ob(i).n { if p.pid != 0 { unsafe { kill(p.pid, 15); } p.stdin = None } } }
pub fn got(ev: Ev) {
    match ev {
        Ev::Piece(i, n, w, s) => { if !alive(i) || !matches!(&ob(i).n, Nat::Proc(p) if p.serial == n) { return } let o = peek(i, if w == 0 { A().stdout } else { A().stderr }).o(); if alive(o) { let v = Jv(js::text(&s)); emit(o, at("read"), &[v.0]) } }
        Ev::End(i, n, code, a, b) => {
            if !alive(i) { return } if let Nat::Proc(p) = &mut ob(i).n { if p.serial != n { return } p.pid = 0; p.stdin = None } let (o, er) = (peek(i, A().stdout).o(), peek(i, A().stderr).o());
            for (o, t) in [(o, a), (er, b)] { if alive(o) && ob(o).ty == T::StdioCollector { let c = cell(o, A().text).unwrap(); set_raw(o, c, V::S(t.into())); eng::flush_soon(); emit(o, at("streamFinished"), &[]) } } if !alive(i) { return }
            set_raw(i, cell(i, A().running).unwrap(), V::B(false)); let v = V::F(code as f64); emit(i, at("exited"), &[js::to(&v), js::to(&V::F(if code < 0 { 1.0 } else { 0.0 }))]); eng::flush_soon()
        }
        Ev::File(p) => { let l = all(|a| a.files.get(&p).cloned().unwrap_or_default()); for i in l { if alive(i) { emit(i, at("fileChanged"), &[]) } } }
        Ev::Folder(d) if all(|a| a.apps.contains(&d)) => crate::serv::apps_changed(),
        Ev::Folder(d) => for i in all(|a| a.folders.iter().filter(|f| *f.1 == d).map(|f| *f.0).collect::<Vec<_>>()) { crate::dir::touched(i) },
        Ev::Image(k) => crate::img::arrived(&k), Ev::Call(f) => f(), Ev::Show(_) | Ev::Dropped(..) => {}
    } eng::flush_soon()
}

// ---------- files ----------
#[derive(Default)]
pub struct Fv { text: String, ok: bool, serial: u32, seen: String }
fn plain(p: &str) -> &str { p.strip_prefix("file://").unwrap_or(p) }
fn load(i: Id, tell_: bool) { let p = peek(i, A().path).s(); let r = if p.is_empty() { None } else { std::fs::read(plain(&p)).ok() }; if let Nat::File(f) = &mut ob(i).n { f.ok = r.is_some(); f.text = r.map(|b| String::from_utf8_lossy(&b).into_owned()).unwrap_or_default(); f.serial += 1; f.seen = p.to_string(); let n = f.serial; if tell_ { soon(0.0, Do::Loaded(i, n)) } } }
fn watch(i: Id) {
    let p = plain(&peek(i, A().path).s()).to_string(); all(|a| for v in a.files.values_mut() { v.retain(|x| *x != i) }); if !yes(i, A().watchf) || p.is_empty() { return }
    all(|a| { a.files.entry(p.clone()).or_default().push(i); let Some((d, _)) = p.rsplit_once('/') else { return }; let d = if d.is_empty() { "/" } else { d }.to_string();
        look_at(a, d) })
}
/// the kernel says what happens in a folder
fn look_at(a: &mut All, d: String) {
        if a.fd == 0 { a.fd = unsafe { inotify_init1(0o2000000) }; let (fd, wd) = (a.fd, a.wd.clone()); if fd > 0 { let _ = small().spawn(move || { let mut f = std::fs::File::from(unsafe { OwnedFd::from_raw_fd(fd) }); let mut b = [0u8; 8192]; while let Ok(n) = f.read(&mut b) { let mut o = 0; let mut seen: Vec<String> = vec![]; let mut dirs: Vec<String> = vec![]; while o + 16 <= n { let w = i32::from_ne_bytes(b[o..o + 4].try_into().unwrap()); let l = u32::from_ne_bytes(b[o + 12..o + 16].try_into().unwrap()) as usize; let nm = b[o + 16..o + 16 + l].split(|c| *c == 0).next().unwrap_or(&[]); if let Some(d) = wd.lock().unwrap().get(&w) { let s = format!("{}/{}", d.trim_end_matches('/'), String::from_utf8_lossy(nm)); let m = u32::from_ne_bytes(b[o + 4..o + 8].try_into().unwrap()); if (m & 0x2c8 != 0 || m & 0x100 != 0 && std::fs::metadata(&s).is_ok_and(|q| q.is_file() && q.len() > 0)) && !seen.contains(&s) { seen.push(s) } if !dirs.contains(d) { dirs.push(d.clone()) } } o += 16 + l } for s in seen { tell(Ev::File(s)) } for d in dirs { tell(Ev::Folder(d)) } } }); } }
        if a.fd > 0 && !a.dirs.contains_key(&d) { if let Ok(c) = CString::new(std::ffi::OsStr::new(&d).as_bytes()) { let w = unsafe { inotify_add_watch(a.fd, c.as_ptr(), 0x8 | 0x80 | 0x40 | 0x200 | 0x100 | 0x4) }; if w > 0 { a.wd.lock().unwrap().insert(w, d.clone()); a.dirs.insert(d, w); } } }
}
pub fn call(i: Id, n: &str, a: &[JSValue]) -> JSValue {
    match (ob(i).ty, n) {
        (T::Timer, "start") => { put(i, A().running, V::B(true)); } (T::Timer, "stop") => { put(i, A().running, V::B(false)); } (T::Timer, _) => { put(i, A().running, V::B(false)); put(i, A().running, V::B(true)); }
        (T::Process, "write") => { let s = js::arg(a, 0).s(); if let Nat::Proc(p) = &mut ob(i).n { if let Some(w) = &mut p.stdin { let _ = w.write_all(s.as_bytes()); let _ = w.flush(); } } }
        (T::Process, "signal") => { let s = js::arg(a, 0).num() as i32; if let Nat::Proc(p) = &ob(i).n { if p.pid != 0 { unsafe { kill(p.pid, s); } } } }
        (T::Process, "startDetached") => detached(&peek(i, A().command)), (T::Process, "exec") => { put(i, A().command, js::arg(a, 0)); put(i, A().running, V::B(false)); put(i, A().running, V::B(true)); }
        (T::FileView, "reload") => { load(i, true); watch(i) } (T::FileView, "text") => { let p = get(i, A().path).s(); if let Nat::File(f) = &ob(i).n { if f.seen != *p || f.serial == 0 { load(i, false) } } get(i, A().loadedp); if let Nat::File(f) = &ob(i).n { return js::text(&f.text) } }
        (T::FileView, "setText") => { let s = js::arg(a, 0).s(); let p = plain(&peek(i, A().path).s()).to_string(); let t = format!("{p}.new{}", std::process::id()); let real = std::fs::canonicalize(&p).map(|x| x.to_string_lossy().into_owned()).unwrap_or(p.clone()); let ok = std::fs::write(&t, s.as_bytes()).is_ok() && std::fs::rename(&t, &real).is_ok(); if let Nat::File(f) = &mut ob(i).n { f.text = s.to_string() } emit(i, at(if ok { "saved" } else { "saveFailed" }), &[]) }
        (T::MprisPlayer, m) => crate::serv::player(i, m, js::arg(a, 0)),
        _ => {}
    } js::UNDEF
}

// ---------- Connections and Binding ----------
pub fn connect(i: Id) {
    let old = if let Nat::Conn(t) = ob(i).n { t } else { 0 }; let t = match ob(i).find(A().target) { Some(c) => { let v = eng::read_untracked(i, c); match v.o() { 0 => crate::qt::is_quick(&v), o => o } } None => { let mut p = ob(i).up; while p != 0 && alive(p) && ob(p).ty == T::Connections { p = ob(p).up } p } }; if t == old && t != 0 { return }
    if alive(old) { ob(old).hands.retain(|h| !matches!(h.1, Hand::Via(c, _) if c == i)) } ob(i).n = Nat::Conn(t); if !alive(t) { return }
    for k in 0..ob(i).hands.len() { let s = ob(i).hands[k].0; let n = name(s); if n.starts_with("Component.") { continue } eng::handler(t, &n, Hand::Via(i, k)) }
}
pub fn binding(i: Id) {
    if !ob(i).done { return } let a = A(); let t = peek(i, a.target).o(); let on = yes(i, a.when); let p = peek(i, a.property).s(); if !on || !alive(t) { return unbind(i) }
    let n = eng::own_name(t, at(&p)); let Some(c) = cell(t, n) else { return }; let Some((t, Some(c))) = eng::real(t, c) else { return };
    if !matches!(ob(i).n, Nat::Bound(..)) { let x = eng::ext(t, c); let b = x.bind.clone(); let old = x.base.clone().unwrap_or_else(|| pr(t, c).val.clone()); ob(i).n = Nat::Bound(t, c, old); if let Some(b) = b { KEPT.with(|k| k.borrow_mut().insert(i, b)); } } let v = eng::get(i, a.value); put(t, n, v);
}
thread_local! { static KEPT: RefCell<HashMap<Id, eng::Bind>> = RefCell::new(HashMap::new()); }
fn unbind(i: Id) { let Nat::Bound(t, c, v) = std::mem::take(&mut ob(i).n) else { return }; let b = KEPT.with(|k| k.borrow_mut().remove(&i)); if !alive(t) { return } match b { Some(b) => eng::rebind(t, c, b), None => { let n = ob(t).names[c as usize]; put(t, n, v); } } }
/// memory that is not needed any more goes back to the system
pub fn trim() { unsafe { malloc_trim(0); } }
pub fn start() { unsafe { mallopt(-8, 2); mallopt(-3, 256 << 10); } let _ = e; }
