//! Motion: Qt's own curves, springs, sequences and Behaviors, so everything moves like in the Quickshell version.
use crate::{eng::{self, alive, cell, emit, num, ob, peek, pr, set_moving, set_raw, yes}, js::{at, name, Atom, Id, V}, types::{is, Nat, A, T}};
use std::{cell::RefCell, collections::HashMap};

#[derive(Default)]
pub struct An { pub on: Option<(Id, u16)> }
type Cl = (Id, u16);
#[derive(Clone)]
struct Ease { k: i32, over: f64, amp: f64, per: f64, bez: Vec<f64> }
enum Node {
    Tween { cells: Vec<Cl>, from: Option<V>, to: Option<V>, start: Vec<V>, dur: f64, e: Ease, col: bool, t: f64, on: bool },
    Spring { c: Cl, to: f64, vel: f64, k: f64, damp: f64, eps: f64, acc: f64, from: Option<f64> },
    Pause { dur: f64, t: f64 }, Script(Id), Act { cells: Vec<Cl>, v: V },
    Seq { kids: Vec<Node>, i: usize }, Par { kids: Vec<Node>, done: Vec<bool> }, Loop { n: i64, left: i64, kid: Box<Node> },
}
pub enum Then { No, Kill(Id) }
struct Run { id: Id, beh: Option<Cl>, n: Node, last: f64, paused: bool, last_loop: bool, then: Then }
#[derive(Default)]
struct All { runs: Vec<Run>, frames: Vec<(Id, f64, f64)>, slides: HashMap<Id, (f64, f64, f64, f64, Ease)>, now: f64, still: bool, held: bool, was: bool }
thread_local! { static ALL: RefCell<All> = RefCell::new(Default::default()); }
fn all<R>(f: impl FnOnce(&mut All) -> R) -> R { ALL.with(|a| f(&mut a.borrow_mut())) }
pub fn set_now(t: f64) { all(|a| a.now = t) }
pub fn now() -> f64 { all(|a| a.now) }
/// for the tests: every motion is at its end at once
pub fn still(b: bool) { all(|a| a.still = b) }
/// a new window is not on the screen yet: everything waits for it
pub fn hold(b: bool) { all(|a| a.held = b) }
/// something is on its way to somewhere (what goes round for ever does not count)
pub fn on_its_way() -> bool { all(|a| !a.slides.is_empty() || a.runs.iter().any(|r| !r.paused && !matches!(&r.n, Node::Loop { n, .. } if *n < 0))) }
pub fn stands() -> bool { all(|a| a.still) }
pub fn busy() -> bool { all(|a| a.runs.iter().any(|r| !r.paused) || !a.frames.is_empty() || !a.slides.is_empty()) }

