//! What JavaScript finds in Qt and Quickshell: colors, dates, words of a language, and the players of the desktop.
use crate::{eng::{self, alive, cell, e, ob, peek, set_raw}, io, js::{self, arg, at, Id, Jv, JSValue, V}, types::{Nat, A, T}};
use rquickjs_sys as q;
use std::{cell::RefCell, ffi::c_int, rc::Rc};

fn hex(s: &str) -> Option<[f32; 4]> { let h = s.strip_prefix('#')?; let b: Vec<u32> = h.chars().map(|c| c.to_digit(16)).collect::<Option<_>>()?; let v = |i: usize| (b[i] * 16 + b[i + 1]) as f32 / 255.0; Some(match b.len() { 3 => [b[0] as f32 / 15.0, b[1] as f32 / 15.0, b[2] as f32 / 15.0, 1.0], 4 => [b[1] as f32 / 15.0, b[2] as f32 / 15.0, b[3] as f32 / 15.0, b[0] as f32 / 15.0], 6 => [v(0), v(2), v(4), 1.0], 8 => [v(2), v(4), v(6), v(0)], _ => return None }) }
pub fn color(s: &str) -> Option<[f32; 4]> {
    let s = s.trim(); if s.starts_with('#') { return hex(s) } if s.is_empty() { return None }
    if let Some(r) = s.strip_prefix("rgba(").or_else(|| s.strip_prefix("rgb(")) { let p: Vec<f32> = r.trim_end_matches(')').split(',').filter_map(|x| x.trim().parse().ok()).collect(); if p.len() >= 3 { return Some([p[0] / 255.0, p[1] / 255.0, p[2] / 255.0, p.get(3).copied().unwrap_or(1.0)]) } }
    let h = match s.to_ascii_lowercase().as_str() { "transparent" => return Some([0.0; 4]), "white" => "#ffffff", "black" => "#000000", "red" => "#ff0000", "green" => "#008000", "blue" => "#0000ff", "yellow" => "#ffff00", "cyan" | "aqua" => "#00ffff", "magenta" | "fuchsia" => "#ff00ff", "gray" | "grey" => "#808080", "lightgray" | "lightgrey" => "#d3d3d3", "darkgray" | "darkgrey" => "#a9a9a9", "orange" => "#ffa500", "pink" => "#ffc0cb", "purple" => "#800080", "gold" => "#ffd700", "silver" => "#c0c0c0", "brown" => "#a52a2a", "lime" => "#00ff00", "navy" => "#000080", "teal" => "#008080", "maroon" => "#800000", "olive" => "#808000", "violet" => "#ee82ee", "indigo" => "#4b0082", "crimson" => "#dc143c", "tomato" => "#ff6347", "salmon" => "#fa8072", "skyblue" => "#87ceeb", "steelblue" => "#4682b4", "whitesmoke" => "#f5f5f5", _ => return None }; hex(h)
}
fn hue(c: [f32; 4]) -> (f32, f32, f32) { let (mx, mn) = (c[0].max(c[1]).max(c[2]), c[0].min(c[1]).min(c[2])); let d = mx - mn; let h = if d <= 0.0 { -1.0 } else if mx == c[0] { ((c[1] - c[2]) / d).rem_euclid(6.0) / 6.0 } else if mx == c[1] { ((c[2] - c[0]) / d + 2.0) / 6.0 } else { ((c[0] - c[1]) / d + 4.0) / 6.0 }; (h, mx, mn) }
fn hsv(h: f32, s: f32, v: f32, a: f32) -> [f32; 4] { let h = h.rem_euclid(1.0) * 6.0; let i = h.floor(); let f = h - i; let (p, q, t) = (v * (1.0 - s), v * (1.0 - s * f), v * (1.0 - s * (1.0 - f))); let (r, g, b) = match i as i32 { 0 => (v, t, p), 1 => (q, v, p), 2 => (p, v, t), 3 => (p, q, v), 4 => (t, p, v), _ => (v, p, q) }; [r, g, b, a] }
fn hsl(h: f32, s: f32, l: f32, a: f32) -> [f32; 4] { let c = (1.0 - (2.0 * l - 1.0).abs()) * s; let m = l - c / 2.0; let v = c + m; if s <= 0.0 || v <= 0.0 { return [l, l, l, a] } hsv(h, c / v, v, a) }
fn col(v: V) -> Option<[f32; 4]> { match v { V::C(c) => Some(c), V::S(s) => color(&s), V::J(j) => color(&js::to_text(j.0)), _ => None } }

