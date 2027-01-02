//! The mouse, the wheel, the keyboard: who gets what, like Qt gives it out.
use crate::{draw, eng::{self, alive, cell, emit, heard, num, ob, peek, pr, put, set_raw, yes}, gfx::map, js::{self, at, Atom, Id, Jv, JSValue, V}, layout, types::{is, visual, Nat, A, T}};
use std::{cell::RefCell, rc::Rc};

#[derive(Default, Clone)]
pub struct Edit { pub cur: usize, pub mark: usize, pub off: f64, old: String }
/// something of ours that is dragged into the world: what it says, where it is held and its picture
pub struct Ext { pub data: Vec<(String, String)>, pub hot: (f64, f64), pub pic: String, pub acts: i32, pub want: i32, item: Id, area: Id }
/// something that is dragged over us (ours or from another program)
#[derive(Clone, Default)]
pub struct Drop_ { pub types: Vec<String>, pub uris: Option<String>, pub text: Option<String>, pub acts: i32 }
#[derive(Default)]
struct In { x: f64, y: f64, inside: bool, hov: Vec<Id>, over: Vec<Id>, grab: Id, btn: i32, btns: i32, down: (f64, f64), moved: bool, drag0: (f64, f64), dragging: bool, taps: Vec<(Id, f64, f64)>, points: Vec<Id>, flick: Vec<Id>, pan: Id, pan0: (f64, f64), speed: (f64, f64), last: (f64, f64, f64), throws: Vec<(Id, f64, f64, f64)>, foc: Vec<Id>, mods: i32, cursor: i32, select: Id, text: (Id, usize, usize), undo: (Id, Vec<(String, usize)>, bool), blink: f64, click: (Id, f64, f64, f64, i32), twice: bool, ext: Option<Ext>, want: bool }
thread_local! { static IN: RefCell<In> = RefCell::new(Default::default()); }
fn st<R>(f: impl FnOnce(&mut In) -> R) -> R { IN.with(|i| f(&mut i.borrow_mut())) }
pub fn set_mods(m: i32) { st(|s| s.mods = m) }
pub fn cursor() -> i32 { st(|s| s.cursor) }
/// a Flickable that fingers hold or that was thrown
pub fn held(f: Id) -> bool { st(|s| s.pan == f || s.throws.iter().any(|t| t.0 == f)) }
pub fn busy() -> bool { st(|s| !s.throws.is_empty()) || crate::view::gliding() }
fn raw(i: Id, a: Atom, v: V) { if let Some(c) = cell(i, a) { set_raw(i, c, v) } }

// ---------- who is there ----------
fn local(i: Id, x: f64, y: f64) -> Option<(f64, f64)> { let mut v = vec![]; let mut q = i; while q != 0 && alive(q) && visual(ob(q).ty) && !is(ob(q).ty, T::Window) { v.push(q); q = ob(q).up } let mut p = (x as f32, y as f32); for q in v.into_iter().rev() { p = draw::into(q, p.0, p.1)? } Some((p.0 as f64, p.1 as f64)) }
fn inside(i: Id, x: f64, y: f64) -> bool { let (w, h) = (num(i, A().width), num(i, A().height)); x >= 0.0 && y >= 0.0 && x < w && y < h }
/// everything under a point, the uppermost first
fn under(root: Id, x: f64, y: f64) -> Vec<(Id, f64, f64)> {
    fn go(i: Id, px: f64, py: f64, out: &mut Vec<(Id, f64, f64)>) {
        if !yes(i, A().shown) || !yes(i, A().able) { return } let Some(p) = draw::into(i, px as f32, py as f32) else { return }; let (x, y) = (p.0 as f64, p.1 as f64); let own = inside(i, x, y); if yes(i, A().clip) && !own { return }
        let mut k: Vec<Id> = ob(i).kids.clone(); k.sort_by(|a, b| num(*a, A().z).total_cmp(&num(*b, A().z))); for c in k.iter().rev().filter(|c| num(**c, A().z) >= 0.0) { go(*c, x, y, out) } if own { out.push((i, x, y)) } for c in k.iter().rev().filter(|c| num(**c, A().z) < 0.0) { go(*c, x, y, out) }
    } let mut o = vec![]; eng::quiet(|| go(root, x, y, &mut o)); o
}
fn handlers(i: Id) -> Vec<Id> { ob(i).own.iter().copied().filter(|h| alive(*h) && is(ob(*h).ty, T::HoverHandler) && yes(*h, A().enabled)).collect() }
fn point(x: f64, y: f64) -> JSValue { let o = js::obj(); js::set(o, "x", js::to(&V::F(x))); js::set(o, "y", js::to(&V::F(y))); o }
fn mouse(x: f64, y: f64, b: i32) -> Jv { let o = point(x, y); let (bs, m) = st(|s| (s.btns, s.mods)); for (k, v) in [("button", V::F(b as f64)), ("buttons", V::F(bs as f64)), ("modifiers", V::F(m as f64)), ("accepted", V::B(true)), ("wasHeld", V::B(false)), ("isClick", V::B(true))] { js::set(o, k, js::to(&v)) } Jv(o) }
fn took(o: &Jv) -> bool { js::from(js::gets(o.0, "accepted").0).b() }

