//! rice-settings-rs [PAGE]: runs the QML files of DarkShadowShell's Settings without Qt and without a graphics driver.
//! The files are the ones Quickshell uses too (~/.config/quickshell/rice-settings), so both look and work the same.
//! It opens on that page; when it is open already it goes there, and without a page it closes (like rice-settings).
//! rice-settings-rs --app FOLDER [--shot ...]: another part of the shell (its shell.qml): rice-app and rice-welcome start it.
//! rice-settings-rs --shot FILE.png PAGE WIDTH HEIGHT [SCALE [SECONDS [SCROLL]]]: a picture of it, without a window (tests).
#![allow(static_mut_refs)]
mod anim; mod dir; mod draw; mod eng; mod fx; mod gfx; mod img; mod ink; mod input; mod io; mod js; mod layout; mod media; mod qml; mod qt; mod sky; mod text; mod types; mod view; mod wl;
use eng::{alive, e, num, ob, peek, put}; use js::{at, Id, V}; use types::{A, T};
use std::time::{Duration, Instant};
pub fn blink_on() -> bool { input::blink(anim::now()) }
pub fn home() -> String { std::env::var("HOME").unwrap_or_default() }
/// another part of the shell than Settings: --app FOLDER (its shell.qml: Files, Photos, the welcome ...)
static APP: std::sync::OnceLock<String> = std::sync::OnceLock::new();
pub fn app() -> bool { APP.get().is_some() }
fn dir() -> String { if let Some(d) = APP.get() { return d.clone() } std::env::var("RICE_SETTINGS_DIR").unwrap_or_else(|_| format!("{}/.config/quickshell/rice-settings", home())) }
/// reads the files and makes everything in them; the window it finds, and the others (the dark around it during the tour)
pub fn boot(before: impl FnOnce()) -> Result<(Id, Vec<Id>), String> {
    // what stands in settings-show is old news: only what comes from now on counts. And it never waits hidden, it opens at once
    if !app() { std::env::set_var("RICE_SETTINGS_KEEP", "0"); std::env::remove_var("RICE_SETTINGS_HIDDEN"); std::env::set_var("RICE_SETTINGS_BASELINE", std::fs::read_to_string(format!("{}/.cache/rice/settings-show", home())).unwrap_or_default()); }
    io::start(); let dir = dir(); if std::env::var_os("RICE_RS_STILL").is_some() { anim::still(true) } text::preload(); eng::start(&dir); before(); let s = eng::load(&format!("{dir}/shell.qml"))?; let c = std::rc::Rc::new(eng::Ctx { up: None, ids: Default::default(), root: Default::default(), file: s.clone(), data: Default::default() }); let root = eng::alloc(T::Object, &c, 0, "root"); e().root = root; qt::mpris();
    let r = eng::make(&s.f.root, &c, 0, |_| {})?; let all: Vec<Id> = std::iter::once(r).chain(ob(r).own.iter().copied()).filter(|w| types::is(ob(*w).ty, T::Window)).collect(); let w = all.iter().copied().find(|w| ob(*w).ty == T::FloatingWindow).or(all.first().copied()).ok_or("no window in shell.qml")?; e().root = w; Ok((w, all.into_iter().filter(|x| *x != w).collect()))
}
/// go to a page the way `rice-settings N` does it (Bar layout and Bar styles are on the Bar page now)
pub fn go(win: Id, page: usize) { let p = match page { 3 | 45 => 2, p => p }; let names = eng::get(win, at("pages")); let ok = if let V::J(j) = &names { p < js::len(j.0) && !js::from(js::gets(js::idx(j.0, p as u32).0, "name").0).s().is_empty() } else { true }; if ok { put(win, at("page"), V::F(p as f64)); } }
fn main() {
    let mut a: Vec<String> = std::env::args().skip(1).collect(); if a.first().is_some_and(|x| x == "--app") && a.len() > 1 { let _ = APP.set(a[1].trim_end_matches('/').to_string()); a.drain(..2); extern "C" { fn prctl(o: i32, n: *const std::ffi::c_char) -> i32; } unsafe { prctl(15, c"rice-app-rs".as_ptr()); } } match a.first().map(String::as_str) { Some("--version") => println!("rice-settings-rs {}", env!("CARGO_PKG_VERSION")), Some("--has") => std::process::exit(if a.get(1).is_some_and(|p| p.parse::<u32>().is_ok()) && std::path::Path::new(&format!("{}/shell.qml", dir())).exists() { 0 } else { 1 }), Some("--shot") => shot(&a[1..]), Some("--check") => check(a.get(1).and_then(|v| v.parse().ok()).unwrap_or(0.8)), _ => wl::run(&a) }
}
/// rice-settings-rs [--app FOLDER] --check [SECONDS]: every page once, without a window; it says what in the files this program does not understand
fn check(each: f64) {
    let (tx, rx) = std::sync::mpsc::channel(); io::listen(Box::new(move |e| { let _ = tx.send(e); })); let t0 = Instant::now(); let now = || t0.elapsed().as_secs_f64() + 10.0; anim::set_now(now()); io::set_now(now()); let win = match boot(|| {}) { Ok(w) => w.0, Err(m) => { eprintln!("{m}"); std::process::exit(1) } }; put(win, A().width, V::F(1152.0)); put(win, A().height, V::F(797.0));
    let names = eng::get(win, at("pages")); let n = if let V::J(j) = &names { js::len(j.0) } else { 0 }; let mut cv = gfx::Canvas::default(); let mut seen = 0;
    let n = if app() { 1 } else { n }; for p in 0..n { if app() { seen = 99 } else { let name = if let V::J(j) = &names { js::from(js::gets(js::idx(j.0, p as u32).0, "name").0).s() } else { "".into() }; if name.is_empty() { continue } seen += 1; go(win, p); } let end = now() + each; while now() < end { while let Ok(e) = rx.try_recv() { io::got(e) } let t = now(); io::due(t); anim::tick(t); eng::flush(); draw::frame(win, &mut cv, 1152.0, 797.0, 1.0); layout::with(|t| { let mut px = vec![0u32; (cv.pw * cv.ph) as usize]; cv.paint(&mut px, &[[0, 0, cv.pw, cv.ph]], t) }); std::thread::sleep(Duration::from_millis(20)) } }
    let mut bad: Vec<&String> = e().said.keys().filter(|m| ["SyntaxError", "is not defined", "has no property", "no type", "not a function", "never come to rest", "too deep"].iter().any(|k| m.contains(k))).collect(); bad.sort(); for m in &bad { println!("{m}") } if app() { println!("{} problems", bad.len()) } else { println!("{seen} pages, {} problems", bad.len()) } std::process::exit(if bad.is_empty() && seen > 50 { 0 } else { 1 })
}
/// a picture without a window: what the tests compare
fn shot(a: &[String]) {
    let g = |i: usize, d: f64| a.get(i).and_then(|v| v.parse::<f64>().ok()).unwrap_or(d); let (page, w, h, sc, secs, scroll) = (g(1, 0.0), g(2, 1152.0), g(3, 797.0), g(4, 1.0), g(5, 3.0), g(6, 0.0)); let (tx, rx) = std::sync::mpsc::channel(); io::listen(Box::new(move |e| { let _ = tx.send(e); }));
    let t0 = Instant::now(); let clock = |t: Instant| t.elapsed().as_secs_f64() + 10.0; anim::set_now(clock(t0)); io::set_now(clock(t0)); let win = match boot(|| {}) { Ok(w) => w.0, Err(m) => { eprintln!("{m}"); std::process::exit(1) } }; let count = || e().objs.iter().flatten().count(); eprintln!("made in {:.0} ms: {} objects, {} bindings worked out, {} pieces compiled", t0.elapsed().as_secs_f64() * 1000.0, count(), e().count.0, e().count.1);
    put(win, A().width, V::F(w)); put(win, A().height, V::F(h)); let mut cv = gfx::Canvas::default(); let mut paged = false; let mut n = 0u32; let (mut tb, mut worst) = (0.0f64, 0.0f64); let mut acts: Vec<String> = std::env::var("RICE_RS_ACT").unwrap_or_default().replace(";;", "\u{1}").split('\u{1}').map(|s| s.trim().to_string()).filter(|s| !s.is_empty()).rev().collect(); let mut wait = 1.5;
    while t0.elapsed().as_secs_f64() < secs {
        while let Ok(e) = rx.try_recv() { io::got(e) } let t = clock(t0); io::due(t); anim::tick(t); input::tick(t); media::tick(); eng::flush(); if !paged { paged = true; if page > 0.0 { go(win, page as usize) } }
        let el = t0.elapsed().as_secs_f64(); if el > wait { if let Some(x) = acts.pop() { let p: Vec<&str> = x.split_whitespace().collect(); let v = |i: usize| p.get(i).and_then(|v| v.parse::<f64>().ok()).unwrap_or(0.0); wait = el + 0.05; match p[0] { "mv" => input::moved(win, v(1), v(2), t), "down" => input::pressed(win, 1, v(1), v(2), t), "up" => input::released(win, 1, v(1), v(2), t), "click" => { input::moved(win, v(1), v(2), t); input::pressed(win, 1, v(1), v(2), t); input::released(win, 1, v(1), v(2), t) } "wheel" => input::wheel(win, v(1), v(2), (0.0, v(3)), (0.0, 0.0), true), "type" => for c in x[5..].chars() { input::key(c.to_ascii_uppercase() as i32, &c.to_string(), true, false); }, "key" => { input::key(i32::from_str_radix(p[1], 16).unwrap_or(0), "", true, false); } "js" => match js::eval(&x[3..], "act") { Ok(r) => eprintln!("= {}", js::to_text(r.0)), Err(m) => eprintln!("{m}") }, "sleep" => wait = el + v(1), "page" => go(win, v(1) as usize), "rss" => { let s = std::fs::read_to_string("/proc/self/status").unwrap_or_default(); eprintln!("{}: {} objects {}", x, count(), s.lines().find(|l| l.starts_with("RssAnon")).unwrap_or("")) } _ => {} } } }
        let t1 = Instant::now(); e().redraw = false; e().spy = true; draw::frame(win, &mut cv, w, h, sc as f32); e().spy = false; let d = t1.elapsed().as_secs_f64(); tb += d; worst = worst.max(d); n += 1; if e().clean { e().clean = false; js::gc(); img::tidy(); draw::tidy(); io::trim() } std::thread::sleep(Duration::from_millis(8)); if !alive(win) { break } }
    if scroll > 0.0 { let s = peek(win, at("scroller")).o(); if alive(s) { put(s, A().cy, V::F(scroll.min((num(s, A().ch) - num(s, A().height)).max(0.0)))); for _ in 0..60 { let t = clock(t0); io::due(t); anim::tick(t); while let Ok(e) = rx.try_recv() { io::got(e) } draw::frame(win, &mut cv, w, h, sc as f32); std::thread::sleep(Duration::from_millis(16)) } } }
    draw::frame(win, &mut cv, w, h, sc as f32); let (pw, ph) = (cv.pw, cv.ph); let mut px = vec![0u32; (pw * ph) as usize]; let t = Instant::now(); layout::with(|t| cv.paint(&mut px, &[[0, 0, pw, ph]], t)); eprintln!("{n} frames, {:.2} ms each to work out ({:.1} at most), {:.1} ms to paint {} things, {} objects, {} bindings in all", tb / n as f64 * 1000.0, worst * 1000.0, t.elapsed().as_secs_f64() * 1000.0, cv.items.len(), count(), e().count.0);
    let mut im = image::RgbaImage::new(pw as u32, ph as u32); for (o, v) in im.pixels_mut().zip(&px) { let al = v >> 24; let q = |s: u32| if al == 0 { 0 } else { (((v >> s & 255) * 255 + al / 2) / al).min(255) as u8 }; *o = image::Rgba([q(16), q(8), q(0), al as u8]) } im.save(&a[0]).expect("the picture"); std::process::exit(0)
}

