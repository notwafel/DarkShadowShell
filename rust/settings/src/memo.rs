//! What an item (with everything in it) put on the list the last time, kept as long as nothing it was worked out from changed. A frame
//! then only works out what moves; the rest is laid on the list as it was, also when all of it was moved by whole pixels (a page that
//! scrolls). RICE_RS_CHECK=1 works everything out as well and says where the two are not the same.
use crate::{eng::{self, alive, e, ob, pr, refresh, DIRTY, MAYBE}, gfx::{Canvas, Item, St}, js::Id, types::Nat};
use std::{cell::{Cell, RefCell}, rc::Rc};

pub const NAMES: u16 = 0xffff; const KIDS: u16 = 0xfffe; const INK: u16 = 0xfffd; const EDIT: u16 = 0xfffc;
enum Part { Own(Vec<Item>), Sub(Rc<Memo>) }
pub struct Memo { st: St, sc: f32, size: (i32, i32), deps: Box<[(Id, u16, u32)]>, subs: Vec<Rc<Memo>>, parts: Vec<Part>, pics: Box<[u64]>, slid: u32, ok: Cell<u64>, /// nothing of it was left out because it lay outside of what can be seen; where all of it lies
    cut: bool, raw: [f32; 4], fixed: bool }
struct Rec { cv: usize, from: usize, subs: Vec<(usize, usize, Rc<Memo>, bool)>, pics: Vec<u64>, loose: bool, cut: bool, raw: [f32; 4] }
thread_local! { static RECS: RefCell<Vec<Rec>> = const { RefCell::new(vec![]) }; static SLID: Cell<u32> = const { Cell::new(0) }; static OFF: Cell<bool> = const { Cell::new(false) }; static CHECK: bool = std::env::var_os("RICE_RS_CHECK").is_some(); static WHY: bool = std::env::var_os("RICE_RS_WHY").is_some(); static NEVER: bool = std::env::var_os("RICE_RS_NOMEMO").is_some(); pub static COUNT: Cell<(u32, u32, u32)> = const { Cell::new((0, 0, 0)) }; }
const ALL: [f32; 4] = [f32::MIN, f32::MIN, f32::MAX, f32::MAX]; const NONE: [f32; 4] = [f32::MAX, f32::MAX, f32::MIN, f32::MIN];
fn join(a: [f32; 4], b: [f32; 4]) -> [f32; 4] { [a[0].min(b[0]), a[1].min(b[1]), a[2].max(b[2]), a[3].max(b[3])] }
fn top(f: impl FnOnce(&mut Rec)) { RECS.with(|r| if let Ok(mut r) = r.try_borrow_mut() { if let Some(r) = r.last_mut() { f(r) } }) }
/// what is drawn now is another thing in the next frame, whatever the properties say
pub fn says_why() -> bool { WHY.with(|w| *w) }
pub fn loose() { top(|r| r.loose = true) }
/// a row of a list goes somewhere by itself
pub fn slid() { SLID.with(|s| s.set(s.get().wrapping_add(1))) }
/// a picture that was worked out or used for it
pub fn pic(k: u64) { top(|r| if r.pics.len() < 400 { r.pics.push(k) }) }
/// something was not drawn because it lies outside (bb: where it is)
pub fn cut(bb: Option<[f32; 4]>) { top(|r| { r.cut = true; r.raw = join(r.raw, bb.unwrap_or(ALL)) }) }
/// it is drawn, and lies there
pub fn lies(bb: [f32; 4]) { top(|r| r.raw = join(r.raw, bb)) }
fn kids_sum(i: Id) -> u32 { ob(i).kids.iter().fold(ob(i).kids.len() as u32, |h, k| h.rotate_left(7) ^ k.wrapping_mul(0x9e37_79b1)) }
fn ink_sum(i: Id) -> u32 { if let Nat::Ink(k) = &ob(i).n { (k.n as u32) << 1 | k.want as u32 } else { 0 } }
fn dep(d: (Id, u16, u32)) { if let Some(t) = e().track.last_mut() { if t.on { t.deps.push(d) } } }
/// an item was looked at: what it has, and who is in it
pub fn looked(i: Id) { dep((i, NAMES, ob(i).names.len() as u32)); if !ob(i).kids.is_empty() || ob(i).ty != crate::types::T::Rectangle { dep((i, KIDS, kids_sum(i))) } }
fn edit_sum(i: Id) -> u32 { if let Nat::Edit(d) = &ob(i).n { (d.off.to_bits() as u64 ^ (d.off as f64).to_bits() >> 32) as u32 ^ (d.cur as u32) << 12 ^ (d.mark as u32) << 1 } else { 0 } }
pub fn edited(i: Id) { dep((i, EDIT, edit_sum(i))) }
pub fn inked(i: Id) { dep((i, INK, ink_sum(i))) }