// ---------- the mouse ----------
pub fn moved(root: Id, x: f64, y: f64, t: f64) {
    st(|s| { s.x = x; s.y = y; s.inside = true }); let (grab, btns) = st(|s| (s.grab, s.btns)); if btns != 0 { return dragged(x, y, t) } let _ = grab; hover(root)
}
pub fn left() { st(|s| s.inside = false); let v = st(|s| std::mem::take(&mut s.hov)); let grab = st(|s| s.grab); for i in v { if i == grab { continue } if alive(i) { out(i) } } st(|s| s.cursor = 0) }
fn out(i: Id) { if ob(i).ty == T::MouseArea { raw(i, A().contains, V::B(false)); eng::flush_soon(); emit(i, at("exited"), &[]) } else { raw(i, A().hovered, V::B(false)); eng::flush_soon(); if alive(i) { emit(i, at("hoveredChanged"), &[]) } } }
/// things moved under a mouse that stands still
pub fn again(root: Id) { if st(|s| s.inside && s.btns == 0) { hover(root) } }
fn hover(root: Id) {
    let (x, y) = st(|s| (s.x, s.y)); let l = under(root, x, y); let mut now: Vec<(Id, f64, f64)> = vec![]; let mut cur = -1;
    // (a MouseArea takes the hover from everything behind it, but not from the handlers of the items it is in)
    let mut stop = 0; let inside = |mut c: Id, i: Id| { while c != 0 && alive(c) { if c == i { return true } c = ob(c).up } false };
    for (i, lx, ly) in &l { if stop != 0 && !inside(stop, *i) { continue } for h in handlers(*i) { if ob(h).ty == T::HoverHandler { now.push((h, *lx, *ly)); if cur < 0 { let c = num(h, A().cursor) as i32; if c >= 0 { cur = c } } } }
        if ob(*i).ty == T::MouseArea && stop == 0 { if cur < 0 { if let Some(c) = ob(*i).find(A().cursor) { cur = eng::quiet(|| eng::read(*i, c)).num() as i32 } } if yes(*i, A().hover) { now.push((*i, *lx, *ly)); if cur < 0 { cur = 0 } stop = *i } } }
    st(|s| s.cursor = cur.max(0)); let old = st(|s| std::mem::replace(&mut s.hov, now.iter().map(|n| n.0).collect())); for i in &old { if alive(*i) && !now.iter().any(|n| n.0 == *i) { out(*i) } }
    for (i, lx, ly) in now { if !alive(i) { continue } let new = !old.contains(&i); if ob(i).ty == T::MouseArea { let ch = num(i, A().mouseX) != lx || num(i, A().mouseY) != ly; raw(i, A().mouseX, V::F(lx)); raw(i, A().mouseY, V::F(ly)); if new { raw(i, A().contains, V::B(true)); eng::flush_soon(); emit(i, at("entered"), &[]) } if (ch || new) && alive(i) { eng::flush_soon(); let m = mouse(lx, ly, 0); emit(i, at("positionChanged"), &[m.0]) } }
        else { let p = Jv(point(lx, ly)); raw(i, at("point.position"), V::J(p)); if new { raw(i, A().hovered, V::B(true)) } eng::flush_soon(); if alive(i) && heard(i, at("pointChanged")) { emit(i, at("pointChanged"), &[]) } } }
}
pub fn pressed(root: Id, b: i32, x: f64, y: f64, t: f64) {
    st(|s| { s.x = x; s.y = y; s.btns |= b; s.inside = true }); if st(|s| s.grab != 0 || s.pan != 0) { return } let l = under(root, x, y); st(|s| { s.btn = b; s.down = (x, y); s.moved = false; s.dragging = false; s.taps.clear(); s.points.clear(); s.flick.clear(); s.last = (x, y, t); s.speed = (0.0, 0.0); s.throws.clear() }); let mut got = false;
    for (i, lx, ly) in l { if !alive(i) { continue }
        for h in handlers(i) { let bs = num(h, A().buttons) as i32; match ob(h).ty { T::TapHandler if bs & b != 0 => { st(|s| s.taps.push((h, x, y))); raw(h, A().pressed, V::B(true)) } T::PointHandler if bs & b != 0 => { st(|s| s.points.push(h)); let p = Jv(point(lx, ly)); raw(h, at("point.position"), V::J(p)); raw(h, A().active, V::B(true)); eng::flush_soon() } _ => {} } }
        if got { if is(ob(i).ty, T::Flickable) { st(|s| s.flick.push(i)) } continue }
        match ob(i).ty { T::MouseArea if num(i, A().buttons) as i32 & b != 0 => { raw(i, A().mouseX, V::F(lx)); raw(i, A().mouseY, V::F(ly)); raw(i, A().pressed, V::B(true)); raw(i, A().cpress, V::B(true)); raw(i, A().contains, V::B(true)); raw(i, at("pressedButtons"), V::F(b as f64)); eng::flush_soon(); let m = mouse(lx, ly, b); emit(i, at("pressed"), &[m.0]); if !alive(i) { return } let two = took(&m) && heard(i, at("doubleClicked")) && { let c = st(|s| s.click); c.0 == i && c.4 == b && t - c.3 < 0.4 && (x - c.1).abs() + (y - c.2).abs() <= 10.0 }; st(|s| { s.twice = two; s.click = if two { (0, 0.0, 0.0, 0.0, 0) } else { (i, x, y, t, b) } }); if two { let m = mouse(lx, ly, b); emit(i, at("doubleClicked"), &[m.0]); if !alive(i) { return } } if !took(&m) { raw(i, A().pressed, V::B(false)); raw(i, A().cpress, V::B(false)); if !yes(i, A().hover) { raw(i, A().contains, V::B(false)) } eng::flush_soon(); continue }
                let tg = peek(i, A().dtarget).o(); if alive(tg) { let p = (num(tg, A().x), num(tg, A().y)); st(|s| s.drag0 = p) } st(|s| s.grab = i); got = true }
            T::TextEdit if b == 1 && yes(i, at("selectByMouse")) => { focus(i); let k = text_at(i, lx, ly); let c = st(|s| s.click); if st(|s| s.mods) & 0x02000000 != 0 && yes(i, A().activeFocus) { let a = at_text(i).0; choose(i, a, k) } else if c.0 == i && t - c.3 < 0.4 { let v = chars(i); let w = |c: char| c.is_alphanumeric() || c == '_'; let (mut p, mut q) = (k.min(v.len()), k.min(v.len())); while p > 0 && w(v[p - 1]) { p -= 1 } while q < v.len() && w(v[q]) { q += 1 } choose(i, p, q) } else { choose(i, k, k) } st(|s| { s.click = (i, x, y, t, b); s.select = i }); got = true }
            T::TextInput if b == 1 => { focus(i); let k = letter(i, lx); set_cur(i, k, st(|s| s.mods) & 0x02000000 != 0); st(|s| s.select = i); got = true }
            t if is(t, T::Flickable) => { st(|s| s.flick.push(i)); } _ => {} } } eng::flush_soon()
}
fn dragged(x: f64, y: f64, t: f64) {
    let (d, last, grab, pan, sel) = st(|s| { let l = s.last; if t > l.2 { let dt = (t - l.2).max(0.004); s.speed = (s.speed.0 * 0.5 + (x - l.0) / dt * 0.5, s.speed.1 * 0.5 + (y - l.1) / dt * 0.5) } s.last = (x, y, t); (s.down, l, s.grab, s.pan, s.select) }); let far = (x - d.0).abs().max((y - d.1).abs()); let _ = last;
    if sel != 0 && alive(sel) && ob(sel).ty == T::TextEdit { if let Some((lx, ly)) = local(sel, x, y) { let k = text_at(sel, lx, ly); let a = st(|s| s.text.1); choose(sel, a, k) } return }
    if sel != 0 && alive(sel) { if let Some((lx, _)) = local(sel, x, y) { let k = letter(sel, lx); set_cur(sel, k, true) } return }
    for h in st(|s| s.points.clone()) { if alive(h) { if let Some((lx, ly)) = local(ob(h).up, x, y) { let p = Jv(point(lx, ly)); raw(h, at("point.position"), V::J(p)); eng::flush_soon() } } }
    if far > 10.0 { for (h, ..) in st(|s| std::mem::take(&mut s.taps)) { if alive(h) { raw(h, A().pressed, V::B(false)) } } }
    if pan != 0 { if alive(pan) { let p0 = st(|s| s.pan0); let a = A(); let (dx, dy) = (x - d.0, y - d.1); for (c, p, up, on) in [(a.cy, p0.1 - dy, true, dy != 0.0), (a.cx, p0.0 - dx, false, dx != 0.0)] { let (lo, hi) = crate::view::lim(pan, up); if on && hi - lo > 0.5 { put(pan, c, V::F(p.clamp(lo, hi))); } } } return }
    let steal = grab == 0 || !alive(grab) || !yes(grab, A().steal) && !alive(peek(grab, A().dtarget).o());
    if far > 10.0 && steal { let fl = st(|s| s.flick.clone()); for f in fl { if !alive(f) || !yes(f, A().inter) { continue } let a = A(); let up = (y - d.1).abs() > (x - d.0).abs(); let (lo, hi) = crate::view::lim(f, up); if hi - lo > 0.5 { if grab != 0 { cancel(grab) } let p = (num(f, a.cx), num(f, a.cy)); st(|s| { s.grab = 0; s.pan = f; s.pan0 = p; s.down = (x, y) }); raw(f, a.dragging, V::B(true)); raw(f, a.moving, V::B(true)); eng::flush_soon(); return } } }
    if grab == 0 || !alive(grab) { return } let Some((lx, ly)) = local(grab, x, y) else { return }; let i = grab; let in_ = inside(i, lx, ly); raw(i, A().mouseX, V::F(lx)); raw(i, A().mouseY, V::F(ly)); let was = yes(i, A().contains); raw(i, A().contains, V::B(in_)); raw(i, A().cpress, V::B(in_)); eng::flush_soon(); if was != in_ && alive(i) { emit(i, at(if in_ { "entered" } else { "exited" }), &[]) } if !alive(i) { return }
    let tg = peek(i, A().dtarget).o(); if alive(tg) { let th = num(i, A().dthres); let go = st(|s| s.dragging) || far >= th; if go { if !st(|s| std::mem::replace(&mut s.dragging, true)) { raw(i, A().dactive, V::B(true)); eng::flush(); if alive(tg) && num(tg, at("Drag.dragType")) as i32 == 1 && yes(tg, at("Drag.active")) { return leave(i, tg) } } if !alive(tg) || st(|s| s.ext.is_some()) { return } let up = ob(tg).up; if let (Some(a), Some(b)) = (local(up, d.0, d.1), local(up, x, y)) { let p = st(|s| s.drag0); let ax = num(i, at("drag.axis")) as i32; let g = |k: &str| num(i, at(k)); if ax & 1 != 0 { put(tg, A().x, V::F((p.0 + b.0 - a.0).clamp(g("drag.minimumX"), g("drag.maximumX")))); } if ax & 2 != 0 { put(tg, A().y, V::F((p.1 + b.1 - a.1).clamp(g("drag.minimumY"), g("drag.maximumY")))); } drops(tg, false) } } }
    if alive(i) { let m = mouse(lx, ly, st(|s| s.btn)); emit(i, at("positionChanged"), &[m.0]) }
}
/// Drag.Automatic: the compositor carries it from here on
fn leave(area: Id, tg: Id) {
    let mut data = vec![]; if let V::J(j) = peek(tg, at("Drag.mimeData")) { for (k, v) in crate::view::pairs(j.0) { data.push((k, v.s().to_string())) } } let hot = if let V::J(j) = peek(tg, at("Drag.hotSpot")) { (js::from(js::gets(j.0, "x").0).num(), js::from(js::gets(j.0, "y").0).num()) } else { (num(tg, at("Drag.hotSpot.x")), num(tg, at("Drag.hotSpot.y"))) };
    let e = Ext { data, hot, pic: peek(tg, at("Drag.imageSource")).s().to_string(), acts: num(tg, at("Drag.supportedActions")) as i32, want: num(tg, at("Drag.proposedAction")) as i32, item: tg, area }; st(|s| { s.ext = Some(e); s.want = true }); emit(tg, at("Drag.dragStarted"), &[])
}
/// for the window: a drag has to be started now
pub fn starting() -> bool { st(|s| std::mem::take(&mut s.want)) }
pub fn ext<R>(f: impl FnOnce(Option<&Ext>) -> R) -> R { st(|s| f(s.ext.as_ref())) }
/// it was let go somewhere (or nowhere: 0)
pub fn drag_done(action: i32) { let Some(x) = st(|s| { s.btns = 0; s.grab = 0; s.dragging = false; s.ext.take() }) else { return }; if alive(x.area) { cancel(x.area) } if alive(x.item) { emit(x.item, at("Drag.dragFinished"), &[js::to(&V::F(action as f64))]) } eng::flush_soon() }
/// what happens with it where it is now: like Qt, Ctrl copies, Shift moves
fn action_of(acts: i32) -> i32 { let m = st(|s| s.mods); let (c, s_) = (m & 0x04000000 != 0, m & 0x02000000 != 0); let mut d = ext(|e| e.map(|e| if e.want != 0 { e.want } else { 1 }).unwrap_or(1)); if c && s_ { d = 4 } else if c { d = 1 } else if s_ { d = 2 } if acts & d == 0 { d = if acts & 1 != 0 { 1 } else if acts & 2 != 0 { 2 } else { acts & 4 } } d }
fn event(x: f64, y: f64, d: &Drop_) -> Jv { let o = point(x, y); let a = action_of(d.acts); let uris: Vec<String> = d.uris.as_deref().unwrap_or("").lines().map(|l| l.trim_end_matches('\r')).filter(|l| !l.is_empty() && !l.starts_with('#')).map(String::from).collect(); let has = d.types.iter().any(|t| t == "text/uri-list"); let src = ext(|e| e.map(|e| e.item).unwrap_or(0));
    js::set(o, "source", eng::wrap(src)); for (k, v) in [("accepted", V::B(true)), ("hasUrls", V::B(has)), ("hasText", V::B(has || d.types.iter().any(|t| t.starts_with("text/plain")))), ("text", V::S(d.text.clone().unwrap_or_else(|| uris.join("\n")).as_str().into())), ("action", V::F(a as f64)), ("proposedAction", V::F(a as f64)), ("supportedActions", V::F(d.acts as f64))] { js::set(o, k, js::to(&v)) } js::set(o, "urls", js::array(uris.iter().map(|u| js::text(u)).collect())); js::set(o, "formats", js::array(d.types.iter().map(|u| js::text(u)).collect()));
    if let Ok(f) = js::eval("(function(o){o.keys=o.formats;o.accept=function(a){if(a!==undefined)o.action=a;o.accepted=true};o.acceptProposedAction=function(){o.action=o.proposedAction;o.accepted=true};o.getDataAsString=function(t){return o.text}})", "") { let _ = js::call(f.0, js::UNDEF, &[o]); } Jv(o) }
