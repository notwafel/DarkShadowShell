//! Things that make other things: Repeater, Loader, the lists, and the models they read.
use crate::{anim, eng::{self, alive, alloc, cell, e, emit, num, ob, peek, pr, put, set_raw, spawn, yes}, js::{self, at, Atom, Id, Jv, JSValue, V}, types::{self, is, Nat, A, T}};
use std::{cell::RefCell, collections::HashMap};

#[derive(Default)]
pub struct Rep { pub items: Vec<Id>, content: Id, mark: Id, high: Vec<f64>, live: bool, fresh: Vec<Id> }
thread_local! { static VIEWS: RefCell<Vec<(Id, Id)>> = const { RefCell::new(vec![]) }; static LOADED: RefCell<HashMap<Id, (Id, String)>> = RefCell::new(HashMap::new()); static BOXES: RefCell<HashMap<Id, Id>> = RefCell::new(HashMap::new()); pub static NTH: std::cell::Cell<usize> = const { std::cell::Cell::new(0) }; }
fn rep(i: Id) -> &'static mut Rep { if let Nat::Rep(r) = &mut ob(i).n { r } else { panic!("no list") } }
pub fn content(i: Id) -> Id { if let Some(c) = BOXES.with(|b| b.borrow().get(&i).copied()) { return c } let c = alloc(T::Item, &ob(i).ctx.clone(), i, "contentItem"); ob(c).done = true; ob(i).kids.insert(0, c); BOXES.with(|b| b.borrow_mut().insert(i, c)); if is(ob(i).ty, T::ListView) { rep(i).content = c } c }
pub fn gone(i: Id) { VIEWS.with(|v| v.borrow_mut().retain(|x| x.0 != i)); LOADED.with(|l| l.borrow_mut().remove(&i)); BOXES.with(|l| l.borrow_mut().remove(&i)); crate::draw::gone(i) }

