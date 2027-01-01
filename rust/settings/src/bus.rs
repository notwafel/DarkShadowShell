//! D-Bus without a library: the players, the tray, the notifications and the battery talk over it. What goes over the line is turned into
//! JavaScript values and back; who says what is written in services.js.
use crate::{eng, io::{self, Ev}, js::{self, arg, Jv, JSValue, V}};
use rquickjs_sys as q;
use std::{cell::RefCell, collections::HashMap, ffi::c_int, io::{Read, Write}, os::unix::net::UnixStream, sync::{atomic::{AtomicU32, Ordering::Relaxed}, Arc, Mutex}};

struct Line { out: Mutex<UnixStream>, n: AtomicU32 }
#[derive(Default)]
struct State { lines: [Option<Arc<Line>>; 2], tried: [bool; 2], wait: HashMap<(u8, u32), Jv>, subs: Vec<(u8, String, String, Jv)>, serve: HashMap<(u8, String), Jv>, rules: Vec<(u8, String)> }
thread_local! { static ST: RefCell<State> = RefCell::new(Default::default()); }
fn st<R>(f: impl FnOnce(&mut State) -> R) -> R { ST.with(|s| f(&mut s.borrow_mut())) }

// ---------- the line ----------
fn dial(sys: u8) -> Option<UnixStream> {
    let a = std::env::var(if sys == 1 { "DBUS_SYSTEM_BUS_ADDRESS" } else { "DBUS_SESSION_BUS_ADDRESS" }).unwrap_or_else(|_| if sys == 1 { "unix:path=/run/dbus/system_bus_socket".into() } else { format!("unix:path={}/bus", std::env::var("XDG_RUNTIME_DIR").unwrap_or_default()) });
    let plain = |s: &str| { let b = s.as_bytes(); let mut o = vec![]; let mut i = 0; while i < b.len() { if b[i] == b'%' && i + 2 < b.len() { if let Ok(v) = u8::from_str_radix(&s[i + 1..i + 3], 16) { o.push(v); i += 3; continue } } o.push(b[i]); i += 1 } String::from_utf8_lossy(&o).into_owned() };
    for one in a.split(';') { let Some(r) = one.strip_prefix("unix:") else { continue }; for kv in r.split(',') { let Some((k, v)) = kv.split_once('=') else { continue }; let v = plain(v); let s = match k { "path" => UnixStream::connect(v), "abstract" => { use std::os::linux::net::SocketAddrExt; std::os::unix::net::SocketAddr::from_abstract_name(v).and_then(|a| UnixStream::connect_addr(&a)) } _ => continue }; if let Ok(s) = s { return Some(s) } } } None
}
extern "C" { fn getuid() -> u32; }
fn open(sys: u8) -> Option<Arc<Line>> {
    if let Some(l) = st(|s| s.lines[sys as usize].clone()) { return Some(l) } if st(|s| std::mem::replace(&mut s.tried[sys as usize], true)) { return None }
    let mut s = dial(sys)?; let _ = s.set_read_timeout(Some(std::time::Duration::from_secs(3))); let uid: String = unsafe { getuid() }.to_string().bytes().map(|b| format!("{b:02x}")).collect(); s.write_all(format!("\0AUTH EXTERNAL {uid}\r\n").as_bytes()).ok()?;
    let mut ans = vec![]; let mut b = [0u8; 1]; while !ans.ends_with(b"\r\n") { s.read_exact(&mut b).ok()?; ans.push(b[0]); if ans.len() > 512 { return None } } if !ans.starts_with(b"OK") { return None } s.write_all(b"BEGIN\r\n").ok()?; let _ = s.set_read_timeout(None); let mut r = s.try_clone().ok()?;
    let l = Arc::new(Line { out: Mutex::new(s), n: AtomicU32::new(1) }); st(|s| s.lines[sys as usize] = Some(l.clone()));
    let _ = io::small().name("bus".into()).spawn(move || { let mut h = [0u8; 16]; loop { if r.read_exact(&mut h).is_err() { break } let le = h[0] == b'l'; let u = |i: usize| { let b = [h[i], h[i + 1], h[i + 2], h[i + 3]]; if le { u32::from_le_bytes(b) } else { u32::from_be_bytes(b) } }; let rest = (u(12) as usize).div_ceil(8) * 8 + u(4) as usize; if rest > 1 << 27 { break } let mut m = vec![0u8; 16 + rest]; m[..16].copy_from_slice(&h); if r.read_exact(&mut m[16..]).is_err() { break } io::tell(Ev::Call(Box::new(move || got(sys, m)))) } });
    send(sys, 1, &[(1, "o", "/org/freedesktop/DBus"), (6, "s", "org.freedesktop.DBus"), (2, "s", "org.freedesktop.DBus"), (3, "s", "Hello")], 0, "", &[], 0); Some(l)
}