/// a drag of the compositor: over the window (the action it would get, 0: nobody wants it), and let go
pub fn over(root: Id, x: f64, y: f64, d: &Drop_) -> i32 {
    st(|s| { s.x = x; s.y = y }); let l = under(root, x, y); let old = st(|s| s.over.clone()); let mut now: Option<Id> = None; let mut act = 0;
    for (i, lx, ly) in l { if !alive(i) || ob(i).ty != T::DropArea { continue } let v = event(lx, ly, d); let new = !old.contains(&i); emit(i, at(if new { "entered" } else { "positionChanged" }), &[v.0]); if !alive(i) { continue } if new && !took(&v) { continue } if new { let s = ext(|e| e.map(|e| e.item).unwrap_or(0)); raw(i, at("drag.source"), if s != 0 { V::O(s) } else { V::N }); raw(i, at("containsDrag"), V::B(true)) } raw(i, at("drag.x"), V::F(lx)); raw(i, at("drag.y"), V::F(ly)); act = js::from(js::gets(v.0, "action").0).num() as i32; now = Some(i); break }
    for o in &old { if alive(*o) && now != Some(*o) { raw(*o, at("containsDrag"), V::B(false)); emit(*o, at("exited"), &[]) } } st(|s| s.over = now.into_iter().collect()); eng::flush_soon(); act
}
pub fn over_ends() { for o in st(|s| std::mem::take(&mut s.over)) { if alive(o) { raw(o, at("containsDrag"), V::B(false)); raw(o, at("drag.source"), V::N); emit(o, at("exited"), &[]) } } eng::flush_soon() }
pub fn dropped(x: f64, y: f64, d: &Drop_) -> i32 { let mut a = 0; for o in st(|s| std::mem::take(&mut s.over)) { if !alive(o) { continue } let (lx, ly) = local(o, x, y).unwrap_or((0.0, 0.0)); let v = event(lx, ly, d); raw(o, at("containsDrag"), V::B(false)); emit(o, at("dropped"), &[v.0]); if took(&v) { a = js::from(js::gets(v.0, "action").0).num() as i32 } } eng::flush_soon(); a }
fn cancel(i: Id) { if alive(i) { raw(i, A().pressed, V::B(false)); raw(i, A().cpress, V::B(false)); raw(i, A().contains, V::B(false)); raw(i, A().dactive, V::B(false)); eng::flush_soon(); if alive(i) { emit(i, at("canceled"), &[]) } } }
pub fn released(root: Id, b: i32, x: f64, y: f64, t: f64) {
    st(|s| { s.x = x; s.y = y; s.btns &= !b }); if st(|s| s.btns != 0) { return } let (grab, pan, taps, points) = st(|s| (std::mem::take(&mut s.grab), std::mem::take(&mut s.pan), std::mem::take(&mut s.taps), std::mem::take(&mut s.points))); st(|s| { s.select = 0; s.dragging = false });
    for h in points { if alive(h) { raw(h, A().active, V::B(false)); eng::flush_soon() } }
    if pan != 0 && alive(pan) { let (vx, vy) = st(|s| if t - s.last.2 > 0.08 { (0.0, 0.0) } else { s.speed }); raw(pan, A().dragging, V::B(false)); if vx.abs().max(vy.abs()) > 120.0 { st(|s| s.throws.push((pan, vx.clamp(-2500.0, 2500.0), vy.clamp(-2500.0, 2500.0), t))); raw(pan, A().flicking, V::B(true)) } else { raw(pan, A().moving, V::B(false)) } eng::flush_soon() }
    if grab != 0 && alive(grab) { let i = grab; if let Some((lx, ly)) = local(i, x, y) { let in_ = inside(i, lx, ly); raw(i, A().mouseX, V::F(lx)); raw(i, A().mouseY, V::F(ly)); let m = mouse(lx, ly, b); let tg = peek(i, A().dtarget).o(); if alive(tg) && yes(i, A().dactive) { drops(tg, true) } if alive(i) { raw(i, A().pressed, V::B(false)); raw(i, A().cpress, V::B(false)); raw(i, A().dactive, V::B(false)); raw(i, at("pressedButtons"), V::F(0.0)); eng::flush_soon() } if alive(i) { emit(i, at("released"), &[m.0]) } if in_ && alive(i) && yes(i, A().enabled) && !st(|s| std::mem::take(&mut s.twice)) { let m = mouse(lx, ly, b); emit(i, at("clicked"), &[m.0]) } if alive(i) && !yes(i, A().hover) { raw(i, A().contains, V::B(false)) } st(|s| if !s.hov.contains(&i) { s.hov.push(i) }) } }
    for (h, dx, dy) in taps { if alive(h) { raw(h, A().pressed, V::B(false)); if (x - dx).abs().max((y - dy).abs()) <= 10.0 { let o = js::obj(); if let Some((lx, ly)) = local(ob(h).up, x, y) { js::set(o, "position", point(lx, ly)) } js::set(o, "scenePosition", point(x, y)); let o = Jv(o); emit(h, at("tapped"), &[o.0, js::to(&V::F(b as f64))]) } } } eng::flush_soon(); hover(root)
}
/// a thing that is dragged comes over a DropArea, or is let go there
fn drops(tg: Id, end: bool) { let root = eng::e().root; let hs = (num(tg, at("Drag.hotSpot.x")), num(tg, at("Drag.hotSpot.y"))); if !yes(tg, at("Drag.active")) && !end { return } let m = draw::scene(tg); let p = map(&m, hs.0 as f32, hs.1 as f32); let l = under(root, p.0 as f64, p.1 as f64); let now = l.iter().find(|x| ob(x.0).ty == T::DropArea).copied(); let old = st(|s| s.over.clone());
    let ev = |x: f64, y: f64| { let o = point(x, y); let src = peek(tg, at("Drag.source")).o(); js::set(o, "source", eng::wrap(if src != 0 { src } else { tg })); js::set(o, "accepted", js::to(&V::B(true))); Jv(o) }; for o in &old { if alive(*o) && now.map(|n| n.0) != Some(*o) { raw(*o, at("containsDrag"), V::B(false)); emit(*o, at("exited"), &[]) } } if let Some((i, x, y)) = now { let v = ev(x, y); if !old.contains(&i) { raw(i, at("containsDrag"), V::B(true)); emit(i, at("entered"), &[v.0]) } else if !end { emit(i, at("positionChanged"), &[v.0]) } if end && alive(i) { raw(i, at("containsDrag"), V::B(false)); emit(i, at("dropped"), &[v.0]) } } st(|s| s.over = if end { vec![] } else { now.map(|n| vec![n.0]).unwrap_or_default() }) }