macro_rules! f { ($n:ident, $a:ident, $t:ident, $b:block) => { unsafe extern "C" fn $n(_: *mut js::JSContext, $t: JSValue, n: c_int, a: *mut JSValue) -> JSValue { let $a = js::args(n, a); let _ = $t; $b } } }
fn n(a: &[JSValue], i: usize, d: f32) -> f32 { match arg(a, i) { V::U => d, v => v.num() as f32 } }
fn c(v: [f32; 4]) -> JSValue { js::color(v.map(|x| x.clamp(0.0, 1.0))) }
f!(rgba, a, _t, { c([n(a, 0, 0.0), n(a, 1, 0.0), n(a, 2, 0.0), n(a, 3, 1.0)]) });
f!(hsla, a, _t, { c(hsl(n(a, 0, 0.0), n(a, 1, 0.0).clamp(0.0, 1.0), n(a, 2, 0.0).clamp(0.0, 1.0), n(a, 3, 1.0))) });
f!(hsva, a, _t, { c(hsv(n(a, 0, 0.0), n(a, 1, 0.0).clamp(0.0, 1.0), n(a, 2, 0.0).clamp(0.0, 1.0), n(a, 3, 1.0))) });
f!(shade, a, _t, { let Some(k) = col(arg(a, 0)) else { return js::UNDEF }; let f = n(a, 1, 1.0); let (h, mx, mn) = hue(k); let mut s = if mx > 0.0 { (mx - mn) / mx } else { 0.0 }; let mut v = mx * f; if v > 1.0 { s = (s - (v - 1.0)).max(0.0); v = 1.0 } c(hsv(h.max(0.0), s, v, k[3])) });
f!(tint, a, _t, { let (Some(b), Some(t)) = (col(arg(a, 0)), col(arg(a, 1))) else { return js::UNDEF }; let k = t[3]; c([b[0] + (t[0] - b[0]) * k, b[1] + (t[1] - b[1]) * k, b[2] + (t[2] - b[2]) * k, k + (1.0 - k) * b[3]]) });
f!(color_, a, _t, { match col(arg(a, 0)) { Some(k) => c(k), None => js::throw("not a color") } });
f!(alpha, a, _t, { match col(arg(a, 0)) { Some(k) => c([k[0], k[1], k[2], n(a, 1, 1.0)]), None => js::UNDEF } });
f!(later, a, _t, { if let Some(x) = a.first() { if js::is_fn(*x) { let d = |v: &JSValue| unsafe { Jv(q::JS_DupValue(js::cx(), *v)) }; io::later(d(x), a[1..].iter().map(d).collect()) } } js::UNDEF });
f!(url, a, _t, { js::text(&format!("file://{}", crate::view::path(&arg(a, 0).s()))) });
f!(families, _a, _t, { js::array(crate::text::families().iter().map(|s| js::text(s)).collect()) });
f!(component, a, _t, { let p = crate::view::path(&arg(a, 0).s()); let bad = std::fs::read_to_string(&p).map(|t| t.contains("import QtMultimedia")).unwrap_or(true); if bad { let o = js::obj(); js::set(o, "status", js::to(&V::F(3.0))); return o } match eng::file_comp(&p, None) { Ok(i) => eng::wrap(i), Err(m) => { eng::say(&m); let o = js::obj(); js::set(o, "status", js::to(&V::F(3.0))); o } } });
f!(make, a, _t, { let up = arg(a, 1).o(); if !alive(up) { return q::JS_NULL } let name = format!("{}/@{}", e().dir, e().files.len()); match crate::qml::parse(&name, &arg(a, 0).s()) { Ok(f) => { let s = Rc::new(eng::Src { f }); let cx = Rc::new(eng::Ctx { up: Some(ob(up).ctx.clone()), ids: Default::default(), root: Default::default(), file: s.clone(), data: Default::default() }); match eng::make(&s.f.root, &cx, up, |_| {}) { Ok(i) => eng::wrap(i), Err(_) => q::JS_NULL } } Err(m) => { eng::say(&m); q::JS_NULL } } });
f!(quit, a, _t, { e().quit = true; if let Some(c) = a.first() { e().code = js::from(unsafe { q::JS_DupValue(js::cx(), *c) }).num() as i32 } js::UNDEF });
f!(log, a, _t, { if e().complain { eprintln!("qml: {}", a.iter().map(|v| js::to_text(*v)).collect::<Vec<_>>().join(" ")) } js::UNDEF });
f!(say, a, _t, { use std::io::Write; let mut o = std::io::stdout(); if writeln!(o, "{}", arg(a, 0).s()).and_then(|_| o.flush()).is_err() { e().quit = true } js::UNDEF });
f!(gc, _a, _t, { io::soon(0.0, io::Do::Call(Jv(js::eval("(function(){})", "").map(|v| v.keep()).unwrap_or(js::UNDEF)))); e().clean = true; js::UNDEF });
f!(env, a, _t, { if &*arg(a, 0).s() == "RICE_IN_RUST" { return js::text("1") } std::env::var(&*arg(a, 0).s()).map(|s| js::text(&s)).unwrap_or(q::JS_NULL) });
f!(run, a, _t, { io::detached(&arg(a, 0)); js::UNDEF });
f!(lang, _a, _t, { js::text(&std::env::var("LC_ALL").or_else(|_| std::env::var("LANG")).unwrap_or("en_US".into()).split('.').next().unwrap_or("en_US").replace("C", "en_US")) });
f!(words, a, _t, {
    use chrono::{Locale, NaiveDate}; let l = Locale::try_from(&*arg(a, 0).s()).or_else(|_| { let s = arg(a, 0).s().to_string(); let two = s.split(['_', '-']).next().unwrap_or("en").to_string(); let up = match two.as_str() { "en" => "US".into(), "uk" => "UA".into(), "cs" => "CZ".into(), "da" => "DK".into(), "sv" => "SE".into(), "el" => "GR".into(), "ja" => "JP".into(), "ko" => "KR".into(), "zh" => "CN".into(), t => t.to_uppercase() }; Locale::try_from(format!("{two}_{up}").as_str()) }).unwrap_or(Locale::en_US); let o = js::obj();
    let day = |f: &str| js::array((0..7).map(|d| js::text(&NaiveDate::from_ymd_opt(2023, 1, 1 + d).unwrap().format_localized(f, l).to_string())).collect()); let mon = |f: &str| js::array((1..13).map(|m| js::text(NaiveDate::from_ymd_opt(2023, m, 1).unwrap().format_localized(f, l).to_string().trim_start_matches(|c: char| c.is_ascii_digit() || c == ' '))).collect());
    js::set(o, "ds", day("%a")); js::set(o, "dl", day("%A")); js::set(o, "ms", mon("%b")); js::set(o, "ml", mon("%B")); js::set(o, "mf", mon("%B")); let t = l.to_string(); let (g, p) = match &t[..2] { "en" | "ja" | "zh" | "ko" | "th" | "he" => (",", "."), "de" | "it" | "es" | "nl" | "id" | "tr" | "da" | "el" | "ro" | "vi" => (".", ","), "pt" => (if t.starts_with("pt_BR") { "." } else { "\u{a0}" }, ","), "fr" => ("\u{202f}", ","), _ => ("\u{a0}", ",") }; js::set(o, "group", js::text(g)); js::set(o, "point", js::text(p)); o
});
f!(table, _a, _t, { js::text(include_str!("words.json")) });
f!(apps, _a, _t, {
    let l = std::env::var("LC_ALL").or_else(|_| std::env::var("LC_MESSAGES")).or_else(|_| std::env::var("LANG")).unwrap_or_default(); let l = l.split('.').next().unwrap_or("").to_string(); let two = l.split('_').next().unwrap_or("").to_string(); let home = std::env::var("HOME").unwrap_or_default();
    let mut dirs = vec![std::env::var("XDG_DATA_HOME").unwrap_or(format!("{home}/.local/share"))]; dirs.extend(std::env::var("XDG_DATA_DIRS").unwrap_or("/usr/local/share:/usr/share".into()).split(':').map(String::from)); dirs.push(format!("{home}/.local/share/flatpak/exports/share")); dirs.push("/var/lib/flatpak/exports/share".into()); let mut seen = std::collections::HashSet::new(); let mut out = vec![];
    fn walk(d: &std::path::Path, pre: &str, v: &mut Vec<(String, std::path::PathBuf)>, deep: u8) { if let Ok(r) = std::fs::read_dir(d) { for f in r.flatten() { let n = f.file_name().to_string_lossy().into_owned(); let p = f.path(); if let Some(i) = n.strip_suffix(".desktop") { v.push((format!("{pre}{i}"), p)) } else if deep < 3 && p.is_dir() { walk(&p, &format!("{pre}{n}-"), v, deep + 1) } } } }
    for d in dirs { let mut v = vec![]; walk(&std::path::Path::new(&d).join("applications"), "", &mut v, 0); v.sort(); for (id, p) in v { if !seen.insert(id.clone()) { continue } let Ok(t) = std::fs::read(&p) else { continue }; let t = String::from_utf8_lossy(&t).into_owned(); let mut on = false; let mut m: std::collections::HashMap<&str, &str> = Default::default(); for x in t.lines() { let x = x.trim(); if x.starts_with('[') { if on { break } on = x == "[Desktop Entry]"; continue } if on { if let Some((k, v)) = x.split_once('=') { m.insert(k.trim(), v.trim()); } } }
        let g = |k: &str| m.get(format!("{k}[{l}]").as_str()).or_else(|| m.get(format!("{k}[{two}]").as_str())).or_else(|| m.get(k)).map(|s| s.replace("\\s", " ").replace("\\n", "\n")).unwrap_or_default(); if g("Type") != "Application" || g("Hidden") == "true" { continue } let o = js::obj(); let list = |s: String| js::array(s.split(';').filter(|x| !x.is_empty()).map(js::text).collect());
        for (k, v) in [("id", id), ("name", g("Name")), ("genericName", g("GenericName")), ("comment", g("Comment")), ("icon", g("Icon")), ("execString", g("Exec")), ("workingDirectory", g("Path")), ("startupClass", g("StartupWMClass"))] { js::set(o, k, js::text(&v)) } js::set(o, "noDisplay", js::to(&V::B(g("NoDisplay") == "true"))); js::set(o, "runInTerminal", js::to(&V::B(g("Terminal") == "true"))); js::set(o, "categories", list(g("Categories"))); js::set(o, "keywords", list(g("Keywords")));
        let mut cmd: Vec<String> = vec![]; let mut cur = String::new(); let (mut q, mut any) = (false, false); let mut it = m.get("Exec").copied().unwrap_or("").chars().peekable(); while let Some(c) = it.next() { match c { '"' => { q = !q; any = true } '\\' if q => if let Some(n) = it.next() { cur.push(n) }, '%' => match it.next() { Some('%') => cur.push('%'), Some('c') => cur += &g("Name"), _ => {} }, ' ' if !q => { if any || !cur.is_empty() { cmd.push(std::mem::take(&mut cur)) } any = false } c => cur.push(c) } } if any || !cur.is_empty() { cmd.push(cur) } js::set(o, "command", js::array(cmd.iter().map(|s| js::text(s)).collect())); out.push(o) } }
    js::array(out)
});
f!(single, _a, t, { let k = js::from(t).s(); eng::wrap(eng::single(&k)) });
unsafe extern "C" fn getter(_: *mut js::JSContext, _: JSValue, _: c_int, _: *mut JSValue, _: c_int, d: *mut JSValue) -> JSValue { let k = js::to_text(*d); eng::wrap(eng::single(&k)) }
// a color in JavaScript: c.r, c.hslHue, String(c)
unsafe extern "C" fn col_get(_: *mut js::JSContext, t: JSValue, _: c_int, a: *mut JSValue, k: c_int, _: *mut JSValue) -> JSValue {
    let p = js::opaque(t, js::COLOR) as *mut [f32; 4]; if p.is_null() { return js::UNDEF } let v = *p; if k == 20 { return js::text(&js::color_text(v)) } if k >= 100 { let x = js::from(*a).num() as f32; let i = (k - 100) as usize; if i < 4 { (*p)[i] = x } return js::UNDEF } let (h, mx, mn) = hue(v); let l = (mx + mn) / 2.0;
    js::to(&V::F(match k { 0..=3 => v[k as usize], 4 | 7 => h, 5 => if mx > 0.0 { (mx - mn) / mx } else { 0.0 }, 6 => mx, 8 => if mx <= mn { 0.0 } else { (mx - mn) / (1.0 - (2.0 * l - 1.0).abs()).max(1e-6) }, _ => l } as f64))
}
pub fn start() { unsafe {
    let o = js::obj(); for (k, f) in [("rgba", rgba as js::Cfn), ("hsla", hsla), ("hsva", hsva), ("shade", shade), ("tint", tint), ("color", color_), ("alpha", alpha), ("later", later), ("url", url), ("families", families), ("component", component), ("make", make), ("quit", quit), ("log", log), ("gc", gc), ("env", env), ("run", run), ("lang", lang), ("words", words), ("table", table), ("single", single), ("apps", apps), ("say", say)] { js::def(o, k, 0, f) }
    js::set(o, "dir", js::text(&e().dir)); js::set(o, "pid", js::to(&V::F(std::process::id() as f64))); let g = js::eval("globalThis", "").unwrap(); js::set(g.0, "__qt", o); crate::serv::start(o); for (s, n) in [(include_str!("prelude.js"), "prelude"), (include_str!("services.js"), "services")] { if let Err(m) = js::eval(s, n) { panic!("{m}") } }
    let p = q::JS_GetClassProto(js::cx(), js::COLOR as _); let fl = (q::JS_PROP_CONFIGURABLE | q::JS_PROP_ENUMERABLE) as c_int; for (i, k) in ["r", "g", "b", "a", "hsvHue", "hsvSaturation", "hsvValue", "hslHue", "hslSaturation", "hslLightness"].iter().enumerate() { let get = q::JS_NewCFunctionData(js::cx(), Some(col_get), 0, i as c_int, 0, std::ptr::null_mut()); let set = if i < 4 { q::JS_NewCFunctionData(js::cx(), Some(col_get), 1, 100 + i as c_int, 0, std::ptr::null_mut()) } else { js::UNDEF }; q::JS_DefinePropertyGetSet(js::cx(), p, at(k), get, set, fl); }
    js::set(p, "toString", q::JS_NewCFunctionData(js::cx(), Some(col_get), 0, 20, 0, std::ptr::null_mut())); js::set(p, "toJSON", q::JS_NewCFunctionData(js::cx(), Some(col_get), 0, 20, 0, std::ptr::null_mut())); q::JS_FreeValue(js::cx(), p);
    if let Ok(d) = std::fs::read_dir(&e().dir) { for f in d.flatten() { let n = f.file_name().to_string_lossy().into_owned(); let Some(k) = n.strip_suffix(".qml") else { continue }; if !k.starts_with(|c: char| c.is_ascii_uppercase()) { continue } let t = std::fs::read_to_string(f.path()).unwrap_or_default(); if !t.lines().take(30).any(|l| l.trim() == "pragma Singleton") { continue } let mut d = [js::text(k)]; let get = q::JS_NewCFunctionData(js::cx(), Some(getter), 0, 0, 1, d.as_mut_ptr()); q::JS_FreeValue(js::cx(), d[0]); q::JS_DefinePropertyGetSet(js::cx(), g.0, at(k), get, js::UNDEF, fl); } }
} }
/// what an object is asked for that is no property of its type
pub fn odd(i: Id, n: &str) -> Option<JSValue> {
    match (ob(i).ty, n) { (T::Transition, "ViewTransition") => { let o = js::obj(); js::set(o, "index", js::to(&V::F(crate::view::NTH.with(|c| c.get()) as f64))); return Some(o) } (T::Item, "anchors") => return None, (_, "ListView" | "GridView" | "Window" | "QsWindow") => return Some(crate::view::attached(i, n)), _ => {} }
    let edge = match n { "left" => 1, "horizontalCenter" => 2, "right" => 3, "top" => 4, "verticalCenter" => 5, "bottom" => 6, "baseline" => 7, _ => 0 }; if edge > 0 && crate::types::visual(ob(i).ty) { return Some(js::to(&V::A(i, edge))) }
    if let Some(p) = n.strip_suffix("Changed") { let a = at(p); if cell(i, a).is_some() { unsafe extern "C" fn f(_: *mut js::JSContext, _: JSValue, _: c_int, _: *mut JSValue, _: c_int, d: *mut JSValue) -> JSValue { eng::shout(q::JS_VALUE_GET_INT(*d) as Id, q::JS_VALUE_GET_INT(*d.add(1)) as u32); js::UNDEF } unsafe { let mut d = [js::int(i as i32), js::int(a as i32)]; return Some(q::JS_NewCFunctionData(js::cx(), Some(f), 0, 0, 2, d.as_mut_ptr())) } } } None
}