// ---------- models ----------
fn size(m: &V) -> usize { match m { V::F(n) => n.max(0.0) as usize, V::B(b) => *b as usize, V::S(s) => s.parse::<f64>().map(|v| v as usize).unwrap_or(!s.is_empty() as usize), V::J(j) if js::is_array(j.0) => js::len(j.0), V::O(o) if alive(*o) => if let Nat::Model(r) = &ob(*o).n { r.len() } else { 1 }, V::J(_) => 1, _ => 0 } }
/// what the delegate number k gets to know
fn data(i: Id, m: &V, k: usize) -> Id {
    let c = ob(i).ctx.clone(); let d = alloc(T::Data, &c, 0, "model"); ob(d).done = true; eng::say_prop(d, A().index, V::F(k as f64)); let val = match m { V::F(_) | V::B(_) | V::S(_) => V::F(k as f64), V::J(j) if js::is_array(j.0) => js::from(js::idx(j.0, k as u32).0), V::O(o) => { if let Nat::Model(r) = &ob(*o).n { let row = r[k]; for q in 0..ob(row).names.len() { let (a, v) = (ob(row).names[q], ob(row).props[q].val.clone()); eng::say_prop(d, a, v) } V::O(row) } else { V::O(*o) } } v => v.clone() };
    eng::say_prop(d, A().modelData, val); eng::say_prop(d, A().model, V::O(d)); d
}
fn model(i: Id) -> V { peek(i, A().model) }
pub fn rep_changed(i: Id, a: Atom) {
    if !ob(i).done { return } if a != 0 && a != A().model && a != A().delegate { if a == A().cur || a == A().highlight { show_mark(i) } if ob(i).ty != T::Repeater { eng::poke(i, at("@view")) } return }
    let m = model(i); if let V::O(o) = m { VIEWS.with(|v| { let mut v = v.borrow_mut(); v.retain(|x| x.0 != i); v.push((i, o)) }) }
    if ob(i).ty == T::Repeater { rebuild(i) } else { clear(i); let r = rep(i); r.items = vec![0; size(&m)]; r.high = vec![-1.0; r.items.len()]; let n = r.items.len(); set(i, A().count, n); if !r.live { r.live = true; let c = cell(i, at("@view")).unwrap(); pr(i, c).fl |= eng::LIVE; show_mark(i) } eng::poke(i, at("@view")) }
}
fn set(i: Id, a: Atom, n: usize) { let c = cell(i, a).unwrap(); set_raw(i, c, V::F(n as f64)) }
fn clear(i: Id) { let old = std::mem::take(&mut rep(i).items); for (k, o) in old.into_iter().enumerate() { if alive(o) { if ob(i).ty == T::Repeater && eng::heard(i, at("itemRemoved")) { let w = Jv(eng::wrap(o)); emit(i, at("itemRemoved"), &[js::to(&V::F(k as f64)), w.0]) } eng::kill(o) } } }
fn rebuild(i: Id) {
    clear(i); if !alive(i) { return } let m = model(i); let n = size(&m); let d = peek(i, A().delegate).o(); set(i, A().count, if d != 0 { n } else { 0 }); if d == 0 { return } for k in 0..n { insert(i, &m, k, d); if !alive(i) { return } }
}
fn insert(i: Id, m: &V, k: usize, d: Id) {
    let up = { let mut p = ob(i).up; while p != 0 && !types::visual(ob(p).ty) { p = ob(p).up } p }; let dt = data(i, m, k); let Some(o) = spawn(d, up, dt, |_| {}) else { return }; if !alive(i) { eng::kill(o); return }
    if up != 0 { let after = if k > 0 { rep(i).items.get(k - 1).copied().unwrap_or(i) } else { i }; let kids = &mut ob(up).kids; if let Some(p) = kids.iter().position(|x| *x == o) { kids.remove(p); } let p = kids.iter().position(|x| *x == after).map(|p| p + 1).unwrap_or(kids.len()); kids.insert(p, o); eng::poke(up, A().kids) }
    let it = &mut rep(i).items; it.insert(k.min(it.len()), o); if eng::heard(i, at("itemAdded")) { let w = Jv(eng::wrap(o)); emit(i, at("itemAdded"), &[js::to(&V::F(k as f64)), w.0]) }
}
fn set_index(o: Id, k: usize) { for d in ob(o).own.clone() { if ob(d).ty == T::Data { put(d, A().index, V::F(k as f64)); if ob(o).find(A().index).is_some() { put(o, A().index, V::F(k as f64)); } return } } }
/// a ListModel changed at one place
fn rows(m: Id, what: u8, k: usize, to: usize) {
    if let Nat::Model(r) = &ob(m).n { let n = r.len(); set(m, A().count, n) } let vs: Vec<Id> = VIEWS.with(|v| v.borrow().iter().filter(|x| x.1 == m).map(|x| x.0).collect());
    for i in vs { if !alive(i) { continue } let mv = V::O(m); match (ob(i).ty == T::Repeater, what) {
        (true, 0) => { let d = peek(i, A().delegate).o(); insert(i, &mv, k, d) } (true, 1) => { let o = rep(i).items.remove(k); eng::kill(o) } (true, _) => { let o = rep(i).items.remove(k); rep(i).items.insert(to, o) }
        (false, 0) => { let r = rep(i); r.items.insert(k, 0); r.high.insert(k, -1.0); r.fresh.push(k as Id) } (false, 1) => { let r = rep(i); r.high.remove(k); let o = r.items.remove(k); if alive(o) { let t = peek(i, at("remove")).o(); if t == 0 || !anim::transition(t, o, &[], anim::Then::Kill(o)) { eng::kill(o) } } } (false, _) => { let r = rep(i); let (o, h) = (r.items.remove(k), r.high.remove(k)); r.items.insert(to, o); r.high.insert(to, h) }
    } let its = rep(i).items.clone(); for (n, o) in its.iter().enumerate() { if alive(*o) { set_index(*o, n) } } let n = its.len(); set(i, A().count, n); if ob(i).ty != T::Repeater { eng::poke(i, at("@view")) } } eng::flush_soon()
}
fn row(m: Id, o: JSValue) -> Id { let c = ob(m).ctx.clone(); let r = alloc(T::Data, &c, m, "row"); ob(r).done = true; fill(r, o); r }
fn fill(r: Id, o: JSValue) { for (k, v) in pairs(o) { let a = at(&k); if ob(r).find(a).is_some() { put(r, a, v); } else { eng::say_prop(r, a, v) } } }
pub fn pairs(o: JSValue) -> Vec<(String, V)> { let Ok(k) = js::eval("(function(o){return o ? Object.keys(o) : []})", "").and_then(|f| js::call(f.0, js::UNDEF, &[o])) else { return vec![] }; (0..js::len(k.0)).map(|i| { let n = js::to_text(js::idx(k.0, i as u32).0); let v = js::from(js::gets(o, &n).0); (n, v) }).collect() }