pub fn wheel(root: Id, x: f64, y: f64, a: (f64, f64), px: (f64, f64), mouse_: bool) {
    st(|s| { s.x = x; s.y = y; s.throws.clear() }); let o = point(x, y); js::set(o, "angleDelta", point(a.0, a.1)); js::set(o, "pixelDelta", point(px.0, px.1)); js::set(o, "accepted", js::to(&V::B(true))); js::set(o, "modifiers", js::to(&V::F(st(|s| s.mods) as f64))); js::set(o, "inverted", js::to(&V::B(false))); js::set(o, "hasPixelDelta", js::to(&V::B(!mouse_))); let o = Jv(o);
    for (i, lx, ly) in under(root, x, y) { if !alive(i) { continue } js::set(o.0, "x", js::to(&V::F(lx))); js::set(o.0, "y", js::to(&V::F(ly))); js::set(o.0, "accepted", js::to(&V::B(true))); let mut done = false; for h in handlers(i) { if ob(h).ty == T::WheelHandler { let acc = num(h, at("acceptedDevices")) as i32; if acc & if mouse_ { 1 } else { 2 } == 0 && !(mouse_ && acc & 1 != 0) { continue } let md = num(h, at("acceptedModifiers")) as i32; if md != 0x10000000 && md != st(|s| s.mods) & 0x1e000000 { continue } emit(h, at("wheel"), &[o.0]); done = took(&o) } } if done { return } if !alive(i) { continue }
        if ob(i).ty == T::MouseArea && heard(i, at("wheel")) { emit(i, at("wheel"), &[o.0]); if took(&o) { return } }
        if is(ob(i).ty, T::Flickable) && yes(i, A().inter) { let q = A(); let d = if px.1 != 0.0 { px.1 } else { a.1 * 0.6 }; let (lo, hi) = crate::view::lim(i, true); if hi - lo > 0.5 && d != 0.0 { let v = (num(i, q.cy) - d).clamp(lo, hi); if v != num(i, q.cy) { put(i, q.cy, V::F(v)); return } } } }
}
/// what was thrown goes on, slower and slower
pub fn tick(t: f64) { crate::view::tick(t); let v = st(|s| std::mem::take(&mut s.throws)); for (i, vx, vy, t0) in v { if !alive(i) { continue } let a = A(); let dt = (t - t0).clamp(0.0, 0.05); let slow = |v: f64| { let n = v.abs() - num(i, at("flickDeceleration")) * dt; if n <= 0.0 { 0.0 } else { n * v.signum() } }; let mut on = false; let (mut nx, mut ny) = (slow(vx), slow(vy)); for (c, sp, up, n) in [(a.cy, vy, true, &mut ny), (a.cx, vx, false, &mut nx)] { let (lo, hi) = crate::view::lim(i, up); if hi - lo <= 0.5 { *n = 0.0; continue } let p = num(i, c) - sp * dt; let q = p.clamp(lo, hi); if q != p { *n = 0.0 } put(i, c, V::F(q)); if *n != 0.0 { on = true } } if !alive(i) { continue } if on { st(|s| s.throws.push((i, nx, ny, t))) } else { raw(i, a.flicking, V::B(false)); raw(i, a.moving, V::B(false)); eng::flush_soon() } } }

