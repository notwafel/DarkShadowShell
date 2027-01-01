//! FolderListModel: what is in a folder. It is read by a thread of its own, and read again when something in the folder changes.
use crate::{eng::{self, alive, cell, emit, num, ob, peek, set_raw, yes}, io, js::{self, at, Id, JSValue, V}, types::{Nat, A}, view};
use std::{os::unix::fs::MetadataExt, time::UNIX_EPOCH};

#[derive(Clone, PartialEq, Debug)]
pub struct Row { pub name: String, pub path: String, pub dir: bool, pub size: f64, pub time: f64, read: f64, low: String }
#[derive(Default)]
pub struct Dir { pub rows: Vec<Row>, serial: u32, path: String, again: bool }
#[derive(Clone)]
struct Want { path: String, files: bool, dirs: bool, first: bool, hidden: bool, readable: bool, dots: bool, by: i32, rev: bool, names: Vec<String>, exact: bool }
fn me(i: Id) -> &'static mut Dir { if let Nat::Dir(d) = &mut ob(i).n { d } else { Box::leak(Default::default()) } }
pub const COLS: [&str; 10] = ["fileName", "filePath", "fileURL", "fileUrl", "fileBaseName", "fileSuffix", "fileSize", "fileModified", "fileAccessed", "fileIsDir"];
pub fn suffix(n: &str) -> &str { n.rsplit_once('.').map(|x| x.1).unwrap_or("") }
fn date(t: f64) -> V { V::J(js::eval(&format!("new Date({t})"), "").unwrap()) }
pub fn field(r: &Row, k: &str) -> V { match k { "fileName" => V::S(r.name.as_str().into()), "filePath" => V::S(r.path.as_str().into()), "fileURL" | "fileUrl" => V::S(url(&r.path).as_str().into()), "fileBaseName" => V::S(r.name.rsplit_once('.').map(|x| x.0).unwrap_or(&r.name).into()), "fileSuffix" => V::S(suffix(&r.name).into()), "fileSize" => V::F(r.size), "fileModified" => date(r.time), "fileAccessed" => date(r.read), "fileIsDir" => V::B(r.dir), _ => V::U } }
pub fn url(p: &str) -> String { let mut s = String::from("file://"); for b in p.bytes() { if b.is_ascii_alphanumeric() || b"/-_.~!$&'()*+,;=:@".contains(&b) { s.push(b as char) } else { s += &format!("%{b:02X}") } } s }
/// like a shell: * and ?
fn fits(p: &[char], s: &[char]) -> bool { match p.first() { None => s.is_empty(), Some('*') => (0..=s.len()).any(|k| fits(&p[1..], &s[k..])), Some('?') => !s.is_empty() && fits(&p[1..], &s[1..]), Some(c) => s.first() == Some(c) && fits(&p[1..], &s[1..]) } }
fn list(w: &Want) -> Vec<Row> {
    let mut v = vec![]; let Ok(d) = std::fs::read_dir(&w.path) else { return v }; let pats: Vec<Vec<char>> = w.names.iter().map(|n| if w.exact { n.chars().collect() } else { n.to_lowercase().chars().collect() }).collect(); let base = w.path.trim_end_matches('/');
    let ms = |t: std::io::Result<std::time::SystemTime>| t.ok().and_then(|t| t.duration_since(UNIX_EPOCH).ok()).map(|d| d.as_millis() as f64).unwrap_or(0.0);
    for f in d.flatten() { let name = f.file_name().to_string_lossy().into_owned(); if !w.hidden && name.starts_with('.') { continue } let path = format!("{base}/{name}"); let m = std::fs::metadata(f.path()).or_else(|_| f.metadata()); let (dir, size, time, read) = m.as_ref().map(|m| (m.is_dir(), m.size() as f64, ms(m.modified()), ms(m.accessed()))).unwrap_or((false, 0.0, 0.0, 0.0));
        if if dir { !w.dirs } else { !w.files } { continue } if m.is_err() { continue } if w.readable && std::fs::File::open(f.path()).is_err() { continue } let low = name.to_lowercase(); if !dir && !pats.is_empty() { let s: Vec<char> = if w.exact { name.chars().collect() } else { low.chars().collect() }; if !pats.iter().any(|p| fits(p, &s)) { continue } } v.push(Row { name, path, dir, size, time, read, low }) }
    // QDir's order: the newest first, the largest first, and the name when that does not decide it
    v.sort_by(|a, b| { if w.first && a.dir != b.dir { return b.dir.cmp(&a.dir) } let mut o = match w.by { 2 => b.time.total_cmp(&a.time), 3 => b.size.total_cmp(&a.size), 4 => suffix(&a.low).cmp(suffix(&b.low)), _ => std::cmp::Ordering::Equal }; if o.is_eq() { o = a.low.encode_utf16().cmp(b.low.encode_utf16()).then_with(|| a.name.cmp(&b.name)) } if w.rev { o.reverse() } else { o } }); let _ = w.dots; v
}
fn set(i: Id, a: &str, v: f64) { if let Some(c) = cell(i, at(a)) { set_raw(i, c, V::F(v)) } }
fn want(i: Id) -> Want { let n = |k: &str| num(i, at(k)); let y = |k: &str| yes(i, at(k)); let p = crate::img::file_of(&peek(i, at("folder")).s()); Want { path: p, files: y("showFiles"), dirs: y("showDirs"), first: y("showDirsFirst"), hidden: y("showHidden"), readable: y("showOnlyReadable"), dots: y("showDotAndDotDot"), by: n("sortField") as i32, rev: y("sortReversed"), names: io::parts(&peek(i, at("nameFilters"))), exact: y("caseSensitive") } }
/// one of its properties changed (or it is new): it is read from the start
pub fn changed(i: Id) { if !ob(i).done { return } let w = want(i); let d = me(i); if peek(i, at("folder")).s().is_empty() || w.path.is_empty() { d.serial += 1; d.path.clear(); io::watch_dir(i, ""); swap(i, vec![]); set(i, "status", 0.0); return } if d.path != w.path { io::watch_dir(i, &w.path) } d.path = w.path.clone(); set(i, "status", 2.0); ask(i, w, true) }
fn ask(i: Id, w: Want, all: bool) { let d = me(i); d.serial += 1; let n = d.serial; let _ = std::thread::Builder::new().stack_size(512 << 10).spawn(move || { let v = list(&w); io::tell(io::Ev::Call(Box::new(move || arrived(i, n, v, all)))) }); }
fn arrived(i: Id, n: u32, v: Vec<Row>, all: bool) { if !alive(i) || !matches!(&ob(i).n, Nat::Dir(d) if d.serial == n) { return } if all { swap(i, v) } else { update(i, v) } if alive(i) { set(i, "status", 1.0) } eng::flush_soon() }
/// something happened in the folder; a little later it is read again (a copy of many files says it many times)
pub fn touched(i: Id) { if !alive(i) { return } let d = me(i); if d.again || d.path.is_empty() { return } d.again = true; io::later_do(60.0, Box::new(move || if alive(i) { me(i).again = false; if !me(i).path.is_empty() && num(i, at("status")) as i32 == 1 { ask(i, want(i), false) } })) }
fn swap(i: Id, v: Vec<Row>) { let n = v.len(); let same = me(i).rows == v; me(i).rows = v; if !same || n == 0 { view::whole(i) } set(i, "count", n as f64); eng::flush_soon() }
/// only what is new, gone or different: the others stay as they are on the screen
fn update(i: Id, v: Vec<Row>) {
    if me(i).rows == v { return } let names: std::collections::HashSet<&str> = v.iter().map(|r| r.name.as_str()).collect(); let mut k = 0; while k < me(i).rows.len() { if names.contains(me(i).rows[k].name.as_str()) { k += 1 } else { me(i).rows.remove(k); set(i, "count", me(i).rows.len() as f64); view::rows(i, 1, k, 0); if !alive(i) { return } } }
    for (k, r) in v.iter().enumerate() { let old = me(i).rows.iter().skip(k).position(|x| x.name == r.name).map(|p| p + k); match old { Some(p) => { if p != k { let x = me(i).rows.remove(p); me(i).rows.insert(k, x); view::rows(i, 2, p, k) } if me(i).rows[k] != *r { me(i).rows[k] = r.clone(); view::fresh(i, k) } } None => { me(i).rows.insert(k, r.clone()); view::rows(i, 0, k, 0) } } if !alive(i) { return } }
    set(i, "count", me(i).rows.len() as f64); emit(i, at("dataChanged"), &[])
}
pub fn call(i: Id, n: &str, a: &[JSValue]) -> JSValue { let k = js::arg(a, 0).num(); match n { "get" => { let c = cell(i, A().count).unwrap(); eng::read(i, c); let r = if k >= 0.0 { me(i).rows.get(k as usize).cloned() } else { None }; let Some(r) = r else { return js::UNDEF }; if a.len() > 1 { js::to(&field(&r, &js::arg(a, 1).s())) } else { let o = js::obj(); for c in COLS { js::set(o, c, js::to(&field(&r, c))) } o } } "isFolder" => js::to(&V::B(me(i).rows.get(k as usize).is_some_and(|r| r.dir))), "indexOf" => { let p = crate::img::file_of(&js::arg(a, 0).s()); js::to(&V::F(me(i).rows.iter().position(|r| r.path == p).map(|v| v as f64).unwrap_or(-1.0))) } _ => js::UNDEF } }
#[cfg(test)]
mod tests { use super::*;
    #[test] fn names() { let c = |s: &str| s.chars().collect::<Vec<_>>(); assert!(fits(&c("*.jpg"), &c("a.b.jpg"))); assert!(!fits(&c("*.jpg"), &c("a.jpeg"))); assert!(fits(&c("?a*"), &c("ba"))); assert_eq!(url("/a b/ż#?.txt"), "file:///a%20b/%C5%BC%23%3F.txt") } }