#[cfg(test)]
mod tests {
    /// every file of the shell can be read, not only those of Settings
    #[test]
    fn reads_the_files() { let d = concat!(env!("CARGO_MANIFEST_DIR"), "/../../quickshell"); let mut n = 0; for s in std::fs::read_dir(d).unwrap().flatten() { for f in std::fs::read_dir(s.path()).into_iter().flatten().flatten() { let p = f.path().to_string_lossy().into_owned(); if p.ends_with(".qml") { if let Err(m) = crate::qml::parse(&p, &std::fs::read_to_string(&p).unwrap()) { panic!("{m}") } n += 1 } } } assert!(n > 300, "{n} files") }
    #[test]
    fn reads_bindings() { let f = crate::qml::parse("x.qml", "import QtQuick\nItem { id: a; property int n: 2\n width: n\n * 3\n onNChanged: if (n > 1) b()\n else c()\n signal hit(int k)\n function b() { return /}/.test(\"}\") }\n Text { text: n ? \"a\" : \"b\" } }").unwrap(); assert_eq!((f.root.decls.len(), f.root.binds.len(), f.root.funcs.len(), f.root.kids.len(), f.root.sigs.len()), (1, 2, 1, 1, 1)) }
    #[test]
    fn colors() { assert_eq!(crate::js::color_text(crate::qt::color("#80ff0000").unwrap()), "#80ff0000"); assert_eq!(crate::qt::color("#fff"), Some([1.0; 4])); assert_eq!(crate::qt::color("nothing"), None) }
    #[test]
    fn svg() { let p = crate::ink::svg_path("M0 0h10v10H0z m2,2 l3 0 a1 1 0 0 1 2 0").unwrap(); let b = p.bounds(); assert!(b.width() >= 10.0 && b.height() >= 10.0) }
}