// ---------- what the desktop is like: its screens, the window in front, the screen you are on ----------
thread_local! { static WORLD: RefCell<std::collections::HashMap<&'static str, Id>> = RefCell::new(Default::default()); }
fn thing(k: &'static str, v: &[(&str, V)]) -> Id { let c = ob(e().root.max(1)).ctx.clone(); let p = eng::alloc(T::Data, &c, 0, k); ob(p).done = true; for (n, v) in v { eng::say_prop(p, at(n), v.clone()) } WORLD.with(|w| w.borrow_mut().insert(k, p)); p }
pub fn tell(k: &'static str, n: &str, v: V) { let Some(p) = WORLD.with(|w| w.borrow().get(k).copied()) else { return }; if let Some(c) = cell(p, at(n)) { set_raw(p, c, v); eng::flush_soon() } }
/// Quickshell.screens: bindings on it follow
pub fn world() {
    let g = js::eval("globalThis", "").unwrap(); let q = thing("quick", &[("screens", V::J(Jv(js::array(vec![]))))]); js::set(g.0, "__quick", eng::wrap(q)); let _ = js::eval("Object.defineProperty(Quickshell, 'screens', { get() { return __quick.screens }, set(v) { __quick.screens = v } }); Quickshell.__is = __quick", "");
}
/// Connections to Quickshell itself
pub fn is_quick(v: &V) -> Id { if let V::J(j) = v { if unsafe { q::JS_IsObject(j.0) } { return js::from(js::gets(j.0, "__is").0).o() } } 0 }
/// (icons are looked up by the shell's own script, iconfile.sh)
pub fn icon(n: &str) -> String { if n.starts_with('/') { n.to_string() } else { format!("icon:{n}") } }
#[allow(unused)] fn _n(i: Id) { let _ = matches!(ob(i).n, Nat::None); let _ = A(); }