fn bez(x1: f64, y1: f64, x2: f64, y2: f64, t: f64) -> f64 { let f = |a: f64, b: f64, u: f64| { let v = 1.0 - u; 3.0 * v * v * u * a + 3.0 * v * u * u * b + u * u * u }; let (mut lo, mut hi) = (0.0, 1.0); for _ in 0..26 { let m = (lo + hi) / 2.0; if f(x1, x2, m) < t { lo = m } else { hi = m } } f(y1, y2, (lo + hi) / 2.0) }
fn bounce(t: f64) -> f64 { let c = 7.5625; if t < 1.0 / 2.75 { c * t * t } else if t < 2.0 / 2.75 { let t = t - 1.5 / 2.75; c * t * t + 0.75 } else if t < 2.5 / 2.75 { let t = t - 2.25 / 2.75; c * t * t + 0.9375 } else { let t = t - 2.625 / 2.75; c * t * t + 0.984375 } }
fn ease(e: &Ease, t: f64) -> f64 {
    use std::f64::consts::PI; if t <= 0.0 { return 0.0 } if t >= 1.0 { return if matches!(e.k, 43) { 0.5 } else { 1.0 } }
    let one = |k: i32, t: f64| -> f64 { match k { 1 => t * t, 5 => t * t * t, 9 => t.powi(4), 13 => t.powi(5), 17 => 1.0 - (t * PI / 2.0).cos(), 21 => 2f64.powf(10.0 * (t - 1.0)) - 0.001, 25 => 1.0 - (1.0 - t * t).sqrt(), 29 => { let (p, mut a) = (e.per, e.amp); let s = if a < 1.0 { a = 1.0; p / 4.0 } else { p / (2.0 * PI) * (1.0 / a).asin() }; let t = t - 1.0; -(a * 2f64.powf(10.0 * t) * ((t - s) * 2.0 * PI / p).sin()) } 33 => t * t * ((e.over + 1.0) * t - e.over), 37 => 1.0 - bounce(1.0 - t), _ => t } };
    match e.k { 0 => t, 45 => { let mut t0 = 0.0; let mut p = (0.0, 0.0); for q in e.bez.chunks(6) { if q.len() < 6 { break } if t <= q[4] || q[4] >= 1.0 { let w = (q[4] - p.0).max(1e-9); let h = q[5] - p.1; let n = |x: f64| (x - p.0) / w; if h.abs() < 1e-12 { return p.1 } let m = |y: f64| (y - p.1) / h; let _ = t0; return p.1 + h * bez(n(q[0]), m(q[1]), n(q[2]), m(q[3]), n(t)) } p = (q[4], q[5]); t0 = q[4] } t }
        41..=44 => match e.k { 43 => ((t * PI * 2.0) - PI / 2.0).sin() * 0.5 + 0.5, 44 => ((t * PI * 2.0) - PI / 2.0).cos() * 0.5 + 0.5, _ => t },
        k => { let b = ((k - 1) / 4) * 4 + 1; let over = if b == 33 && (k - b) >= 2 { 1.525 } else { 1.0 }; let one = |t: f64| if b == 33 && over > 1.0 { let s = e.over * over; t * t * ((s + 1.0) * t - s) } else { one(b, t) }; match k - b { 0 => one(t), 1 => 1.0 - one(1.0 - t), 2 => if t < 0.5 { one(2.0 * t) / 2.0 } else { 1.0 - one(2.0 - 2.0 * t) / 2.0 }, _ => if t < 0.5 { (1.0 - one(1.0 - 2.0 * t)) / 2.0 } else { 0.5 + one(2.0 * t - 1.0) / 2.0 } } } }
}
fn easing(i: Id) -> Ease { let a = A(); let k = num(i, a.etype) as i32; Ease { k, over: num(i, a.eover), amp: num(i, a.eamp), per: num(i, a.eper), bez: if k == 45 { floats(&peek(i, a.ebez)) } else { vec![] } } }
pub fn floats(v: &V) -> Vec<f64> { match v { V::J(j) if crate::js::is_array(j.0) => (0..crate::js::len(j.0)).map(|k| crate::js::from(crate::js::idx(j.0, k as u32).0).num()).collect(), _ => vec![] } }
fn kids(i: Id) -> Vec<Id> { ob(i).own.iter().copied().filter(|k| alive(*k) && is(ob(*k).ty, T::Animation)).collect() }
fn mid(a: &V, b: &V, k: f64, col: bool) -> V { if k >= 1.0 && k <= 1.0 { return b.clone() } if col { let c = |v: &V| match v { V::C(c) => *c, V::S(s) => crate::qt::color(s).unwrap_or([0.0; 4]), _ => [0.0; 4] }; let (a, b) = (c(a), c(b)); let k = k as f32; V::C(std::array::from_fn(|i| a[i] + (b[i] - a[i]) * k)) } else { let (a, b) = (a.num(), b.num()); V::F(a + (b - a) * k) } }