// ---------- what goes out ----------
struct W(Vec<u8>);
impl W {
    fn pad(&mut self, n: usize) { while !self.0.len().is_multiple_of(n) { self.0.push(0) } } fn u(&mut self, v: u32) { self.pad(4); self.0.extend(v.to_le_bytes()) } fn s(&mut self, s: &str) { self.u(s.len() as u32); self.0.extend(s.as_bytes()); self.0.push(0) } fn g(&mut self, s: &str) { self.0.push(s.len() as u8); self.0.extend(s.as_bytes()); self.0.push(0) }
    /// a value of this kind; a variant is [kind, value]
    fn put(&mut self, g: &str, v: JSValue) {
        let n = || js::from(v).num(); match g.as_bytes().first() { Some(b'y') => self.0.push(n() as u8), Some(b'b') => self.u(js::from(v).b() as u32), Some(b'n' | b'q') => { self.pad(2); self.0.extend((n() as i64 as u16).to_le_bytes()) } Some(b'i' | b'u' | b'h') => self.u(n() as i64 as u32), Some(b'x' | b't') => { self.pad(8); self.0.extend((n() as i64).to_le_bytes()) } Some(b'd') => { self.pad(8); self.0.extend(n().to_le_bytes()) }
            Some(b's' | b'o') => self.s(&js::to_text(v)), Some(b'g') => self.g(&js::to_text(v)), Some(b'v') => { let k = js::to_text(js::idx(v, 0).0); self.g(&k); self.put(&k, js::idx(v, 1).0) }
            Some(b'a') => { let e = &g[1..]; self.u(0); let at = self.0.len() - 4; self.pad(align(e)); let from = self.0.len(); if let Some(d) = e.strip_prefix('{') { let (k, r) = split(d); let (val, _) = split(r); for (n, x) in crate::view::pairs(v) { self.pad(8); let n = Jv(js::text(&n)); self.put(k, n.0); let x = Jv(js::to(&x)); self.put(val, x.0) } } else { for i in 0..js::len(v) { self.put(e, js::idx(v, i as u32).0) } } let n = (self.0.len() - from) as u32; self.0[at..at + 4].copy_from_slice(&n.to_le_bytes()) }
            Some(b'(') => { self.pad(8); let mut r = &g[1..g.len() - 1]; let mut i = 0; while !r.is_empty() { let (one, more) = split(r); self.put(one, js::idx(v, i).0); i += 1; r = more } } _ => {} }
    }
}
fn align(g: &str) -> usize { match g.as_bytes().first() { Some(b'y' | b'g' | b'v') => 1, Some(b'n' | b'q') => 2, Some(b'x' | b't' | b'd' | b'(' | b'{') => 8, _ => 4 } }
/// the first kind in there, and the rest
fn split(g: &str) -> (&str, &str) { let b = g.as_bytes(); let mut i = 0; while b.get(i) == Some(&b'a') { i += 1 } let mut d = 0; while i < b.len() { match b[i] { b'(' | b'{' => d += 1, b')' | b'}' => d -= 1, _ => {} } i += 1; if d <= 0 { break } } g.split_at(i.min(g.len())) }
fn send(sys: u8, kind: u8, head: &[(u8, &str, &str)], answers: u32, sig: &str, args: &[JSValue], flags: u8) -> u32 {
    let l = match st(|s| s.lines[sys as usize].clone()) { Some(l) => l, None => match open(sys) { Some(l) => l, None => return 0 } }; let mut body = W(vec![]); let (mut r, mut i) = (sig, 0); while !r.is_empty() { let (one, more) = split(r); body.put(one, args.get(i).copied().unwrap_or(js::UNDEF)); i += 1; r = more }
    let n = l.n.fetch_add(1, Relaxed); let mut w = W(vec![b'l', kind, flags, 1]); w.u(body.0.len() as u32); w.u(n); w.u(0); let from = w.0.len(); let f = |w: &mut W, k: u8, g: &str| { w.pad(8); w.0.push(k); w.g(g) };
    for (k, g, v) in head { if v.is_empty() { continue } f(&mut w, *k, g); w.s(v) } if answers > 0 { f(&mut w, 5, "u"); w.u(answers) } if !sig.is_empty() { f(&mut w, 8, "g"); w.g(sig) } let len = (w.0.len() - from) as u32; w.0[12..16].copy_from_slice(&len.to_le_bytes()); w.pad(8); w.0.extend(body.0); let _ = l.out.lock().unwrap().write_all(&w.0); n
}