// ---------- the keyboard ----------
pub fn focus_set(i: Id) { if yes(i, A().focus) { let f = st(|s| s.foc.last().copied().unwrap_or(0)); if alive(f) && usable(f) && f != i && ob(f).ty == T::TextInput { return } focus(i) } else { st(|s| s.foc.retain(|x| *x != i)); active() } }
fn usable(i: Id) -> bool { yes(i, A().visible) && yes(i, A().enabled) && { let w = crate::view::window_of(i); w == 0 || !alive(w) || yes(w, A().shown) } }
thread_local! { /// the window that has the keyboard (0: another program); None until the first one gets it
    static KB: std::cell::Cell<Option<Id>> = const { std::cell::Cell::new(None) }; }
pub fn keys_in(w: Id) { if KB.replace(Some(w)) != Some(w) { let a = at("@active"); for x in eng::e().wins.clone() { if alive(x) && yes(x, a) != (x == w) { raw(x, a, V::B(x == w)) } } active() } }
pub fn keys_out(w: Id) { if KB.get() == Some(w) { keys_in(0) } }
fn lit(i: Id) -> bool { KB.get().is_none_or(|w| w != 0 && w == crate::view::window_of(i)) }
fn active() { let now = holder(); let all = st(|s| s.foc.clone()); for i in all { if alive(i) { let on = (i == now || is_up(i, now)) && lit(i); if yes(i, A().activeFocus) != on { raw(i, A().activeFocus, V::B(on)) } } } eng::flush_soon() }
fn is_up(p: Id, i: Id) -> bool { let mut x = i; while x != 0 && alive(x) { x = ob(x).up; if x == p { return scope(p) } } false }
pub fn holder() -> Id {
    let v = st(|s| s.foc.clone()); let w = KB.get().unwrap_or(0); let ok = |i: Id| alive(i) && usable(i) && (w == 0 || !alive(w) || crate::view::window_of(i) == w); let h = v.iter().rev().copied().find(|i| ok(*i)).unwrap_or(0);
    // (a scope passes it on to who has the focus in it, also when that one got it first: a tool that opens with its field ready)
    if h != 0 && scope(h) { v.iter().rev().copied().find(|i| *i != h && ok(*i) && !scope(*i) && is_up(h, *i)).unwrap_or(h) } else { h }
}
/// somebody writes (the cursor blinks). Who has the keyboard is told so here at the latest: a field that took it before its tool was put
/// into the window was nobody's then
pub fn writing() -> bool { let h = holder(); if h == 0 { return false } if lit(h) && !yes(h, A().activeFocus) { active() } alive(h) && (ob(h).ty == T::TextInput || writes(h)) }
fn scope(i: Id) -> bool { matches!(ob(i).ty, T::FocusScope | T::Loader) }
pub fn focus(i: Id) { let i = if scope(i) { let v = st(|s| s.foc.clone()); v.iter().rev().copied().find(|x| alive(*x) && *x != i && yes(*x, A().visible) && yes(*x, A().enabled) && !scope(*x) && is_up(i, *x)).unwrap_or(i) } else { i }; st(|s| { s.foc.retain(|x| *x != i); s.foc.push(i); if s.foc.len() > 40 { s.foc.remove(0); } s.blink = 0.0 }); if !yes(i, A().focus) { raw(i, A().focus, V::B(true)) } let mut p = ob(i).up; while p != 0 && alive(p) { if scope(p) { st(|s| if !s.foc.contains(&p) { s.foc.insert(0, p) }) } p = ob(p).up } active() }
pub fn gone(i: Id) { IN.with(|s| if let Ok(mut s) = s.try_borrow_mut() { s.foc.retain(|x| *x != i); if s.grab == i { s.grab = 0 } if s.pan == i { s.pan = 0 } if s.select == i { s.select = 0 } s.hov.retain(|x| *x != i) }) }
/// a key goes to who has the focus, then to those around it
pub fn key(code: i32, text: &str, down: bool, rep: bool) -> bool {
    let mut i = holder(); let m = st(|s| { s.blink = 0.0; s.mods }); let first = i; let o = js::obj(); for (k, v) in [("key", V::F(code as f64)), ("text", V::S(text.into())), ("modifiers", V::F(m as f64)), ("isAutoRepeat", V::B(rep)), ("accepted", V::B(false)), ("count", V::F(1.0))] { js::set(o, k, js::to(&v)) } let o = Jv(o);
    let named = match code { 0x01000000 => "escape", 0x01000004 => "return", 0x01000005 => "enter", 0x01000012 => "left", 0x01000013 => "up", 0x01000014 => "right", 0x01000015 => "down", 0x20 => "space", 0x01000001 => "tab", 0x01000003 => "back", 0x01000007 => "delete", _ => "" };
    while i != 0 && alive(i) { let up = ob(i).up;
        if down && !named.is_empty() { let s = at(&format!("Keys.{named}Pressed")); if heard(i, s) { js::set(o.0, "accepted", js::to(&V::B(true))); emit(i, s, &[o.0]); if took(&o) { return true } } } let s = at(if down { "Keys.pressed" } else { "Keys.released" }); if alive(i) && heard(i, s) { js::set(o.0, "accepted", js::to(&V::B(false))); emit(i, s, &[o.0]); if took(&o) { return true } }
        if down && i == first && alive(i) && ob(i).ty == T::TextInput && typed(i, code, text, m) { return true } if down && i == first && alive(i) && writes(i) && wrote(i, code, text, m) { return true } if down && i == first && alive(i) && ob(i).ty == T::TextEdit && m & 0x04000000 != 0 && (code == 0x43 || code == 0x41) { text_call(i, if code == 0x43 { "copy" } else { "selectAll" }, &[]); return true } i = up } false
}