fn holds(d: &(Id, u16, u32)) -> bool {
    if !alive(d.0) { return false } match d.1 { NAMES => ob(d.0).names.len() as u32 == d.2, KIDS => kids_sum(d.0) == d.2, INK => ink_sum(d.0) == d.2 && d.2 & 1 == 0, EDIT => edit_sum(d.0) == d.2,
        p => { if pr(d.0, p).fl & (DIRTY | MAYBE) != 0 { refresh(d.0, p); if !alive(d.0) { return false } } pr(d.0, p).ver == d.2 } }
}
/// (they are in the order of their objects: each object is looked up once)
fn hold_all(l: &[(Id, u16, u32)]) -> bool {
    let mut k = 0; while k < l.len() { let i = l[k].0; if !alive(i) { return false } let o: *const eng::Obj = ob(i); let o = unsafe { &*o }; let mut slow = false;
        while k < l.len() && l[k].0 == i { let d = &l[k]; if d.1 < EDIT { let Some(p) = o.props.get(d.1 as usize) else { return false }; if p.fl & (DIRTY | MAYBE) != 0 { slow = true; break } if p.ver != d.2 { return false } } else if !holds(d) { return false } k += 1 }
        // (working it out can change the object, or end it)
        if slow { if !holds(&l[k]) { return false } k += 1 } } true
}
impl Memo {
    fn valid(&self, slid: u32) -> bool { if self.ok.get() == e().stamp { return true } if self.slid != slid || !hold_all(&self.deps) || !self.subs.iter().all(|s| s.valid(slid)) { return false } self.ok.set(e().stamp); true }
    fn touch(&self) { for k in &self.pics { crate::draw::touch(*k) } for s in &self.subs { s.touch() } }
    fn lay(&self, cv: &mut Canvas, by: Option<(i32, i32)>, was: [i32; 4], now: [i32; 4]) { for p in &self.parts { match p { Part::Sub(s) => s.lay(cv, by, was, now), Part::Own(v) => match by { None => cv.items.extend(v.iter().cloned()), Some(d) => cv.items.extend(v.iter().filter_map(|i| i.moved(d, was, now))) } } } }
    fn movable(&self) -> bool { !self.fixed }
}
fn same(a: &St, b: &St) -> bool { a == b }
fn bits(c: [f32; 4]) -> [i32; 4] { c.map(|v| v.round() as i32) }
/// the whole pixels it has moved by, when that is all that happened
fn moved(m: &Memo, st: &St) -> Option<(i32, i32)> {
    let (a, b) = (&m.st.m, &st.m); if m.st.op != st.op || /* (the corners of something around it move on their own) */ m.st.band != st.band || a.sx != b.sx || a.sy != b.sy || a.kx != b.kx || a.ky != b.ky || !m.movable() { return None } let (dx, dy) = (b.tx - a.tx, b.ty - a.ty); if (dx - dx.round()).abs() > 0.004 || (dy - dy.round()).abs() > 0.004 || dx.abs() > 2e4 || dy.abs() > 2e4 { return None }
    // what was left out before may be seen now
    if m.cut { let r = [m.raw[0] + dx, m.raw[1] + dy, m.raw[2] + dx, m.raw[3] + dy]; let c = st.clip; let out = m.raw[0] > f32::MIN && (r[2] <= c[0] || r[0] >= c[2] || r[3] <= c[1] || r[1] >= c[3]); if !out || !m.empty() { return None } } Some((dx.round() as i32, dy.round() as i32))
}
impl Memo { fn empty(&self) -> bool { self.parts.iter().all(|p| match p { Part::Own(v) => v.is_empty(), Part::Sub(s) => s.empty() }) } }
fn told(m: &Rc<Memo>, cv: &Canvas, from: usize, by: (f32, f32)) { RECS.with(|r| if let Some(r) = r.borrow_mut().last_mut() { let here = r.cv == cv as *const _ as usize; if here { r.cut |= m.cut; let w = m.raw; r.raw = join(r.raw, if w[0] == f32::MIN || w[0] == f32::MAX { w } else { [w[0] + by.0, w[1] + by.1, w[2] + by.0, w[3] + by.1] }) } r.subs.push((from, cv.items.len(), m.clone(), here)) }) }