// ---------- what comes in ----------
struct R<'a> { b: &'a [u8], at: usize, le: bool }
impl R<'_> {
    fn pad(&mut self, n: usize) { self.at = self.at.div_ceil(n) * n } fn take(&mut self, n: usize) -> &[u8] { let a = self.at.min(self.b.len()); let e = (a + n).min(self.b.len()); self.at = a + n; &self.b[a..e] }
    fn n<const N: usize>(&mut self) -> [u8; N] { self.pad(N); let le = self.le; let mut o = [0u8; N]; let s = self.take(N); if s.len() == N { o.copy_from_slice(s) } if !le { o.reverse() } o }
    fn u(&mut self) -> u32 { u32::from_le_bytes(self.n()) } fn s(&mut self) -> String { let n = self.u() as usize; let s = String::from_utf8_lossy(self.take(n)).into_owned(); self.at += 1; s } fn g(&mut self) -> String { let n = self.take(1).first().copied().unwrap_or(0) as usize; let s = String::from_utf8_lossy(self.take(n)).into_owned(); self.at += 1; s }
    fn get(&mut self, g: &str, deep: u8) -> JSValue {
        if deep > 40 || self.at > self.b.len() { return js::UNDEF } let f = |v: f64| js::to(&V::F(v));
        match g.as_bytes().first() { Some(b'y') => { let v = self.take(1).first().copied().unwrap_or(0); f(v as f64) } Some(b'b') => { let v = self.u() != 0; js::to(&V::B(v)) } Some(b'n') => f(i16::from_le_bytes(self.n()) as f64), Some(b'q') => f(u16::from_le_bytes(self.n()) as f64), Some(b'i') => f(self.u() as i32 as f64), Some(b'u' | b'h') => f(self.u() as f64), Some(b'x') => f(i64::from_le_bytes(self.n()) as f64), Some(b't') => f(u64::from_le_bytes(self.n()) as f64), Some(b'd') => f(f64::from_le_bytes(self.n())),
            Some(b's' | b'o') => js::text(&self.s()), Some(b'g') => js::text(&self.g()), Some(b'v') => { let k = self.g(); self.get(&k, deep + 1) }
            Some(b'a') => { let e = g[1..].to_string(); let n = self.u() as usize; self.pad(align(&e)); let end = (self.at + n).min(self.b.len());
                if e == "y" { let b = self.take(n); return unsafe { q::JS_NewArrayBufferCopy(js::cx(), b.as_ptr(), b.len() as _) } }
                if let Some(d) = e.strip_prefix('{') { let (k, r) = split(d); let val = split(r).0; let o = js::obj(); while self.at < end { self.pad(8); let n = Jv(self.get(k, deep + 1)); let v = self.get(val, deep + 1); js::set(o, &js::to_text(n.0).replace('\0', ""), v) } return o } let mut l = vec![]; while self.at < end { l.push(self.get(&e, deep + 1)) } js::array(l) }
            Some(b'(') => { self.pad(8); let mut r = &g[1..g.len() - 1]; let mut l = vec![]; while !r.is_empty() { let (one, more) = split(r); l.push(self.get(one, deep + 1)); r = more } js::array(l) } _ => { self.at = self.b.len() + 1; js::UNDEF } }
    }
}
fn got(sys: u8, m: Vec<u8>) {
    let le = m[0] == b'l'; let (kind, flags) = (m[1], m[2]); let mut r = R { b: &m, at: 8, le }; let serial = r.u(); let hl = r.u() as usize; let (mut path, mut iface, mut member, mut error, mut from, mut sig, mut answers) = (String::new(), String::new(), String::new(), String::new(), String::new(), String::new(), 0);
    while r.at < 16 + hl { r.pad(8); let k = r.take(1).first().copied().unwrap_or(0); let g = r.g(); match (k, g.as_str()) { (1, _) => path = r.s(), (2, _) => iface = r.s(), (3, _) => member = r.s(), (4, _) => error = r.s(), (5, _) => answers = r.u(), (6, _) => { r.s(); } (7, _) => from = r.s(), (8, _) => sig = r.g(), (_, "u") => { r.u(); } _ => break } }
    let mut b = R { b: &m[(16 + hl.div_ceil(8) * 8).min(m.len())..], at: 0, le }; let mut args = vec![]; let mut s = sig.as_str(); while !s.is_empty() { let (one, more) = split(s); args.push(b.get(one, 0)); s = more } let args = Jv(js::array(args));
    match kind {
        2 | 3 => { let Some(f) = st(|s| s.wait.remove(&(sys, answers))) else { return }; let e = Jv(if kind == 3 { js::text(&if error.is_empty() { "error".into() } else { error }) } else { q::JS_NULL }); run(&f, &[if kind == 3 { q::JS_NULL } else { args.0 }, e.0]); }
        4 => { let l: Vec<Jv> = st(|s| s.subs.iter().filter(|x| x.0 == sys && (x.1.is_empty() || x.1 == iface) && (x.2.is_empty() || x.2 == member)).map(|x| x.3.clone()).collect()); if l.is_empty() { return } let o = about(&from, &path, &iface, &member, &args); for f in l { run(&f, &[o.0]); } }
        1 => { if iface == "org.freedesktop.DBus.Peer" { send(sys, 2, &[(6, "s", &from)], serial, if member == "GetMachineId" { "s" } else { "" }, &[Jv(js::text("0")).0], 1); return }
            let f = st(|s| s.serve.get(&(sys, iface.clone())).cloned()); let o = about(&from, &path, &iface, &member, &args); js::set(o.0, "serial", js::int(serial as i32)); let a = f.and_then(|f| run(&f, &[o.0])); if a.as_ref().is_some_and(|a| matches!(js::from(unsafe { q::JS_DupValue(js::cx(), a.0) }), V::S(ref s) if &**s == "later")) { return } if flags & 1 != 0 { return }
            match a.filter(|a| js::is_array(a.0)) { Some(a) => { let g = js::to_text(js::idx(a.0, 0).0); let v: Vec<Jv> = { let l = js::idx(a.0, 1); (0..js::len(l.0)).map(|i| js::idx(l.0, i as u32)).collect() }; send(sys, 2, &[(6, "s", &from)], serial, &g, &v.iter().map(|v| v.0).collect::<Vec<_>>(), 1); } None => { let t = Jv(js::text(&format!("no {iface}.{member} at {path}"))); send(sys, 3, &[(4, "s", "org.freedesktop.DBus.Error.UnknownMethod"), (6, "s", &from)], serial, "s", &[t.0], 1); } } }
        _ => {}
    }
}
fn about(from: &str, path: &str, iface: &str, member: &str, args: &Jv) -> Jv { let o = js::obj(); for (k, v) in [("from", from), ("path", path), ("iface", iface), ("member", member)] { js::set(o, k, js::text(v)) } js::set(o, "args", args.clone().keep()); Jv(o) }
fn run(f: &Jv, a: &[JSValue]) -> Option<Jv> { let r = eng::quiet(|| js::call(f.0, js::UNDEF, a)); eng::flush_soon(); match r { Ok(v) => Some(v), Err(m) => { eng::say(&format!("services: {m}")); None } } }