/// what an animation does, with its values as they are now
fn build(i: Id, dflt: Option<Cl>, to: Option<&V>, item: Id, tos: &[(Atom, V)]) -> Node {
    let a = A(); let t = ob(i).ty; let loops = num(i, a.loops) as i64; let dflt = ob_an(i).or(dflt); // SequentialAnimation on x: those in it move x
    let cells = |i: Id| -> Vec<Cl> { let mut props: Vec<String> = vec![]; let p = peek(i, a.property).s(); if !p.is_empty() { props.push(p.to_string()) } let p = peek(i, a.properties).s(); for q in p.split(',') { if !q.trim().is_empty() { props.push(q.trim().to_string()) } } let mut ts = vec![]; let o = peek(i, a.target).o(); if o != 0 { ts.push(o) } ts.extend(eng::list(&peek(i, a.targets)));
        if ts.is_empty() { if item != 0 { ts.push(item) } else if let Some(c) = ob_an(i) { return vec![c] } else if let Some(c) = dflt { if props.is_empty() { return vec![c] } ts.push(c.0) } } if props.is_empty() { if let Some(c) = dflt { props.push(name(ob(c.0).names[c.1 as usize]).to_string()) } }
        ts.iter().filter(|t| alive(**t)).flat_map(|t| props.iter().filter_map(|p| cell(*t, at(p)).and_then(|c| eng::real(*t, c)).and_then(|(o, c)| c.map(|c| (o, c))))).collect() };
    let n = match t {
        T::PauseAnimation => Node::Pause { dur: num(i, a.duration), t: 0.0 }, T::ScriptAction => Node::Script(i), T::PropertyAction => Node::Act { cells: cells(i), v: peek(i, a.value) },
        T::SequentialAnimation => Node::Seq { kids: kids(i).into_iter().map(|k| build(k, dflt, to, item, tos)).collect(), i: 0 }, T::ParallelAnimation => { let v: Vec<Node> = kids(i).into_iter().map(|k| build(k, dflt, to, item, tos)).collect(); let n = v.len(); Node::Par { kids: v, done: vec![false; n] } }
        T::SpringAnimation => { let c = cells(i); let own = peek(i, a.to); let to = if matches!(own, V::U) { to.cloned().or_else(|| c.first().and_then(|c| tos.iter().find(|x| x.0 == ob(c.0).names[c.1 as usize]).map(|x| x.1.clone()))).unwrap_or(V::F(0.0)) } else { own }; match c.first() { Some(c) => Node::Spring { c: *c, to: to.num(), vel: 0.0, k: num(i, a.spring), damp: num(i, a.damping), eps: num(i, a.epsilon), acc: 0.0, from: if matches!(peek(i, a.from), V::U) { None } else { Some(num(i, a.from)) } }, None => Node::Pause { dur: 0.0, t: 0.0 } } }
        _ => { let c = cells(i); let opt = |v: V| if matches!(v, V::U) { None } else { Some(v) }; let mut goal = opt(peek(i, a.to)); if goal.is_none() { goal = to.cloned() } let mut v = vec![]; let col = t == T::ColorAnimation || (t == T::PropertyAnimation && c.first().is_some_and(|c| matches!(pr(c.0, c.1).val, V::C(_)))); let mk = |cells: Vec<Cl>, to: Option<V>| Node::Tween { cells, from: opt(peek(i, a.from)), to, start: vec![], dur: num(i, a.duration).max(0.0), e: easing(i), col, t: 0.0, on: false };
            if goal.is_none() && !tos.is_empty() { for x in c { let n = ob(x.0).names[x.1 as usize]; let g = tos.iter().find(|q| q.0 == n).map(|q| q.1.clone()); v.push(mk(vec![x], g)) } if v.len() == 1 { v.pop().unwrap() } else { let n = v.len(); Node::Par { kids: v, done: vec![false; n] } } } else { mk(c, goal) } }
    };
    if loops != 1 { Node::Loop { n: loops, left: loops, kid: Box::new(n) } } else { n }
}
fn ob_an(i: Id) -> Option<Cl> { if let Nat::Anim(a) = &ob(i).n { a.on } else { None } }
fn reset(n: &mut Node) { match n { Node::Tween { t, on, .. } => { *t = 0.0; *on = false } Node::Pause { t, .. } => *t = 0.0, Node::Seq { kids, i } => { *i = 0; kids.iter_mut().for_each(reset) } Node::Par { kids, done } => { done.fill(false); kids.iter_mut().for_each(reset) } Node::Loop { n, left, kid } => { *left = *n; reset(kid) } _ => {} } }
/// goes on by `dt` milliseconds; at its end it says how much of them was left
fn step(n: &mut Node, dt: f64, last: bool) -> Option<f64> {
    match n {
        Node::Tween { cells, from, to, start, dur, e, col, t, on } => {
            if !*on { *on = true; *start = cells.iter().map(|c| from.clone().unwrap_or_else(|| if alive(c.0) { eng::read_untracked(c.0, c.1) } else { V::U })).collect() }
            *t += dt; let k = if *dur <= 0.0 { 1.0 } else { (*t / *dur).min(1.0) }; let q = if k >= 1.0 && !matches!(e.k, 43 | 44) { 1.0 } else { ease(e, k) };
            for (c, s) in cells.iter().zip(start.iter()) { if alive(c.0) { let b = to.as_ref().unwrap_or(s); set_moving(c.0, c.1, mid(s, b, q, *col)) } } if k >= 1.0 { Some((*t - *dur).max(0.0)) } else { None }
        }
        Node::Spring { c, to, vel, k, damp, eps, acc, from } => { if !alive(c.0) { return Some(0.0) } if let Some(f) = from.take() { set_moving(c.0, c.1, V::F(f)) } let mut v = pr(c.0, c.1).val.num(); *acc += dt.min(200.0); let mut end = false; while *acc >= 16.0 { *acc -= 16.0; let d = *to - v; *vel += *k * d - *damp * *vel; v += *vel * 0.016; if vel.abs() < *eps && (*to - v).abs() < *eps { v = *to; end = true; break } } set_moving(c.0, c.1, V::F(v)); if end { Some(0.0) } else { None } }
        Node::Pause { dur, t } => { *t += dt; if *t >= *dur { Some(*t - *dur) } else { None } }
        Node::Script(i) => { if alive(*i) { emit(*i, at("@script"), &[]) } Some(dt) }
        Node::Act { cells, v } => { for c in cells { if alive(c.0) { set_moving(c.0, c.1, v.clone()); eng::flush_soon() } } Some(dt) }
        Node::Seq { kids, i } => { let mut left = dt; while *i < kids.len() { let l = step(&mut kids[*i], left, last)?; left = l; *i += 1 } Some(left) }
        Node::Par { kids, done } => { let mut left = f64::MAX; let mut end = true; for (k, d) in kids.iter_mut().zip(done.iter_mut()) { if *d { continue } match step(k, dt, last) { Some(l) => { *d = true; left = left.min(l) } None => end = false } } if end { Some(if left == f64::MAX { dt } else { left }) } else { None } }
        Node::Loop { left, kid, .. } => { let mut d = dt; let mut turns = 0; loop { let l = step(kid, d, last)?; if last { return Some(l) } if *left > 0 { *left -= 1; if *left == 0 { return Some(l) } } reset(kid); d = l; turns += 1; if d <= 0.0 || turns > 50 { return None } } }
    }
}
fn velocity(n: &Node) -> f64 { match n { Node::Spring { vel, .. } => *vel, Node::Loop { kid, .. } => velocity(kid), _ => 0.0 } }