// ---------- lists ----------
/// where everything in a list is, and which of it there is at all: only what is seen, and a little more
pub fn see(i: Id) -> V {
    let a = A(); let d = peek(i, a.delegate).o(); let r = rep(i); let n = r.items.len(); let box_ = content(i); let old = pr(i, cell(i, at("@view")).unwrap()).val.num(); let v = V::F(old + 1.0); if d == 0 { return v }
    let (h, w) = (num(i, a.height), num(i, a.width)); let grid = ob(i).ty == T::GridView; let side = !grid && num(i, a.orient) as i32 == 1; let at0 = num(i, if side { a.cx } else { a.cy }); let room = if side { w } else { h }; let sp = num(i, a.spacing); let m = model(i); let cache = num(i, at("cacheBuffer")).max(40.0); let _ = box_;
    let (ax, dim) = if side { (a.x, a.width) } else { (a.y, a.height) }; let disp = peek(i, at("displaced")).o(); let add = peek(i, at("add")).o(); let fresh = std::mem::take(&mut rep(i).fresh); let mut left = vec![];
    if grid { let (cw, ch) = (num(i, a.cellw).max(1.0), num(i, a.cellh).max(1.0)); let cols = ((w / cw + 1e-6).floor() as usize).max(1); let c = cell(i, a.ch).unwrap(); set_raw(i, c, V::F((n.div_ceil(cols)) as f64 * ch));
        for k in 0..n { let (x, y) = ((k % cols) as f64 * cw, (k / cols) as f64 * ch); let on = y + ch > at0 - cache && y < at0 + room + cache; let o = rep(i).items[k]; if on { let o = if alive(o) { o } else { eng::quiet(|| birth(i, &m, k, d)) }; if o != 0 { eng::quiet(|| { put(o, a.x, V::F(x)); put(o, a.y, V::F(y)); }) } } else if alive(o) { rep(i).items[k] = 0; left.push(o) } } }
    else { let known: Vec<f64> = rep(i).high.iter().copied().filter(|h| *h >= 0.0).collect(); let avg = if known.is_empty() { 50.0 } else { known.iter().sum::<f64>() / known.len() as f64 }; let mut y = 0.0; let mut k = 0; while k < rep(i).items.len() { let o = rep(i).items[k]; let mut hk = if alive(o) { num(o, dim) } else { let q = rep(i).high[k]; if q >= 0.0 { q } else { avg } }; let on = y + hk > at0 - cache && y < at0 + room.max(1.0) + cache;
            if on { let new = !alive(o); let o = if new { eng::quiet(|| birth(i, &m, k, d)) } else { o }; if o == 0 { k += 1; continue } if k >= rep(i).items.len() { break } hk = num(o, dim); rep(i).high[k] = hk; let goal = V::F(y); let cur = eng::quiet(|| num(o, ax));
                if new { eng::quiet(|| put(o, ax, goal)); if add != 0 && fresh.contains(&(k as Id)) { NTH.with(|c| c.set(k)); anim::transition(add, o, &[(ax, V::F(y))], anim::Then::No); } } else if cur != y { let to = GOALS.with(|g| g.borrow().get(&o).copied()); if to != Some(y) { if disp == 0 || !anim::transition(disp, o, &[(ax, goal.clone())], anim::Then::No) { eng::quiet(|| put(o, ax, goal)); } } } GOALS.with(|g| g.borrow_mut().insert(o, y)); }
            else if alive(o) { rep(i).items[k] = 0; left.push(o) } y += hk + sp; k += 1 }
        let c = cell(i, if side { a.cw } else { a.ch }).unwrap(); set_raw(i, c, V::F(if n > 0 { y - sp } else { 0.0 })) }
    for o in left { crate::io::soon(0.0, crate::io::Do::Kill(o)) } let c = cell(i, a.curItem).unwrap(); let cur = num(i, a.cur); let o = if cur >= 0.0 { rep(i).items.get(cur as usize).copied().unwrap_or(0) } else { 0 }; set_raw(i, c, if o != 0 { V::O(o) } else { V::N }); v
}
thread_local! { static GOALS: RefCell<HashMap<Id, f64>> = RefCell::new(HashMap::new()); }
fn birth(i: Id, m: &V, k: usize, d: Id) -> Id { let dt = data(i, m, k); let c = content(i); let Some(o) = spawn(d, c, dt, |_| {}) else { return 0 }; if !alive(i) { return 0 } if let Some(s) = rep(i).items.get_mut(k) { *s = o } o }
fn show_mark(i: Id) { let h = peek(i, A().highlight).o(); if h == 0 || rep(i).mark != 0 || !rep(i).live { return } let c = content(i); if let Some(o) = spawn(h, c, 0, |_| {}) { rep(i).mark = o; let k = &mut ob(c).kids; if let Some(p) = k.iter().position(|x| *x == o) { k.remove(p); k.insert(0, o) } } }
fn position(i: Id, k: usize, mode: i32) { let a = A(); let r = rep(i); if k >= r.items.len() { return } let sp = num(i, a.spacing); let known: Vec<f64> = r.high.iter().copied().filter(|h| *h >= 0.0).collect(); let avg = if known.is_empty() { 50.0 } else { known.iter().sum::<f64>() / known.len() as f64 }; let hk = |k: usize| { let h = r.high[k]; if h >= 0.0 { h } else { avg } }; let y: f64 = (0..k).map(|q| hk(q) + sp).sum(); let (h, now) = (num(i, a.height), num(i, a.cy)); let total = num(i, a.ch); let me = hk(k);
    let to = match mode { 0 => y, 1 => y - (h - me) / 2.0, 2 => y + me - h, _ => if y < now { y } else if y + me > now + h { y + me - h } else { now } }; put(i, a.cy, V::F(to.min(total - h).max(0.0))); }