// ---------- for services.js ----------
fn dup(a: &[JSValue], i: usize) -> Option<Jv> { a.get(i).filter(|v| js::is_fn(**v)).map(|v| unsafe { Jv(q::JS_DupValue(js::cx(), *v)) }) }
unsafe extern "C" fn call(_: *mut js::JSContext, _: JSValue, n: c_int, a: *mut JSValue) -> JSValue { let a = js::args(n, a); let s = |i| arg(a, i).s(); let sys = arg(a, 0).num() as u8; let list = a.get(6).copied().unwrap_or(js::UNDEF); let v: Vec<Jv> = if js::is_array(list) { (0..js::len(list)).map(|i| js::idx(list, i as u32)).collect() } else { vec![] }; let f = dup(a, 7);
    let id = send(sys, 1, &[(1, "o", &s(2)), (6, "s", &s(1)), (2, "s", &s(3)), (3, "s", &s(4))], 0, &s(5), &v.iter().map(|v| v.0).collect::<Vec<_>>(), f.is_none() as u8); if let Some(f) = f { if id == 0 { io::soon(0.0, io::Do::Js(f, vec![Jv(q::JS_NULL), Jv(js::text("no bus"))])) } else { st(|s| s.wait.insert((sys, id), f)); } } js::UNDEF }