/// `go` puts the item on the list; or the list as it was does
pub fn item(i: Id, cv: &mut Canvas, sc: f32, go: impl Fn(&mut Canvas)) {
    if NEVER.with(|n| *n) || OFF.with(|o| o.get()) { return go(cv) } let slid = SLID.with(|s| s.get());
    // (the same item can be on the list and in a picture of its own too)
    if let Some(m) = ob(i).memo.iter().find(|m| m.sc == sc && m.size == (cv.pw, cv.ph)).cloned() { { let by = if same(&m.st, &cv.st) { Some(None) } else { moved(&m, &cv.st).map(Some) };
        if let Some(by) = by { if e().queue.is_empty() && m.valid(slid) && alive(i) {
            let from = cv.items.len(); if cv.st.clip != m.st.clip || by.is_some() { m.lay(cv, by.or(Some((0, 0))), bits(m.st.clip), bits(cv.st.clip)) } else { m.lay(cv, None, [0; 4], [0; 4]) } m.touch(); COUNT.with(|c| { let mut v = c.get(); v.0 += 1; c.set(v) });
            if CHECK.with(|c| *c) { check(i, cv, from, by, &go) }
            // (moved or cut another way: the one around it keeps what lies there now, not this)
            if by.is_none() { told(&m, cv, from, (0.0, 0.0)) } else { top(|r| { r.raw = ALL; r.cut = true }); hold(&m, cv) } return } } } }
    COUNT.with(|c| { let mut v = c.get(); v.1 += 1; c.set(v) }); let why = WHY.with(|w| *w).then(|| (std::time::Instant::now(), why(i, cv, sc, slid)));
    // (the old one goes first: its pictures are painted on then, not copied)
    ob(i).memo.retain(|m| m.sc != sc || m.size != (cv.pw, cv.ph)); let st = cv.st; let from = cv.items.len(); RECS.with(|r| r.borrow_mut().push(Rec { cv: cv as *const _ as usize, from, subs: vec![], pics: vec![], loose: false, cut: false, raw: NONE })); let en = e(); en.track.push(eng::Track { who: (0, 0), on: true, deps: vec![] }); let stamp = en.stamp;
    go(cv);
    if let Some((t, w)) = why { eprintln!("why: {:.2} ms {} {i} {w}", t.elapsed().as_secs_f64() * 1000.0, path(i)) }
    let t = e().track.pop().unwrap(); let r = RECS.with(|r| r.borrow_mut().pop().unwrap()); if !alive(i) { loose(); return } if r.loose { ob(i).memo.retain(|m| m.sc != sc || m.size != (cv.pw, cv.ph)); loose(); for d in t.deps { dep(d) } return }
    let mut deps = t.deps; deps.sort_unstable_by_key(|d| (d.0, d.1)); deps.dedup_by_key(|d| (d.0, d.1)); let mut pics = r.pics; pics.sort_unstable(); pics.dedup(); let mut parts = vec![]; let mut subs = vec![]; let mut at = r.from; let mut fixed = false; let own = |a: usize, b: usize, parts: &mut Vec<Part>, fixed: &mut bool| if b > a { let v: Vec<Item> = cv.items[a..b].to_vec(); *fixed |= v.iter().any(|i| !i.movable()); parts.push(Part::Own(v)) };
    for (a, b, m, here) in r.subs { if here { own(at, a, &mut parts, &mut fixed); fixed |= m.fixed; parts.push(Part::Sub(m.clone())); at = b } subs.push(m) } own(at, cv.items.len(), &mut parts, &mut fixed);
    let m = Rc::new(Memo { st, sc, size: (cv.pw, cv.ph), deps: deps.into(), subs, parts, pics: pics.into(), slid, ok: Cell::new(stamp), cut: r.cut, raw: r.raw, fixed }); told(&m, cv, from, (0.0, 0.0)); let l = &mut ob(i).memo; l.retain(|m| m.sc != sc || m.size != (cv.pw, cv.ph)); if l.len() > 2 { l.remove(0); } l.push(m)
}
/// the one around it still has to hear when something in it changes
fn hold(m: &Rc<Memo>, cv: &Canvas) { RECS.with(|r| if let Some(r) = r.borrow_mut().last_mut() { let n = cv.items.len(); r.subs.push((n, n, m.clone(), false)) }) }
fn check(i: Id, cv: &Canvas, from: usize, by: Option<(i32, i32)>, go: &impl Fn(&mut Canvas)) {
    let mut c = cv.like(); OFF.with(|o| o.set(true)); let t = std::mem::take(&mut e().track); let r = RECS.with(|r| std::mem::take(&mut *r.borrow_mut())); go(&mut c); RECS.with(|q| *q.borrow_mut() = r); e().track = t; OFF.with(|o| o.set(false));
    let a = &cv.items[from..]; let b = &c.items; COUNT.with(|c| { let mut v = c.get(); v.2 += 1; c.set(v) }); if let Some(k) = (0..a.len().max(b.len())).find(|k| match (a.get(*k), b.get(*k)) { (Some(a), Some(b)) => !a.alike(b), _ => true }) { eprintln!("memo: {} {} {} is not the same: {} and {} things, number {k}, moved {by:?}: {} | {}", path(i), i, ob(i).kids.len(), a.len(), b.len(), a.get(k).map(|a| a.says()).unwrap_or_default(), b.get(k).map(|a| a.says()).unwrap_or_default()) }
}
fn path(i: Id) -> String { (0..6).fold((vec![], i), |(mut v, j), _| { if j != 0 && alive(j) { v.push(ob(j).what.to_string()); (v, ob(j).up) } else { (v, 0) } }).0.join("<") }
/// (RICE_RS_WHY) what made it work the item out again
fn why(i: Id, cv: &Canvas, sc: f32, slid: u32) -> String {
    let Some(m) = ob(i).memo.iter().find(|m| m.sc == sc && m.size == (cv.pw, cv.ph)) else { return format!("not kept, {} others", ob(i).memo.len()) }; if !same(&m.st, &cv.st) && moved(m, &cv.st).is_none() { return format!("another place {:?} {:?} cut {}", m.st.m, cv.st.m, m.cut) } if m.slid != slid { return "slid".into() }
    if let Some(d) = m.deps.iter().find(|d| !holds(d)) { let n = match d.1 { NAMES => "(names)".to_string(), KIDS => "(kids)".into(), INK => "(ink)".into(), p => ob(d.0).names.get(p as usize).map(|n| crate::js::name(*n).to_string()).unwrap_or_default() }; return format!("{}.{n}", if alive(d.0) { ob(d.0).what.to_string() } else { "gone".into() }) } if let Some(s) = m.subs.iter().find(|s| !s.valid(slid)) { return format!("something in it ({} deps)", s.deps.len()) } "?".into()
}