/// a new value for a property with a Behavior: true when it goes there in its own time
pub fn behave(b: Id, i: Id, p: u16, v: &V) -> bool {
    let on = eng::quiet(|| yes(b, A().enabled)); let old = all(|a| a.runs.iter().position(|r| r.beh == Some((i, p))).map(|k| a.runs.remove(k))); if !on || all(|a| a.still) { return false } let Some(k) = kids(b).first().copied() else { return false };
    let mut n = eng::quiet(|| build(k, Some((i, p)), Some(v), 0, &[])); if let (Some(o), Node::Spring { vel, .. }) = (&old, &mut n) { *vel = velocity(&o.n) } if let Node::Tween { dur, .. } = &n { if *dur <= 0.0 { return false } }
    all(|a| { let t = a.now; a.runs.push(Run { id: k, beh: Some((i, p)), n, last: t, paused: false, last_loop: false, then: Then::No }) }); eng::e().redraw = true; true
}
/// the animations of a Transition, for one item; `tos`: where its properties go
pub fn transition(t: Id, item: Id, tos: &[(Atom, V)], then: Then) -> bool { let ks = kids(t); if ks.is_empty() || all(|a| a.still) { return false } let n: Vec<Node> = eng::quiet(|| ks.iter().map(|k| build(*k, None, None, item, tos)).collect()); let c = n.len(); let mut n = Node::Par { kids: n, done: vec![false; c] }; step(&mut n, 0.0, false); all(|a| { let t = a.now; a.runs.push(Run { id: ks[0], beh: None, n, last: t, paused: false, last_loop: false, then }) }); eng::e().redraw = true; true }
pub fn start(i: Id) { if all(|a| a.runs.iter().any(|r| r.id == i && r.beh.is_none())) { return } let n = eng::quiet(|| build(i, None, None, 0, &[])); let (t, still) = all(|a| (a.now, a.still)); emit(i, at("started"), &[]); let forever = matches!(&n, Node::Loop { n, .. } if *n < 0); let mut r = Run { id: i, beh: None, n, last: t, paused: yes(i, A().paused), last_loop: false, then: Then::No }; if still && !forever { step(&mut r.n, 1e9, true); eng::flush_soon(); finish(i); return } let e = step(&mut r.n, 0.0, false); eng::flush_soon(); if !alive(i) { return } if e.is_some() { finish(i) } else { all(|a| a.runs.push(r)); eng::e().redraw = true } }
fn finish(i: Id) { if !alive(i) { return } if let Some(p) = cell(i, A().running) { if ob(i).props[p as usize].val.b() { set_raw(i, p, V::B(false)); eng::e().fire.retain(|f| *f != (i, p)); if pr(i, p).fl & eng::HAND != 0 { emit(i, eng::changed_name(A().running), &[]) } } } emit(i, at("stopped"), &[]); emit(i, at("finished"), &[]); eng::flush_soon() }
pub fn stop(i: Id) { let had = all(|a| { if let Some(k) = a.runs.iter().position(|r| r.id == i && r.beh.is_none()) { a.runs.remove(k); true } else { false } }); if had { emit(i, at("stopped"), &[]) } }
pub fn changed(i: Id, a: Atom) { if !alive(i) { return } let up = ob(i).up; if up != 0 && alive(up) && (is(ob(up).ty, T::Animation) || ob(up).ty == T::Behavior || ob(up).ty == T::Transition) { return } if a == A().running { if ob(i).done || yes(i, a) { if yes(i, a) { if ob(i).done { start(i) } } else if yes(i, A().toend) { all(|q| for r in &mut q.runs { if r.id == i { r.last_loop = true } }) } else { stop(i) } } } else if a == A().paused { let p = yes(i, a); all(|q| for r in &mut q.runs { if r.id == i { r.paused = p; r.last = q.now } }) } }
fn run(i: Id, on: bool) { let p = cell(i, A().running).unwrap(); let was = pr(i, p).val.b(); if was != on { eng::put(i, A().running, V::B(on)); } }
pub fn call(i: Id, m: &str) { match m { "start" => run(i, true), "stop" => run(i, false), "restart" => { run(i, false); run(i, true) } "pause" => { eng::put(i, A().paused, V::B(true)); } "resume" => { eng::put(i, A().paused, V::B(false)); } "complete" => { let r = all(|a| a.runs.iter().position(|r| r.id == i).map(|k| a.runs.remove(k))); if let Some(mut r) = r { step(&mut r.n, 1e9, true); finish(i) } } _ => {} } }
pub fn on(n: &mut Nat, i: Id, c: u16) { if let Nat::Anim(a) = n { a.on = Some((i, c)) } }
pub fn gone(i: Id) { ALL.with(|a| if let Ok(mut a) = a.try_borrow_mut() { a.runs.retain(|r| r.id != i); a.frames.retain(|f| f.0 != i); a.slides.remove(&i); }) }
pub fn frames(i: Id) { let on = yes(i, A().running) && !yes(i, A().paused); all(|a| { let has = a.frames.iter().position(|f| f.0 == i); match (on, has) { (true, None) => { let t = a.now; a.frames.push((i, t, t)) } (false, Some(k)) => { a.frames.remove(k); } _ => {} } }); eng::e().redraw = true }