unsafe extern "C" fn on(_: *mut js::JSContext, _: JSValue, n: c_int, a: *mut JSValue) -> JSValue { let a = js::args(n, a); let sys = arg(a, 0).num() as u8; let rule = arg(a, 1).s().to_string(); let new = st(|s| if s.rules.contains(&(sys, rule.clone())) { false } else { s.rules.push((sys, rule.clone())); true }); let part = |k: &str| rule.split(',').find_map(|p| p.strip_prefix(k)).map(|v| v.trim_matches('\'').to_string()).unwrap_or_default(); if let Some(f) = dup(a, 2) { let (i, m) = (part("interface="), part("member=")); st(|s| s.subs.push((sys, i, m, f))) } if new { let r = Jv(js::text(&format!("type='signal',{rule}"))); send(sys, 1, &[(1, "o", "/org/freedesktop/DBus"), (6, "s", "org.freedesktop.DBus"), (2, "s", "org.freedesktop.DBus"), (3, "s", "AddMatch")], 0, "s", &[r.0], 1); } js::UNDEF }
unsafe extern "C" fn serve(_: *mut js::JSContext, _: JSValue, n: c_int, a: *mut JSValue) -> JSValue { let a = js::args(n, a); let k = (arg(a, 0).num() as u8, arg(a, 1).s().to_string()); match dup(a, 2) { Some(f) => { st(|s| s.serve.insert(k, f)); } None => { st(|s| s.serve.remove(&k)); } } js::UNDEF }
unsafe extern "C" fn emit(_: *mut js::JSContext, _: JSValue, n: c_int, a: *mut JSValue) -> JSValue { let a = js::args(n, a); let s = |i| arg(a, i).s(); let v: Vec<Jv> = (0..js::len(a[5])).map(|i| js::idx(a[5], i as u32)).collect(); send(arg(a, 0).num() as u8, 4, &[(1, "o", &s(1)), (2, "s", &s(2)), (3, "s", &s(3))], 0, &s(4), &v.iter().map(|v| v.0).collect::<Vec<_>>(), 1); js::UNDEF }
/// answer(sys, to, serial, sig, args) or, with the name of an error at the end, that
unsafe extern "C" fn answer(_: *mut js::JSContext, _: JSValue, n: c_int, a: *mut JSValue) -> JSValue { let a = js::args(n, a); let (sys, to, serial) = (arg(a, 0).num() as u8, arg(a, 1).s().to_string(), arg(a, 2).num() as u32); let v: Vec<Jv> = (0..js::len(a[4])).map(|i| js::idx(a[4], i as u32)).collect(); let v: Vec<JSValue> = v.iter().map(|v| v.0).collect(); if a.len() > 5 { send(sys, 3, &[(4, "s", &arg(a, 5).s()), (6, "s", &to)], serial, &arg(a, 3).s(), &v, 1); } else { send(sys, 2, &[(6, "s", &to)], serial, &arg(a, 3).s(), &v, 1); } js::UNDEF }
pub fn start(o: JSValue) { let b = js::obj(); js::def(b, "answer", 0, answer); js::def(b, "call", 0, call); js::def(b, "on", 0, on); js::def(b, "serve", 0, serve); js::def(b, "emit", 0, emit); js::set(o, "bus", b) }