// ---------- a text that can be read and copied ----------
fn text_at(i: Id, x: f64, y: f64) -> usize { let l = layout::laid(i); let (pl, pt, ..) = layout::pads(i); let y = (y - pt - layout::valign(i, &l)) as f32; let x = (x - pl) as f32; if l.lines.last().is_some_and(|n| y > n.y + l.lh) { return chars(i).len() } let Some(n) = l.lines.iter().rev().find(|n| n.y <= y).or(l.lines.first()) else { return 0 }; let k = (0..=n.len()).min_by(|a, b| (n.x(*a) - x).abs().total_cmp(&(n.x(*b) - x).abs())).unwrap_or(0); n.from + k }
fn choose(i: Id, a: usize, b: usize) {
    let v = chars(i); let (a, b) = (a.min(v.len()), b.min(v.len())); st(|s| { s.text = (i, a, b); s.blink = 0.0 }); let (p, q) = (a.min(b), a.max(b)); raw(i, at("selectedText"), V::S(v[p..q].iter().collect::<String>().as_str().into())); raw(i, A().cpos, V::F(b as f64)); eng::e().redraw = true; eng::flush_soon(); if !alive(i) || yes(i, at("readOnly")) { return }
    let r = caret(i); let o = point(r[0] as f64, r[1] as f64); js::set(o, "width", js::to(&V::F(1.0))); js::set(o, "height", js::to(&V::F(r[3] as f64))); raw(i, at("cursorRectangle"), V::J(Jv(o))); eng::flush_soon()
}
/// where the writing goes on in it (QML may have said so: cursorPosition), and where what is chosen began
fn at_text(i: Id) -> (usize, usize) { let n = chars(i).len(); let k = num(i, A().cpos).max(0.0) as usize; let (o, a, b) = st(|s| s.text); if o == i && b == k { (a.min(n), b.min(n)) } else { (k.min(n), k.min(n)) } }
fn line_of(l: &crate::text::Laid, k: usize) -> usize { l.lines.iter().rposition(|n| n.from <= k).unwrap_or(0) }
/// the line between two letters where the next one goes
pub fn caret(i: Id) -> [f32; 4] { let l = layout::laid(i); let (pl, pt, ..) = layout::pads(i); let k = at_text(i).1; let Some(n) = l.lines.get(line_of(&l, k)) else { return [pl as f32, pt as f32, 1.0, l.lh] }; [pl as f32 + n.x(k - n.from), (pt + layout::valign(i, &l)) as f32 + n.y, 1.0, l.lh] }
/// it can be written in, and this is where you do
pub fn writes(i: Id) -> bool { ob(i).ty == T::TextEdit && !yes(i, at("readOnly")) && yes(i, A().activeFocus) && holder() == i }
fn put_text(i: Id, from: usize, to: usize, new: &str) {
    let mut c = chars(i); let old: String = c.iter().collect(); let (from, to) = (from.min(c.len()), to.min(c.len())); let new: Vec<char> = new.chars().filter(|c| !c.is_control() || *c == '\n' || *c == '\t').collect(); let k = from + new.len(); let one = new.len() == 1 && from == to && new[0] != '\n'; let b = at_text(i).1;
    st(|s| { if s.undo.0 != i { s.undo = (i, vec![], false) } if !(one && s.undo.2) { s.undo.1.push((old, b)); if s.undo.1.len() > 200 { s.undo.1.remove(0); } } s.undo.2 = one && new[0] != ' ' }); c.splice(from..to, new); put(i, A().text, V::S(c.into_iter().collect::<String>().into())); if alive(i) { choose(i, k, k) }
}
fn wrote(i: Id, code: i32, text: &str, m: i32) -> bool {
    let c = chars(i); let (mark, cur) = at_text(i); let (a, b) = (cur.min(mark), cur.max(mark)); let (ctrl, shift) = (m & 0x04000000 != 0, m & 0x02000000 != 0); let to = |k: usize| choose(i, if shift { mark } else { k }, k);
    let gap = |k: char| k == ' ' || k == '\n'; let back = || { let mut k = cur; while k > 0 && gap(c[k - 1]) { k -= 1 } while k > 0 && !gap(c[k - 1]) { k -= 1 } k }; let on = || { let mut k = cur; while k < c.len() && !gap(c[k]) { k += 1 } while k < c.len() && gap(c[k]) { k += 1 } k };
    let l = layout::laid(i); let row = line_of(&l, cur); let end = |r: usize| { let n = &l.lines[r]; let e = n.from + n.len(); if r + 1 < l.lines.len() && l.lines[r + 1].from == e && e > n.from { e - 1 } else { e } };
    let over = |r: usize| { let x = l.lines[row].x(cur - l.lines[row].from); let n = &l.lines[r]; let e = end(r) - n.from; n.from + (0..=e).min_by(|p, q| (n.x(*p) - x).abs().total_cmp(&(n.x(*q) - x).abs())).unwrap_or(0) };
    match code {
        0x01000012 => to(if ctrl { back() } else if a != b && !shift { a } else { cur.saturating_sub(1) }), 0x01000014 => to(if ctrl { on() } else if a != b && !shift { b } else { cur + 1 }),
        0x01000013 if !l.lines.is_empty() => to(if row == 0 { 0 } else { over(row - 1) }), 0x01000015 if !l.lines.is_empty() => to(if row + 1 >= l.lines.len() { c.len() } else { over(row + 1) }),
        0x01000010 if !l.lines.is_empty() => to(if ctrl { 0 } else { l.lines[row].from }), 0x01000011 if !l.lines.is_empty() => to(if ctrl { c.len() } else { end(row) }),
        0x01000003 => if a != b { put_text(i, a, b, "") } else if cur > 0 { put_text(i, if ctrl { back() } else { cur - 1 }, cur, "") }, 0x01000007 => if a != b { put_text(i, a, b, "") } else if cur < c.len() { put_text(i, cur, if ctrl { on() } else { cur + 1 }, "") },
        0x01000004 | 0x01000005 => put_text(i, a, b, "\n"), 0x58 if ctrl => if a != b { copy(&c[a..b].iter().collect::<String>()); put_text(i, a, b, "") }, 0x56 if ctrl => if let Some(t) = pasted(true) { put_text(i, a, b, &t) },
        0x5a if ctrl => if let Some((t, k)) = st(|s| { s.undo.2 = false; if s.undo.0 == i { s.undo.1.pop() } else { None } }) { put(i, A().text, V::S(t.into())); if alive(i) { choose(i, k, k) } },
        0x43 | 0x41 if ctrl => { text_call(i, if code == 0x43 { "copy" } else { "selectAll" }, &[]); } _ => { if ctrl || m & 0x08000000 != 0 || text.is_empty() || text.chars().any(|c| c.is_control()) { return false } put_text(i, a, b, text) }
    } true
}
/// what is chosen of it, as boxes
pub fn chosen(i: Id, l: &crate::text::Laid) -> Vec<[f32; 4]> { let (o, a, b) = st(|s| s.text); if o != i || a == b { return vec![] } let (a, b) = (a.min(b), a.max(b)); l.lines.iter().filter(|n| n.from < b && n.from + n.len() >= a).map(|n| { let p = n.x(a.saturating_sub(n.from)); let q = n.x(b - n.from); [p, n.y, q - p, l.lh] }).filter(|r| r[2] > 0.0).collect() }
pub fn text_call(i: Id, n: &str, a: &[JSValue]) -> JSValue { let c = chars(i).len(); match n { "selectAll" => choose(i, 0, c), "deselect" => choose(i, 0, 0), "select" => choose(i, js::arg(a, 0).num() as usize, js::arg(a, 1).num() as usize), "copy" => { let s = peek(i, at("selectedText")).s(); if !s.is_empty() { copy(&s) } } "getText" => { let v = chars(i); let (p, q) = (js::arg(a, 0).num().max(0.0) as usize, js::arg(a, 1).num().max(0.0) as usize); return js::text(&v[p.min(c)..q.clamp(p.min(c), c)].iter().collect::<String>()) } _ => {} } js::UNDEF }