/// one picture further
pub fn tick(t: f64) {
    all(|a| a.now = t); let mut runs = all(|a| std::mem::take(&mut a.runs)); let mut ended = vec![]; /* (and its first step is a small one) */ let most = all(|a| { let m = if a.held { 0.0 } else if a.was { 17.0 } else { 50.0 }; a.was = a.held; m });
    for r in &mut runs { if r.paused { r.last = t; continue } if !alive(r.id) || r.beh.is_some_and(|b| !alive(b.0)) { r.id = 0; continue } /* (a window that is made for the first time takes a moment: what moves in it starts when it can be seen, as in Qt) */ let dt = ((t - r.last) * 1000.0).clamp(0.0, most); r.last = t; if step(&mut r.n, dt, r.last_loop).is_some() { ended.push((r.id, r.beh, std::mem::replace(&mut r.then, Then::No))); r.id = 0 } }
    runs.retain(|r| r.id != 0); all(|a| { let new = std::mem::take(&mut a.runs); runs.retain(|r| !new.iter().any(|n| n.beh.is_some() && n.beh == r.beh || n.beh.is_none() && r.beh.is_none() && n.id == r.id && matches!(r.then, Then::No))); runs.extend(new); a.runs = runs });
    eng::flush(); for (i, b, then) in ended { if let Then::Kill(k) = then { eng::kill(k); continue } if b.is_none() { finish(i) } }
    // (a stop() in one of the scripts above: it is not running any more)
    let off: Vec<Id> = all(|a| a.runs.iter().filter(|r| r.beh.is_none() && matches!(r.then, Then::No)).map(|r| r.id).collect()); for i in off { if alive(i) { let up = ob(i).up; let own = !(up != 0 && alive(up) && ob(up).ty == T::Transition); if own && !yes(i, A().running) && !yes(i, A().toend) { stop(i) } } }
    let fr = all(|a| a.frames.clone()); for (i, last, first) in fr { if !alive(i) { continue } let a = A(); let dt = t - last; if dt <= 0.0 { continue } let set = |n: Atom, v: f64| { let c = cell(i, n).unwrap(); set_raw(i, c, V::F(v)) }; set(a.ftime, dt); let s = num(i, a.sftime); set(a.sftime, if s == 0.0 { dt } else { s * 0.9 + dt * 0.1 }); set(a.etime, t - first); set(a.cframe, num(i, a.cframe) + 1.0); all(|a| for f in &mut a.frames { if f.0 == i { f.1 = t } }); emit(i, at("triggered"), &[]) }
    all(|a| { let n = a.now; a.slides.retain(|_, s| n < s.2 + s.3) });
}
/// children of a row or a column that has a `move` go to their new places
pub fn glide(i: Id, at_: &[(Id, f64, f64)]) {
    let V::O(tr) = peek(i, A().mv) else { return }; if !alive(tr) { return } let Nat::Pos(p) = &ob(i).n else { return }; let Some(k) = kids(tr).first().copied() else { return }; let (dur, e) = (num(k, A().duration) / 1000.0, easing(k));
    for (k, x, y) in at_ { if let Some(o) = p.at.iter().find(|o| o.0 == *k) { let (dx, dy) = (o.1 - x, o.2 - y); if dx != 0.0 || dy != 0.0 { let (mx, my) = slide(*k); all(|a| if !a.still { let n = a.now; crate::memo::slid(); a.slides.insert(*k, (dx + mx, dy + my, n, dur, e.clone())); }) } } }
}
pub fn slide(i: Id) -> (f64, f64) { all(|a| a.slides.get(&i).map(|s| { crate::memo::loose(); let k = 1.0 - ease(&s.4, ((a.now - s.2) / s.3.max(1e-3)).clamp(0.0, 1.0)); (s.0 * k, s.1 * k) }).unwrap_or((0.0, 0.0))) }