// ---------- Loader ----------
pub fn loader(i: Id) {
    if !ob(i).done { return } let a = A(); let on = yes(i, a.active); let (c, s) = (peek(i, a.scomp).o(), peek(i, a.source).s().to_string()); let want = if !on { (0, String::new()) } else if alive(c) { (c, String::new()) } else { (0, s) }; let have = LOADED.with(|l| l.borrow().get(&i).cloned()).unwrap_or_default(); if have == want { return }
    LOADED.with(|l| l.borrow_mut().insert(i, want.clone())); let ic = cell(i, a.item).unwrap(); let st = cell(i, a.status).unwrap(); let old = pr(i, ic).val.o(); if old != 0 { set_raw(i, ic, V::N); set_raw(i, st, V::F(0.0)); eng::kill(old) } if !alive(i) || (want.0 == 0 && want.1.is_empty()) { eng::flush_soon(); return }
    let comp = if want.0 != 0 { want.0 } else { let p = path(&want.1); let cx = ob(i).ctx.clone(); match eng::file_comp(&p, Some(cx)) { Ok(c) => { ob(i).own.push(c); c } Err(m) => { eng::say(&m); set_raw(i, st, V::F(3.0)); return } } };
    let props = PROPS.with(|p| p.borrow_mut().remove(&i)); let o = spawn(comp, i, 0, |o| { if let Some(p) = props { for (k, v) in pairs(p.0) { put(o, at(&k), v); } } let c = cell(i, a.item).unwrap(); set_raw(i, c, V::O(o)); for k in [a.width, a.height] { if let Some(c) = ob(o).find(k) { pr(o, c).fl |= eng::DIRTY } } }); if !alive(i) { return } match o { Some(_) => { set_raw(i, st, V::F(1.0)); eng::flush_soon(); emit(i, at("loaded"), &[]) } None => set_raw(i, st, V::F(3.0)) }
}
thread_local! { static PROPS: RefCell<HashMap<Id, Jv>> = RefCell::new(HashMap::new()); }
pub fn path(s: &str) -> String { let s = s.strip_prefix("file://").unwrap_or(s); if s.starts_with('/') { s.to_string() } else { format!("{}/{s}", e().dir) } }