// ---------- a line of text that can be written in ----------
fn ed(i: Id) -> &'static mut Edit { if let Nat::Edit(e) = &mut ob(i).n { e } else { Box::leak(Default::default()) } }
fn chars(i: Id) -> Vec<char> { peek(i, A().text).s().chars().collect() }
pub fn shown_text(i: Id) -> String { let t = peek(i, A().text).s(); if num(i, A().echo) as i32 == 2 { t.chars().map(|_| '\u{2022}').collect() } else { t.to_string() } }
pub fn edit_laid(i: Id) -> Rc<crate::text::Laid> { let f = layout::font(i); let s = shown_text(i); layout::with(|t| t.lay(&s, &f, &crate::text::Want { wide: f32::MAX, wrap: 0, elide: 3, max: 1, format: 0, lh: 1.0, tall: f32::MAX })) }
pub fn edit_size(i: Id) -> (f64, f64) { let l = edit_laid(i); (l.nat as f64 + 1.0, l.h as f64) }
pub fn x_of(l: &crate::text::Laid, k: usize) -> f64 { if k == 0 { 0.0 } else { l.lines.first().and_then(|n| n.ends.get(k - 1).copied()).unwrap_or(0.0) as f64 } }
fn letter(i: Id, x: f64) -> usize { let l = edit_laid(i); let x = x + ed(i).off - num(i, A().pl); let n = chars(i).len(); (0..=n).min_by(|a, b| (x_of(&l, *a) - x).abs().total_cmp(&(x_of(&l, *b) - x).abs())).unwrap_or(0) }
fn set_cur(i: Id, k: usize, keep: bool) { let n = chars(i).len(); let e = ed(i); e.cur = k.min(n); if !keep { e.mark = e.cur } let (a, b) = (e.cur.min(e.mark), e.cur.max(e.mark)); let c = e.cur; raw(i, A().cpos, V::F(c as f64)); let s: String = chars(i)[a.min(n)..b.min(n)].iter().collect(); raw(i, at("selectedText"), V::S(s.into())); st(|s| s.blink = 0.0); see_cur(i); eng::e().redraw = true; eng::flush_soon() }
fn see_cur(i: Id) { let l = edit_laid(i); let w = num(i, A().width) - num(i, A().pl) - num(i, A().pr); let x = x_of(&l, ed(i).cur); let all = l.nat as f64 + 1.0; let e = ed(i); if x - e.off > w - 1.0 { e.off = x - w + 1.0 } if x < e.off { e.off = x } e.off = e.off.min((all - w).max(0.0)).max(0.0) }
pub fn text_set(i: Id) { let t = peek(i, A().text).s(); let n = t.chars().count(); let e = ed(i); if e.old == *t { return } let old = e.old.chars().count(); let end = e.cur >= old; e.old = t.to_string(); if e.cur > n || (end && n > old && e.cur == old) { let k = n; set_cur(i, k, false) } else { see_cur(i) } }
fn change(i: Id, from: usize, to: usize, new: &str) { let mut c = chars(i); let max = num(i, A().maxlen) as usize; let (from, to) = (from.min(c.len()), to.min(c.len())); let room = max.saturating_sub(c.len() - (to - from)); let new: Vec<char> = new.chars().filter(|c| !c.is_control()).take(room).collect(); let k = from + new.len(); c.splice(from..to, new); let s: String = c.into_iter().collect(); let e = ed(i); e.old = s.clone(); e.cur = k; e.mark = k; put(i, A().text, V::S(s.into())); if alive(i) { set_cur(i, k, false); emit(i, at("textEdited"), &[]) } }
fn word(c: &[char], mut k: usize, back: bool) -> usize { if back { while k > 0 && c[k - 1] == ' ' { k -= 1 } while k > 0 && c[k - 1] != ' ' { k -= 1 } } else { while k < c.len() && c[k] != ' ' { k += 1 } while k < c.len() && c[k] == ' ' { k += 1 } } k }
fn typed(i: Id, code: i32, text: &str, m: i32) -> bool {
    let c = chars(i); let e = ed(i).clone(); let (a, b) = (e.cur.min(e.mark), e.cur.max(e.mark)); let (ctrl, shift) = (m & 0x04000000 != 0, m & 0x02000000 != 0); let ro = yes(i, at("readOnly"));
    match code {
        0x01000012 => set_cur(i, if ctrl { word(&c, e.cur, true) } else if a != b && !shift { a } else { e.cur.saturating_sub(1) }, shift), 0x01000014 => set_cur(i, if ctrl { word(&c, e.cur, false) } else if a != b && !shift { b } else { e.cur + 1 }, shift), 0x01000010 => set_cur(i, 0, shift), 0x01000011 => set_cur(i, c.len(), shift),
        0x01000003 if !ro => { if a != b { change(i, a, b, "") } else if e.cur > 0 { let f = if ctrl { word(&c, e.cur, true) } else { e.cur - 1 }; change(i, f, e.cur, "") } } 0x01000007 if !ro => { if a != b { change(i, a, b, "") } else if e.cur < c.len() { let t = if ctrl { word(&c, e.cur, false) } else { e.cur + 1 }; change(i, e.cur, t, "") } }
        0x01000004 | 0x01000005 => { emit(i, at("accepted"), &[]); if alive(i) { emit(i, at("editingFinished"), &[]) } } 0x41 if ctrl => { set_cur(i, 0, false); set_cur(i, c.len(), true) } 0x43 | 0x58 if ctrl => { if a != b { copy(&c[a..b].iter().collect::<String>()); if code == 0x58 && !ro { change(i, a, b, "") } } } 0x56 if ctrl && !ro => { if let Some(t) = paste() { change(i, a, b, &t) } }
        _ => { if ctrl || m & 0x08000000 != 0 || text.is_empty() || text.chars().any(|c| c.is_control()) || ro { return false } change(i, a, b, text) }
    } true
}
fn copy(s: &str) { use std::io::Write; if let Ok(mut p) = std::process::Command::new("wl-copy").stdin(std::process::Stdio::piped()).spawn() { if let Some(mut w) = p.stdin.take() { let _ = w.write_all(s.as_bytes()); } let _ = crate::io::small().spawn(move || { let _ = p.wait(); }); } }
fn paste() -> Option<String> { pasted(false) }
fn pasted(lines: bool) -> Option<String> { let o = std::process::Command::new("timeout").args(["1", "wl-paste", "-n", "-t", "text"]).stderr(std::process::Stdio::null()).output().ok()?; let s = String::from_utf8_lossy(&o.stdout); let s = if lines { s.replace('\r', "") } else { s.replace(['\n', '\r', '\t'], " ") }; if s.is_empty() { None } else { Some(s) } }
/// the cursor blinks twice a second
pub fn blink(t: f64) -> bool { st(|s| { if s.blink == 0.0 { s.blink = t } ((t - s.blink) * 1000.0) as i64 % 1000 < 500 }) }
pub fn edit_call(i: Id, n: &str, a: &[JSValue]) -> JSValue { let c = chars(i).len(); match n { "selectAll" => { set_cur(i, 0, false); set_cur(i, c, true) } "deselect" => { let k = ed(i).cur; set_cur(i, k, false) } "clear" => { put(i, A().text, V::S("".into())); } "select" => { set_cur(i, js::arg(a, 0).num() as usize, false); set_cur(i, js::arg(a, 1).num() as usize, true) } "insert" => { let k = js::arg(a, 0).num() as usize; change(i, k, k, &js::arg(a, 1).s()) } "paste" => { if let Some(t) = paste() { let e = ed(i).clone(); change(i, e.cur.min(e.mark), e.cur.max(e.mark), &t) } } _ => {} } js::UNDEF }

pub fn item_call(i: Id, n: &str, a: &[JSValue]) -> Option<JSValue> {
    Some(match n {
        "mapToItem" | "mapFromItem" | "mapToGlobal" | "mapFromGlobal" => { let far = n.ends_with("Global"); let o = if far { 0 } else { js::arg(a, 0).o() }; let k = if far { 0 } else { 1 }; let (x, y) = match js::arg(a, k) { V::J(p) => (js::from(js::gets(p.0, "x").0).num(), js::from(js::gets(p.0, "y").0).num()), v => (v.num(), js::arg(a, k + 1).num()) }; let (from, to) = if n.starts_with("mapTo") { (i, o) } else { (o, i) };
            eng::quiet(|| { let m = if from != 0 { draw::scene(from) } else { Default::default() }; let b = if to != 0 { draw::scene(to) } else { Default::default() }; let q = b.invert().unwrap_or_default().pre_concat(m); let f = |x: f64, y: f64| (q.sx as f64 * x + q.kx as f64 * y + q.tx as f64, q.ky as f64 * x + q.sy as f64 * y + q.ty as f64); let p = f(x, y); let r = point(p.0, p.1); if a.len() > k + 2 { let (w, h) = (js::arg(a, k + 2).num(), js::arg(a, k + 3).num()); let e = f(x + w, y + h); js::set(r, "width", js::to(&V::F((e.0 - p.0).abs()))); js::set(r, "height", js::to(&V::F((e.1 - p.1).abs()))) } r }) }
        "forceActiveFocus" => { focus(i); js::UNDEF } "contains" => { let p = js::arg(a, 0); if let V::J(p) = p { js::to(&V::B(inside(i, js::from(js::gets(p.0, "x").0).num(), js::from(js::gets(p.0, "y").0).num()))) } else { rquickjs_sys::JS_FALSE } }
        "childAt" => { let (x, y) = (js::arg(a, 0).num(), js::arg(a, 1).num()); let r = ob(i).kids.iter().rev().copied().find(|k| visual(ob(*k).ty) && yes(*k, A().visible) && inside(*k, x - num(*k, A().x), y - num(*k, A().y))); r.map(eng::wrap).unwrap_or(rquickjs_sys::JS_NULL) } "grabToImage" => { let Some(f) = a.first().filter(|f| js::is_fn(**f)) else { return Some(rquickjs_sys::JS_FALSE) }; let f = unsafe { Jv(rquickjs_sys::JS_DupValue(js::cx(), *f)) }; let sz = if let V::J(j) = js::arg(a, 1) { Some((js::from(js::gets(j.0, "width").0).num(), js::from(js::gets(j.0, "height").0).num())) } else { None }; crate::io::later_do(0.0, Box::new(move || { let f = f; if !alive(i) { return } let u = draw::grab(i, sz); let o = Jv(draw::grab_says(&u)); if let Err(m) = js::call(f.0, js::UNDEF, &[o.0]) { eng::say(&m) } })); rquickjs_sys::JS_TRUE } _ => return None,
    })
}
#[allow(unused)] fn _p(i: Id, p: u16) { pr(i, p); }