pub fn call(i: Id, n: &str, a: &[JSValue]) -> JSValue {
    let k = js::arg(a, 0).num() as i64;
    match (ob(i).ty, n) {
        (T::Repeater, "itemAt") => { let c = cell(i, A().count).unwrap(); eng::read(i, c); let o = if k >= 0 { rep(i).items.get(k as usize).copied().unwrap_or(0) } else { 0 }; return if o != 0 { eng::wrap(o) } else { rquickjs_sys::JS_NULL } }
        (T::ListView | T::GridView, "itemAtIndex") => { let o = rep(i).items.get(k.max(0) as usize).copied().unwrap_or(0); return if o != 0 { eng::wrap(o) } else { rquickjs_sys::JS_NULL } }
        (T::ListView | T::GridView, "itemAt" | "indexAt") => { let (x, y) = (js::arg(a, 0).num(), js::arg(a, 1).num()); let r = rep(i).items.iter().position(|o| alive(*o) && { let (ox, oy) = (num(*o, A().x), num(*o, A().y)); x >= ox && y >= oy && x < ox + num(*o, A().width) && y < oy + num(*o, A().height) }); return if n == "indexAt" { js::to(&V::F(r.map(|v| v as f64).unwrap_or(-1.0))) } else { r.map(|k| eng::wrap(rep(i).items[k])).unwrap_or(rquickjs_sys::JS_NULL) } }
        (T::ListView | T::GridView, "positionViewAtIndex") => { eng::flush(); if k >= 0 { position(i, k as usize, js::arg(a, 1).num() as i32) } } (T::ListView | T::GridView, "positionViewAtEnd") => { eng::flush(); let y = num(i, A().ch) - num(i, A().height); put(i, A().cy, V::F(y.max(0.0))); } (T::ListView | T::GridView, "positionViewAtBeginning") => { put(i, A().cy, V::F(0.0)); } (T::ListView | T::GridView, "forceLayout") => eng::flush(),
        (T::Loader, "setSource") => { let s = js::arg(a, 0); if let Some(p) = a.get(1) { PROPS.with(|x| x.borrow_mut().insert(i, unsafe { Jv(rquickjs_sys::JS_DupValue(js::cx(), *p)) })); } put(i, A().source, s); }
        (T::Component, "createObject") => { let p = js::arg(a, 0).o(); let pr_ = a.get(1).copied(); let o = spawn(i, p, 0, |o| if let Some(p) = pr_ { for (k, v) in pairs(p) { put(o, at(&k), v); } }); return o.map(eng::wrap).unwrap_or(rquickjs_sys::JS_NULL) } (T::Component, "errorString") => return js::text(""),
        (T::ListModel, _) => { let nat = |f: &mut dyn FnMut(&mut Vec<Id>)| if let Nat::Model(r) = &mut ob(i).n { f(r) }; let mut len = 0; nat(&mut |r| len = r.len()); let at_ = k.clamp(0, len as i64) as usize;
            match n { "append" => { let l: Vec<JSValue> = if a.first().is_some_and(|o| js::is_array(*o)) { (0..js::len(a[0])).map(|q| js::idx(a[0], q as u32).keep()).collect() } else { a.first().map(|o| unsafe { rquickjs_sys::JS_DupValue(js::cx(), *o) }).into_iter().collect() }; for o in l { let o = Jv(o); let r = row(i, o.0); nat(&mut |v| v.push(r)); let mut n = 0; nat(&mut |v| n = v.len()); rows(i, 0, n - 1, 0) } }
                "insert" => { if let Some(o) = a.get(1) { let r = row(i, *o); nat(&mut |v| v.insert(at_, r)); rows(i, 0, at_, 0) } } "remove" => { let c = if a.len() > 1 { js::arg(a, 1).num() as usize } else { 1 }; for _ in 0..c { let mut r = 0; nat(&mut |v| if at_ < v.len() { r = v.remove(at_) }); if r != 0 { rows(i, 1, at_, 0); eng::kill(r) } } }
                "move" => { let to = js::arg(a, 1).num() as usize; if at_ < len && to < len { nat(&mut |v| { let r = v.remove(at_); v.insert(to, r) }); rows(i, 2, at_, to) } } "clear" => { while len > 0 { let mut r = 0; nat(&mut |v| r = v.pop().unwrap()); len -= 1; rows(i, 1, len, 0); eng::kill(r) } }
                "get" => { let mut r = 0; nat(&mut |v| r = v.get(k.max(0) as usize).copied().unwrap_or(0)); return if r != 0 && k >= 0 { eng::wrap(r) } else { js::UNDEF } } "set" => { let mut r = 0; nat(&mut |v| r = v.get(at_).copied().unwrap_or(0)); if r != 0 { if let Some(o) = a.get(1) { fill(r, *o); tell(i, at_, r) } } } "setProperty" => { let mut r = 0; nat(&mut |v| r = v.get(at_).copied().unwrap_or(0)); if r != 0 { put(r, at(&js::arg(a, 1).s()), js::arg(a, 2)); tell(i, at_, r) } } _ => {} } }
        (T::Flickable, "returnToBounds") => {} _ => {}
    } js::UNDEF
}
fn tell(m: Id, k: usize, r: Id) { let vs: Vec<Id> = VIEWS.with(|v| v.borrow().iter().filter(|x| x.1 == m).map(|x| x.0).collect()); for i in vs { let o = rep(i).items.get(k).copied().unwrap_or(0); if alive(o) { for d in ob(o).own.clone() { if ob(d).ty == T::Data { for q in 0..ob(r).names.len() { let (a, v) = (ob(r).names[q], ob(r).props[q].val.clone()); put(d, a, v.clone()); if ob(o).find(a).is_some() { put(o, a, v); } } } } } } }
