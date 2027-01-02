//! The engine: objects, their properties, and what depends on what. A property that is written marks everything that was worked out from it;
//! what somebody listens to is worked out again at once, the rest when it is read (or drawn) the next time.
use crate::{js::{self, at, name, Atom, Id, Jv, JSValue, V}, qml::{Def, File, Js, Lit, Val}, types::{self, Ty, A, T}};
use rquickjs_sys as q;
use std::{cell::{Cell, RefCell}, collections::{HashMap, VecDeque}, ffi::{c_int, c_void}, rc::Rc};

pub const LIVE: u16 = 1; pub const DIRTY: u16 = 2; pub const MAYBE: u16 = 4; pub const EVAL: u16 = 8; pub const HAND: u16 = 16; pub const WATCH: u16 = 32; pub const ALIAS: u16 = 64; pub const EXPL: u16 = 128; pub const RO: u16 = 256; pub const NEW: u16 = 512;
/// a file has a property of its own under a name that the type has too: the type goes on with its own
pub const OWN: u16 = 1024;
pub struct Prop { pub val: V, pub ver: u32, pub fl: u16, pub ty: Ty, pub x: Option<Box<Ext>> }
#[derive(Default)]
pub struct Ext { pub bind: Option<Bind>, pub nat: Option<fn(Id) -> V>, pub base: Option<V>, pub subs: Vec<(Id, u16, u32)>, pub full: u32, pub deps: Vec<(Id, u16, u32)>, pub serial: u32, pub beh: Id, pub goal: Option<V>, pub alias: Option<(Rc<Js>, Rc<Ctx>)> }
#[derive(Clone)]
pub enum Bind { Js(Rc<Js>, Rc<Ctx>), Fn(Jv) }
#[derive(Clone)]
pub enum Hand { Js(Rc<Js>, Rc<Ctx>), Fn(Id, Jv), /// one of a Connections
    Via(Id, usize) }
pub struct Ctx { pub up: Option<Rc<Ctx>>, pub ids: RefCell<Vec<(Atom, Id)>>, pub root: Cell<Id>, pub file: Rc<Src>, pub data: Cell<Id> }
pub struct Src { pub f: File }
pub struct Func { pub name: Atom, pub js: Rc<Js>, pub ctx: Rc<Ctx>, pub made: Option<Jv> }
pub struct Obj {
    pub ty: T, pub up: Id, pub kids: Vec<Id>, pub own: Vec<Id>, pub names: Vec<Atom>, map: Option<Box<HashMap<Atom, u16>>>, pub props: Vec<Prop>, pub ctx: Rc<Ctx>, pub funcs: Vec<Func>, pub sigs: Vec<(Atom, Vec<String>)>, pub hands: Vec<(Atom, Hand)>,
    pub scopes: Vec<(Rc<Ctx>, Jv)>, pub js: Option<Jv>, pub dflt: Option<Atom>, pub done: bool, pub anch: bool, pub n: types::Nat, pub what: Rc<str>, pub memo: Vec<Rc<crate::memo::Memo>>,
}
#[derive(Default)]
pub struct Eng { pub objs: Vec<Option<Box<Obj>>>, pub over: Vec<Atom>, pub queue: VecDeque<(Id, u16)>, pub fire: VecDeque<(Id, u16)>, pub track: Vec<Track>, /// goes on with everything that changes
    pub stamp: u64, evals: u32, depth: u32, pub redraw: bool, pub files: HashMap<String, Rc<Src>>, pub dir: String, pub root: Id, pub singles: HashMap<String, Id>, pub fresh: Vec<Vec<Id>>, last: (usize, Atom, Place), pub quit: bool, pub code: i32, pub clean: bool, pub complain: bool, /// (tests: who changes something while a picture is made)
    pub spy: bool, pub count: (u64, u64, u64), pub names: HashMap<String, bool>, pub said: HashMap<String, u32>, /// every window there is
    pub wins: Vec<Id> }
pub struct Track { pub who: (Id, u16), pub on: bool, pub deps: Vec<(Id, u16, u32)> }
#[derive(Clone, Copy, Default, PartialEq)]
enum Place { #[default] No, Is(Id), At(Id), /// ListView.view, Window.window
    Att(Id) }
static mut ENG: *mut Eng = std::ptr::null_mut();
#[inline] pub fn e() -> &'static mut Eng { unsafe { &mut *ENG } }
/// (something that is gone already: an empty object stands in for it, so a late word about it does no harm)
#[inline] pub fn ob(i: Id) -> &'static mut Obj { match e().objs.get_mut(i as usize) { Some(Some(o)) => o, _ => nobody() } }
#[cold] fn nobody() -> &'static mut Obj { static mut NO: *mut Obj = std::ptr::null_mut(); unsafe { if !NO.is_null() { let n = &mut *NO; if n.names.len() > 200 { n.names.clear(); n.props.clear(); n.map = None; n.kids.clear(); n.own.clear() } n.up = 0; n.ty = T::Data; return n } let s = Rc::new(Src { f: crate::qml::parse("nobody", "Item { }").unwrap() }); let c = Rc::new(Ctx { up: None, ids: Default::default(), root: Cell::new(0), file: s, data: Cell::new(0) }); NO = Box::into_raw(Box::new(Obj { ty: T::Data, up: 0, kids: vec![], own: vec![], names: vec![], map: None, props: vec![], ctx: c, funcs: vec![], sigs: vec![], hands: vec![], scopes: vec![], js: None, dflt: None, done: false, anch: false, n: types::Nat::None, what: "nobody".into(), memo: vec![] })); &mut *NO } }
#[inline] pub fn alive(i: Id) -> bool { i != 0 && e().objs.get(i as usize).is_some_and(|o| o.is_some()) }
#[inline] pub fn pr(i: Id, p: u16) -> &'static mut Prop { match ob(i).props.get_mut(p as usize) { Some(p) => p, None => nothing() } }
#[cold] fn nothing() -> &'static mut Prop { Box::leak(Box::new(Prop { val: V::U, ver: 0, fl: 0, ty: Ty::Var, x: None })) }
pub fn ext(i: Id, p: u16) -> &'static mut Ext { pr(i, p).x.get_or_insert_with(Default::default) }

pub fn say(s: &str) { let e = e(); let n = e.said.entry(s.to_string()).or_insert(0); *n += 1; if *n == 1 && e.complain { eprintln!("{s}") } }

pub fn start(dir: &str) { unsafe { ENG = Box::into_raw(Box::new(Eng { objs: vec![None], dir: dir.to_string(), complain: std::env::var_os("RICE_RS_TALK").is_some(), ..Default::default() })); }
    js::start(); types::start();
            js::class(&raw mut js::OBJ, c"QObject", None, Some(q::JSClassExoticMethods { get_own_property: Some(obj_own), get_property: Some(obj_get), set_property: Some(obj_set), has_property: Some(obj_has), get_own_property_names: Some(no_names), define_own_property: None, delete_property: None }));
    js::class(&raw mut js::GROUP, c"group", Some(free_group), Some(q::JSClassExoticMethods { get_own_property: Some(obj_own), get_property: Some(grp_get), set_property: Some(grp_set), has_property: Some(obj_has), get_own_property_names: Some(no_names), define_own_property: None, delete_property: None }));
    js::class(&raw mut js::SCOPE, c"scope", Some(free_scope), Some(q::JSClassExoticMethods { get_own_property: Some(scope_own), get_property: Some(scope_get), set_property: Some(scope_set), has_property: Some(scope_has), get_own_property_names: Some(no_names), define_own_property: None, delete_property: None }));
    crate::qt::start();
}

// ---------- finding a property ----------
/// one more property on an object (what a model says about its row)
pub fn say_prop(i: Id, a: Atom, v: V) { e().stamp += 1; ob(i).push(a, Prop { val: v, ver: 0, fl: 0, ty: Ty::Var, x: None }); }
impl Obj {
    #[inline] pub fn find(&self, a: Atom) -> Option<u16> { if let Some(m) = &self.map { return m.get(&a).copied() } self.names.iter().position(|n| *n == a).map(|i| i as u16) }
    fn push(&mut self, a: Atom, p: Prop) -> u16 { let i = self.props.len() as u16; let k = A(); if [k.fill, k.centerIn, k.aleft, k.aright, k.atop, k.abottom, k.ahc, k.avc, k.abase].contains(&a) { self.anch = true } e().stamp += 1; self.names.push(a); self.props.push(p); if let Some(m) = &mut self.map { m.insert(a, i); } else if self.names.len() > 20 { self.map = Some(Box::new(self.names.iter().enumerate().map(|(i, a)| (*a, i as u16)).collect())) } i }
}
/// the property, made with its usual value when it is one of the type and nobody set it so far
pub fn cell(i: Id, a: Atom) -> Option<u16> {
    if let Some(p) = ob(i).find(a) { return Some(p) }
    let inf = types::info(ob(i).ty, a)?; let mut p = Prop { val: inf.def.clone(), ver: 0, fl: if inf.watch { WATCH } else { 0 }, ty: inf.ty, x: None }; if let Some(n) = inf.nat { p.x = Some(Box::new(Ext { nat: Some(n), ..Default::default() })); p.fl |= DIRTY } Some(ob(i).push(a, p))
}
/// `visible` and `enabled` are read with those of the parents in them; what is written goes to a place of its own
pub fn own_name(i: Id, a: Atom) -> Atom { let k = A(); if a == k.parent && types::visual(ob(i).ty) { return k.inpar } if (a == k.visible || a == k.enabled) && types::visual(ob(i).ty) { if a == k.visible { k.shown } else { k.able } } else { a } }
/// where an alias points
pub fn real(i: Id, p: u16) -> Option<(Id, Option<u16>)> {
    if pr(i, p).fl & ALIAS == 0 { return Some((i, Some(p))) }
    let (j, c) = { let x = ext(i, p); let a = x.alias.as_ref().unwrap(); (a.0.clone(), a.1.clone()) };
    let mut it = j.src.split('.'); let first = it.next().unwrap(); let id = lookup_id(&c, at(first))?; let rest: Vec<&str> = it.collect(); if rest.is_empty() { return Some((id, None)) }
    let whole = at(&rest.join(".")); if let Some(p) = cell(id, whole) { return if pr(id, p).fl & ALIAS != 0 { real(id, p) } else { Some((id, Some(p))) } }
    // a.b.c: what a.b is, and then its c
    if rest.len() > 1 { if let V::O(o) = get(id, at(rest[0])) { return cell(o, at(&rest[1..].join("."))).and_then(|p| real(o, p)) } } None
}
pub fn lookup_id(c: &Rc<Ctx>, a: Atom) -> Option<Id> { let mut c = Some(c); while let Some(x) = c { if let Some((_, i)) = x.ids.borrow().iter().find(|(n, _)| *n == a) { return Some(*i) } c = x.up.as_ref() } None }

// ---------- reading ----------
pub fn get(i: Id, a: Atom) -> V { if !alive(i) { return V::U } match cell(i, a) { Some(p) => read(i, p), None => V::U } }
/// for drawing: no property is made just because it is looked at
pub fn peek(i: Id, a: Atom) -> V { match ob(i).find(a).filter(|p| pr(i, *p).fl & OWN == 0) { Some(p) => read(i, p), None => match types::info(ob(i).ty, a) { Some(x) => match x.nat { Some(n) => { let _ = n; get(i, a) } None => { /* (somebody else is worked out with it: it has to hear when it is set for the first time) */ if let Some(t) = e().track.last() { if t.on && t.who.0 != 0 && t.who.0 != i { return get(i, a) } if t.on && t.who.0 == 0 { let d = (i, crate::memo::NAMES, ob(i).names.len() as u32); if let Some(t) = e().track.last_mut() { if !t.deps.iter().rev().take(8).any(|x| x.0 == i && x.1 == d.1) { t.deps.push(d) } } } } x.def.clone() } }, None => V::U } } }
pub fn num(i: Id, a: Atom) -> f64 { peek(i, a).num() }
pub fn yes(i: Id, a: Atom) -> bool { peek(i, a).b() }
pub fn read(i: Id, p: u16) -> V {
    let fl = pr(i, p).fl;
    if fl & ALIAS != 0 { return match real(i, p) { Some((o, Some(p))) => read(o, p), Some((o, None)) => V::O(o), None => V::U } }
    if fl & (DIRTY | MAYBE) != 0 { refresh(i, p) }
    let pp = pr(i, p); if let Some(t) = e().track.last_mut() { if t.on { let d = (i, p, pp.ver); if !t.deps.iter().rev().take(6).any(|x| x.0 == i && x.1 == p) { t.deps.push(d) } } }
    pp.val.clone()
}
pub fn refresh(i: Id, p: u16) {
    let fl = pr(i, p).fl; if fl & EVAL != 0 { return }
    if fl & DIRTY == 0 { let n = pr(i, p).x.as_ref().map(|x| x.deps.len()).unwrap_or(0); let mut need = false; pr(i, p).fl |= EVAL;
        for k in 0..n { let Some(&(d, dp, v)) = pr(i, p).x.as_ref().and_then(|x| x.deps.get(k)) else { break }; if !alive(d) { need = true; break } if pr(d, dp).fl & (DIRTY | MAYBE) != 0 { refresh(d, dp) } if !alive(d) || pr(d, dp).ver != v { need = true; break } }
        if !alive(i) { return } pr(i, p).fl &= !(EVAL | MAYBE); if !need { return } }
    eval(i, p)
}
fn eval(i: Id, p: u16) {
    e().stamp += 1; let pp = pr(i, p); pp.fl = (pp.fl | EVAL) & !(DIRTY | MAYBE); let Some(x) = pp.x.as_mut() else { pp.fl &= !EVAL; return }; x.serial += 1; let (nat, bind) = (x.nat, x.bind.clone());
    let en = e(); en.track.push(Track { who: (i, p), on: true, deps: vec![] }); en.evals += 1; en.count.0 += 1; if en.depth > 220 { en.track.pop(); en.evals -= 1; pr(i, p).fl &= !EVAL; say("too deep"); return } en.depth += 1;
    let r = match (nat, bind) { (Some(n), _) => Ok(n(i)), (None, Some(b)) => run_bind(i, &b), (None, None) => { let x = ext(i, p); Ok(x.base.clone().unwrap_or(pr(i, p).val.clone())) } };
    let en = e(); en.depth -= 1; en.evals -= 1; let mut t = en.track.pop().unwrap(); if !alive(i) { return }
    if t.deps.len() > 6 { t.deps.sort_unstable_by_key(|d| (d.0, d.1)); t.deps.dedup_by_key(|d| (d.0, d.1)) } let serial = ext(i, p).serial;
    for d in &t.deps { if !alive(d.0) { continue } let x = ext(d.0, d.1); if x.subs.len() as u32 >= x.full.max(12) { let mut s = std::mem::take(&mut ext(d.0, d.1).subs); s.retain(|s| valid(s)); let x = ext(d.0, d.1); x.full = s.len() as u32 * 2; x.subs = s } ext(d.0, d.1).subs.push((i, p, serial)) }
    t.deps.shrink_to_fit(); ext(i, p).deps = t.deps; pr(i, p).fl &= !EVAL;
    match r { /* (what comes from what is in it, not from the files, never goes through a Behavior) */ Ok(v) if nat.is_some() && !(pr(i, p).fl & EXPL != 0 && ext(i, p).beh != 0) => { pr(i, p).fl &= !NEW; let ty = pr(i, p).ty; if let Some(v) = types::conv(ty, v) { set_raw(i, p, v) } } Ok(v) => arrive(i, p, v, false), Err(m) => { pr(i, p).fl &= !NEW; if std::env::var_os("RICE_RS_STACK").is_some() { eprintln!("  in {}.{} under {}", ob(i).what, name(ob(i).names[p as usize]), e().track.iter().rev().filter(|t| t.who.0 != 0 && alive(t.who.0)).map(|t| format!("{}.{}", ob(t.who.0).what, name(ob(t.who.0).names[t.who.1 as usize]))).collect::<Vec<_>>().join(" < ")) } say(&m) } }
}
fn valid(s: &(Id, u16, u32)) -> bool { alive(s.0) && pr(s.0, s.1).x.as_ref().is_some_and(|x| x.serial == s.2) }
/// the explicit value of a property the engine works out itself (a width: what is written there, without anchors)
pub fn explicit(i: Id, p: u16) -> Option<V> { let x = pr(i, p).x.as_ref()?; if let Some(b) = x.bind.clone() { let ty = pr(i, p).ty; return match run_bind(i, &b) { Ok(v) => types::conv(ty, v).or_else(|| Some(pr(i, p).val.clone())), Err(m) => { say(&m); Some(pr(i, p).val.clone()) } } } x.base.clone() }
fn run_bind(i: Id, b: &Bind) -> Result<V, String> { match b { Bind::Js(j, c) => { let f = compile(j)?; let s = scope(i, c); let v = js::call(f, s, &[]).map_err(|m| format!("{}:{}: {m}", short(&j.file), j.line))?; Ok(js::from(v.0)) } Bind::Fn(f) => { let s = scope(i, &ob(i).ctx.clone()); Ok(js::from(js::call(f.0, s, &[])?.0)) } } }
pub fn short(f: &str) -> &str { f.rsplit('/').next().unwrap_or(f) }

// ---------- writing ----------
/// a worked out or written value comes to its property: through a Behavior, if there is one
fn arrive(i: Id, p: u16, v: V, js: bool) {
    let pp = pr(i, p); let ty = pp.ty; let new = pp.fl & NEW != 0; pp.fl &= !NEW; let Some(v) = types::conv(ty, v) else { if js { say(&format!("{}: cannot write to {}", ob(i).what, name(ob(i).names[p as usize]))) } return };
    let b = pp.x.as_ref().map(|x| x.beh).unwrap_or(0);
    if b != 0 && alive(b) { /* (the files write to it for the first time: it moves there too, only what it starts with does not) */ let had = js || ext(i, p).goal.is_some(); let same = ext(i, p).goal.as_ref().is_some_and(|g| g.same(&v)); if same { return } ext(i, p).goal = Some(v.clone()); if had && !new && ob(i).done && crate::anim::behave(b, i, p, &v) { return } }
    set_raw(i, p, v)
}
pub fn set_raw(i: Id, p: u16, v: V) {
    let pp = pr(i, p); if pp.val.same(&v) { return } e().stamp += 1; pp.val = v; pp.ver = pp.ver.wrapping_add(1); let fl = pp.fl; mark(i, p, true); let en = e(); if en.spy && en.complain { say(&format!("while drawing: {}.{}", ob(i).what, name(ob(i).names[p as usize]))) } en.redraw = true; if fl & (HAND | WATCH) != 0 { en.fire.push_back((i, p)) }
}
/// an animation moves the property: its binding stays
pub fn set_moving(i: Id, p: u16, v: V) { let Some(v) = types::conv(pr(i, p).ty, v) else { return }; if let Some(x) = pr(i, p).x.as_mut() { if x.bind.is_none() && x.nat.is_some() && (x.beh == 0 || x.goal.is_none()) { x.base = Some(v.clone()); pr(i, p).fl |= EXPL } } let fl = pr(i, p).fl; if fl & (DIRTY | MAYBE) != 0 { refresh(i, p) } set_raw(i, p, v) }
fn mark(i: Id, p: u16, sure: bool) {
    e().stamp += 1;
    let Some(x) = pr(i, p).x.as_mut() else { return }; if x.subs.is_empty() { return } let mut s = std::mem::take(&mut x.subs); s.retain(valid);
    for &(c, cp, _) in &s { let pp = pr(c, cp); let was = pp.fl & (DIRTY | MAYBE); if sure { pp.fl |= DIRTY } else if was == 0 { pp.fl |= MAYBE } if was == 0 { if pp.fl & LIVE != 0 { e().queue.push_back((c, cp)) } mark(c, cp, false) } }
    let x = ext(i, p); if x.subs.is_empty() { x.subs = s } else { x.subs.extend(s) }
}
/// something changed that is not a property of its own (children, a size read from a file)
pub fn poke(i: Id, a: Atom) { e().stamp += 1; if ob(i).find(a).is_none() { cell(i, a); touched(i) } if let Some(p) = ob(i).find(a) { let pp = pr(i, p); if pp.x.as_ref().is_some_and(|x| x.nat.is_some() || x.bind.is_some()) { pp.fl |= DIRTY; let l = pp.fl & LIVE != 0; mark(i, p, false); if l { e().queue.push_back((i, p)) } } else { let n = pp.val.num() + 1.0; set_raw(i, p, V::F(n)) } } e().redraw = true }
/// a property that was not there when the sizes of this object were worked out: they are worked out again
fn touched(i: Id) { for p in 0..ob(i).props.len() as u16 { let pp = pr(i, p); if pp.fl & (DIRTY | EVAL) == 0 && pp.x.as_ref().is_some_and(|x| x.nat.is_some()) { let was = pp.fl & MAYBE; pp.fl |= DIRTY; let l = pp.fl & LIVE != 0; if was == 0 { if l { e().queue.push_back((i, p)) } mark(i, p, false) } } } }
/// JavaScript (or the engine in its place) writes: a binding on it ends
pub fn put(i: Id, a: Atom, v: V) -> bool {
    if !alive(i) { return true } let a = own_name(i, a); let new = ob(i).find(a).is_none(); let Some(p) = cell(i, a) else { if ob(i).ty == T::Data || name(a).starts_with("__") { say_prop(i, a, v); return true } return false }; if new { touched(i) } let Some((i, p)) = real(i, p).and_then(|(o, p)| p.map(|p| (o, p))) else { return true };
    if let V::J(j) = &v { if is_binding(j) { let f = js::gets(j.0, "__qmlBinding"); let x = ext(i, p); x.bind = Some(Bind::Fn(f)); x.serial += 1; pr(i, p).fl |= DIRTY | EXPL; mark(i, p, false); read_untracked(i, p); flush_soon(); return true } }
    let pp = pr(i, p); pp.fl |= EXPL; let ty = pp.ty; let nat = pp.x.as_ref().is_some_and(|x| x.nat.is_some());
    if nat { let Some(v) = types::conv(ty, v) else { if a == A().width || a == A().height || a == A().implicitWidth || a == A().implicitHeight { let x = ext(i, p); x.bind = None; x.base = None; pr(i, p).fl = pr(i, p).fl & !EXPL | DIRTY; mark(i, p, false); read_untracked(i, p); } return true }; let was = pr(i, p).val.clone(); let x = ext(i, p); if x.beh != 0 && x.goal.is_none() { x.goal = Some(was) } x.bind = None; x.base = Some(v); pr(i, p).fl |= DIRTY; mark(i, p, false); read_untracked(i, p); }
    else { if let Some(x) = pr(i, p).x.as_mut() { x.bind = None; x.deps = vec![]; x.serial += 1 } pr(i, p).fl &= !(DIRTY | MAYBE | NEW); arrive(i, p, v, true) }
    flush_soon(); true
}
pub fn rebind(i: Id, p: u16, b: Bind) { let x = ext(i, p); x.bind = Some(b); x.serial += 1; pr(i, p).fl |= DIRTY | EXPL; mark(i, p, false); read_untracked(i, p); flush_soon() }
/// xChanged() called by hand: who reads x looks again
pub fn shout(i: Id, a: Atom) { if !alive(i) { return } if ob(i).ty == T::MprisPlayer { crate::serv::player(i, "now", V::U); if !alive(i) { return } } if let Some(p) = cell(i, a) { pr(i, p).ver += 1; mark(i, p, true); emit(i, changed_name(a), &[]) } flush_soon() }
/// a property that always is what another one is
pub fn follow(i: Id, a: Atom, o: Id, b: Atom) { if let Some(p) = cell(i, a) { FOLLOW.with(|f| f.borrow_mut().insert((i, a), (o, b))); let x = ext(i, p); x.nat = Some(if a == A().width { |i| followed(i, A().width) } else { |i| followed(i, A().height) }); pr(i, p).fl |= DIRTY; mark(i, p, false) } }
thread_local! { static FOLLOW: RefCell<HashMap<(Id, Atom), (Id, Atom)>> = RefCell::new(HashMap::new()); }
fn followed(i: Id, a: Atom) -> V { FOLLOW.with(|f| f.borrow().get(&(i, a)).copied()).map(|(o, b)| get(o, b)).unwrap_or(V::F(0.0)) }
fn is_binding(j: &Jv) -> bool { js::cx(); unsafe { q::JS_IsObject(j.0) && !js::is_array(j.0) && !js::is_fn(j.0) && q::JS_HasProperty(js::cx(), j.0, at("__qmlBinding")) as i32 == 1 } }
pub fn read_untracked(i: Id, p: u16) -> V { e().track.push(Track { who: (0, 0), on: false, deps: vec![] }); let v = read(i, p); e().track.pop(); v }
pub fn quiet<R>(f: impl FnOnce() -> R) -> R { e().track.push(Track { who: (0, 0), on: false, deps: vec![] }); let r = f(); e().track.pop(); r }
pub fn flush_soon() { if e().evals == 0 { flush() } }
pub fn flush() {
    let ev = std::mem::take(&mut e().evals); let mut n = 0;
    loop {
        if let Some((i, p)) = e().queue.pop_front() { if alive(i) && pr(i, p).fl & (DIRTY | MAYBE) != 0 { quiet(|| refresh(i, p)) } }
        else if let Some((i, p)) = e().fire.pop_front() { if alive(i) { fired(i, p) } } else { break }
        n += 1; if n > 400_000 { say("the bindings never come to rest"); e().queue.clear(); e().fire.clear(); break }
    }
    e().evals = ev;
}
fn fired(i: Id, p: u16) {
    let a = ob(i).names[p as usize]; let fl = pr(i, p).fl; if fl & WATCH != 0 { quiet(|| types::changed(i, a)) } if !alive(i) { return } if fl & HAND != 0 { emit(i, changed_name(a), &[]) }
}
thread_local! { static CH: RefCell<HashMap<Atom, Atom>> = RefCell::new(HashMap::new()); }
pub fn changed_name(a: Atom) -> Atom { CH.with(|c| *c.borrow_mut().entry(a).or_insert_with(|| at(&format!("{}Changed", name(a))))) }

// ---------- signals ----------
pub fn emit(i: Id, s: Atom, args: &[JSValue]) { if !alive(i) { return } let hs: Vec<Hand> = ob(i).hands.iter().filter(|h| h.0 == s).map(|h| h.1.clone()).collect(); if hs.is_empty() { return } let names = ob(i).sigs.iter().find(|x| x.0 == s).map(|x| x.1.clone()).unwrap_or_else(|| types::args(s)); for h in hs { if alive(i) { hand(i, &h, &names, args) } } flush_soon() }
/// what a file made is still there (a row of a list can outlive its list for a moment: its handlers say nothing any more, as in Qt)
fn stands(c: &Rc<Ctx>) -> bool { let mut c = Some(c); while let Some(x) = c { if x.root.get() != 0 && !alive(x.root.get()) { return false } c = x.up.as_ref() } true }
pub fn hand(i: Id, h: &Hand, names: &[String], args: &[JSValue]) {
    let ev = std::mem::take(&mut e().evals); 
    let r = quiet(|| match h {
        Hand::Via(c, k) => { if alive(*c) && get(*c, A().able).b() | (ob(*c).find(A().enabled).is_none()) | get(*c, A().enabled).b() { let h = ob(*c).hands[*k].1.clone(); hand(*c, &h, names, args) } Ok(()) }
        Hand::Fn(by, f) => { if *by != 0 && !alive(*by) { return Ok(()) } js::call(f.0, js::UNDEF, args).map(|_| ()) }
        Hand::Js(j, c) => { if !stands(c) { return Ok(()) } let mk = compile_hand(j, names)?; let s = scope(i, c); let f = js::call(mk, s, &[])?; if js::is_fn(f.0) { let me = Jv(wrap(i)); js::call(f.0, me.0, args).map_err(|m| format!("{}:{}: {m}", short(&j.file), j.line)).map(|_| ()) } else { Ok(()) } }
    });
    e().evals = ev; /* (one that took itself away in the middle of it: nothing to tell) */ if let Err(m) = r { if alive(i) { say(&m) } }
}
pub fn heard(i: Id, s: Atom) -> bool { ob(i).hands.iter().any(|h| h.0 == s) }

// ---------- JavaScript of a file ----------
fn made(j: &Js, src: String) -> Result<JSValue, String> { if let Some(f) = j.made.get() { return Ok(f) } e().count.1 += 1; let v = js::eval(&src, &format!("{}:{}", short(&j.file), j.line)).inspect_err(|m| say(&format!("{}:{}: {m}", short(&j.file), j.line)))?; let f = v.keep(); j.made.set(Some(f)); Ok(f) }
/// `font.features: { "tnum": 1 }`: an object, not a piece of script
fn bare(s: &str) -> bool { s.strip_prefix('{').is_some_and(|r| { let r = r.trim_start(); let q = r.chars().next(); matches!(q, Some('"' | '\'')) && r[1..].split_once(q.unwrap()).is_some_and(|x| x.1.trim_start().starts_with(':')) }) }
pub fn compile(j: &Js) -> Result<JSValue, String> { made(j, if j.func { format!("(function(){{with(this){{return ({}\n)}}}})", j.src) } else if j.stmt && bare(&j.src) { format!("(function(){{with(this){{return ({}\n)}}}})", j.src) } else if j.stmt { format!("(function(){{with(this){{return (function(){{{}\n}})()}}}})", j.src) } else { format!("(function(){{with(this){{return ({}\n)}}}})", j.src) }) }
fn compile_hand(j: &Js, names: &[String]) -> Result<JSValue, String> { made(j, if j.func { format!("(function(){{with(this){{return ({}\n)}}}})", j.src) } else { format!("(function(){{with(this){{return function({}){{{}\n}}}}}})", names.join(","), j.src) }) }
pub fn scope(i: Id, c: &Rc<Ctx>) -> JSValue { if let Some(s) = ob(i).scopes.iter().find(|s| Rc::ptr_eq(&s.0, c)) { return s.1 .0 } unsafe { let o = q::JS_NewObjectClass(js::cx(), js::SCOPE as _); q::JS_SetOpaque(o, Box::into_raw(Box::new((i, c.clone()))) as *mut c_void); ob(i).scopes.push((c.clone(), Jv(o))); o } }
unsafe extern "C" fn free_scope(_: *mut q::JSRuntime, v: JSValue) { let p = q::JS_GetOpaque(v, js::SCOPE) as *mut (Id, Rc<Ctx>); if !p.is_null() { drop(Box::from_raw(p)) } }
unsafe extern "C" fn free_group(_: *mut q::JSRuntime, _: JSValue) {}
/// a function written in QML
pub fn func(i: Id, k: usize) -> JSValue { let f = &ob(i).funcs[k]; if let Some(m) = &f.made { return m.0 } let (j, c) = (f.js.clone(), f.ctx.clone()); match compile(&j).and_then(|m| js::call(m, scope(i, &c), &[])) { Ok(v) => { let r = v.0; ob(i).funcs[k].made = Some(v); r } Err(m) => { say(&format!("{}:{}: {m}", short(&j.file), j.line)); js::UNDEF } } }

pub fn wrap(i: Id) -> JSValue { if !alive(i) { return q::JS_NULL } if let Some(j) = &ob(i).js { return j.clone().keep() } unsafe { let o = q::JS_NewObjectClass(js::cx(), js::OBJ as _); q::JS_SetOpaque(o, i as usize as *mut c_void); ob(i).js = Some(Jv(o)); q::JS_DupValue(js::cx(), o) } }
fn group(i: Id, a: Atom) -> JSValue { unsafe { let o = q::JS_NewObjectClass(js::cx(), js::GROUP as _); q::JS_SetOpaque(o, ((i as usize) << 32 | a as usize) as *mut c_void); o } }
/// does this object know the name at all
fn knows(i: Id, a: Atom) -> bool { let o = ob(i); o.find(a).is_some() || types::info(o.ty, a).is_some() || o.funcs.iter().any(|f| f.name == a) || o.sigs.iter().any(|s| s.0 == a) || types::method(o.ty, a) || types::is_group(o.ty, a) }
fn member(i: Id, a: Atom, bound: bool) -> Option<JSValue> {
    // (a function of a file with the name of something every item has, like smooth: the file's own counts)
    if !e().over.is_empty() && e().over.contains(&a) { if let Some(k) = ob(i).funcs.iter().rposition(|f| f.name == a) { return Some(unsafe { q::JS_DupValue(js::cx(), func(i, k)) }) } }
    if let Some(p) = cell(i, a) { let v = read(i, p); if matches!(v, V::U) && types::is_group(ob(i).ty, a) { return Some(group(i, a)) } return Some(js::to(&v)) }
    let o = ob(i); if let Some(k) = o.funcs.iter().rposition(|f| f.name == a) { return Some(unsafe { q::JS_DupValue(js::cx(), func(i, k)) }) }
    if o.sigs.iter().any(|s| s.0 == a) || types::is_signal(o.ty, a) { return Some(method(i, a, 1)) } if types::method(o.ty, a) { let _ = bound; return Some(method(i, a, 0)) } if types::is_group(o.ty, a) { return Some(group(i, a)) } None
}
fn method(i: Id, a: Atom, kind: c_int) -> JSValue { unsafe { let mut d = [js::int(i as i32), js::int(a as i32)]; q::JS_NewCFunctionData(js::cx(), Some(called), 0, kind, 2, d.as_mut_ptr()) } }
unsafe extern "C" fn called(_: *mut js::JSContext, _: JSValue, n: c_int, a: *mut JSValue, kind: c_int, d: *mut JSValue) -> JSValue { let (i, m) = (q::JS_VALUE_GET_INT(*d) as Id, q::JS_VALUE_GET_INT(*d.add(1)) as Atom); if !alive(i) { return js::UNDEF } let args = js::args(n, a); if kind == 1 { emit(i, m, args); js::UNDEF } else { types::call(i, m, args) } }

type Cx = *mut js::JSContext;
unsafe extern "C" fn obj_own(_: Cx, _: *mut q::JSPropertyDescriptor, _: JSValue, _: Atom) -> c_int { 0 }
unsafe extern "C" fn no_names(_: Cx, t: *mut *mut q::JSPropertyEnum, n: *mut u32, _: JSValue) -> c_int { *t = std::ptr::null_mut(); *n = 0; 0 }
unsafe extern "C" fn obj_has(_: Cx, o: JSValue, a: Atom) -> c_int { let p = js::opaque(o, js::OBJ); if p.is_null() { return 1 } let i = p as usize as Id; (alive(i) && knows(i, a)) as c_int }
unsafe extern "C" fn obj_get(_: Cx, o: JSValue, a: Atom, _: JSValue) -> JSValue { let i = js::opaque(o, js::OBJ) as usize as Id; if !alive(i) { return js::UNDEF } if let Some(v) = member(i, a, false) { return v } let n = name(a); if &*n == "toString" { return js::eval("(function(){return 'QObject'})", "").map(|v| v.keep()).unwrap_or(js::UNDEF) } crate::qt::odd(i, &n).unwrap_or_else(|| { miss(i, a); js::UNDEF }) }
/// RICE_RS_MISS=1 (for who works on the engine): what the QML asks for and this engine does not have, each once
fn miss(i: Id, a: Atom) { thread_local! { static ON: Option<RefCell<std::collections::HashSet<(types::T, Atom)>>> = std::env::var_os("RICE_RS_MISS").map(|_| Default::default()); } ON.with(|s| if let Some(s) = s { if s.borrow_mut().insert((ob(i).ty, a)) { eprintln!("miss: {:?}.{} {}", ob(i).ty, name(a), ob(i).what) } }) }
unsafe extern "C" fn obj_set(_: Cx, o: JSValue, a: Atom, v: JSValue, _: JSValue, _: c_int) -> c_int { let i = js::opaque(o, js::OBJ) as usize as Id; if !alive(i) { return 1 } if put(i, a, js::from(v)) { 1 } else { js::throw(&format!("no property {} on {}", name(a), ob(i).what)); -1 } }
fn joined(o: JSValue, a: Atom) -> (Id, Atom) { let p = unsafe { js::opaque(o, js::GROUP) } as usize; let (i, g) = ((p >> 32) as Id, p as u32); (i, types::join(g, a)) }
unsafe extern "C" fn grp_get(_: Cx, o: JSValue, a: Atom, _: JSValue) -> JSValue { let (i, n) = joined(o, a); if !alive(i) { return js::UNDEF } let v = get(i, n); if matches!(v, V::U) { miss(i, n) } js::to(&v) }
unsafe extern "C" fn grp_set(_: Cx, o: JSValue, a: Atom, v: JSValue, _: JSValue, _: c_int) -> c_int { let (i, n) = joined(o, a); put(i, n, js::from(v)); 1 }

/// a name in a piece of JavaScript: ids first, then the object itself, the root of its file, the model's data, and the same further out
fn place(i: Id, c: &Rc<Ctx>, a: Atom) -> Place {
    if types::is_attached(a) && alive(i) && types::visual(ob(i).ty) { return Place::Att(i) } if types::is_global(a) { return Place::No } if !alive(i) { return Place::Is(0) } let mut first = true; let mut c = Some(c);
    while let Some(x) = c {
        if let Some((_, o)) = x.ids.borrow().iter().find(|(n, _)| *n == a) { return Place::Is(*o) }
        if first && alive(i) && knows(i, a) { return Place::At(i) } first = false;
        let r = x.root.get(); if r != i && alive(r) && knows(r, a) { return Place::At(r) }
        let d = x.data.get(); if d != 0 && alive(d) && ob(d).find(a).is_some() { return Place::At(d) } c = x.up.as_ref()
    } Place::No
}
unsafe fn sc(o: JSValue) -> &'static (Id, Rc<Ctx>) { &*(js::opaque(o, js::SCOPE) as *const (Id, Rc<Ctx>)) }
unsafe extern "C" fn scope_own(_: Cx, _: *mut q::JSPropertyDescriptor, _: JSValue, _: Atom) -> c_int { 0 }
unsafe extern "C" fn scope_has(_: Cx, o: JSValue, a: Atom) -> c_int { let s = sc(o); let p = place(s.0, &s.1, a); e().last = (s as *const _ as usize, a, p); (p != Place::No) as c_int }
unsafe fn found(o: JSValue, a: Atom) -> Place { let s = sc(o); let l = e().last; if l.0 == s as *const _ as usize && l.1 == a { l.2 } else { place(s.0, &s.1, a) } }
unsafe extern "C" fn scope_get(_: Cx, o: JSValue, a: Atom, _: JSValue) -> JSValue { match found(o, a) { Place::Is(i) => wrap(i), Place::At(i) => member(i, a, true).unwrap_or(js::UNDEF), Place::Att(i) => crate::view::attached(i, &name(a)), Place::No => js::UNDEF } }
unsafe extern "C" fn scope_set(_: Cx, o: JSValue, a: Atom, v: JSValue, _: JSValue, _: c_int) -> c_int { match found(o, a) { Place::At(i) => { put(i, a, js::from(v)); 1 } Place::Is(0) => 1, _ => { js::throw(&format!("{} is not here", name(a))); -1 } } }

// ---------- making objects ----------
pub fn load(path: &str) -> Result<Rc<Src>, String> {
    if let Some(f) = e().files.get(path) { return Ok(f.clone()) }
    let t = std::fs::read_to_string(path).map_err(|m| format!("{path}: {m}"))?; let f = crate::qml::parse(path, &t)?;
    for (n, j) in &f.js { let t = std::fs::read_to_string(format!("{}/{j}", f.dir)).map_err(|m| format!("{j}: {m}"))?; let t = t.lines().filter(|l| !l.trim_start().starts_with(".pragma") && !l.trim_start().starts_with(".import")).collect::<Vec<_>>().join("\n"); let names = crate::qml::js_names(&t); let o = js::eval(&format!("(function(){{{t}\nreturn {{{}}}}})()", names.iter().map(|n| format!("get {n}(){{return {n}}}")).collect::<Vec<_>>().join(",")), j)?; js::set(js::eval("globalThis", "").unwrap().0, n, o.clone().keep()); types::global(at(n)) }
    let s = Rc::new(Src { f }); e().files.insert(path.to_string(), s.clone()); Ok(s)
}
enum Kind { Native(T), Part(Rc<Def>, Rc<Src>), File(Rc<Src>) }
fn kind(ty: &str, s: &Rc<Src>) -> Result<Kind, String> {
    if let Some(p) = s.f.parts.iter().find(|p| p.0 == ty) { return Ok(Kind::Part(p.1.clone(), s.clone())) }
    let (a, b) = ty.split_once('.').map(|(a, b)| (a, Some(b))).unwrap_or((ty, None)); let path = format!("{}/{a}.qml", s.f.dir);
    let there = match e().names.get(&path) { Some(b) => *b, None => { let b = std::path::Path::new(&path).exists(); e().names.insert(path.clone(), b); b } };
    if there { let f = load(&path)?; if let Some(b) = b { return f.f.parts.iter().find(|p| p.0 == b).map(|p| Kind::Part(p.1.clone(), f.clone())).ok_or(format!("no {ty}")) } return Ok(Kind::File(f)) }
    types::by_name(b.unwrap_or(a)).map(Kind::Native).ok_or_else(|| format!("{}: no type {ty}", s.f.path))
}
pub fn alloc(ty: T, ctx: &Rc<Ctx>, up: Id, what: &str) -> Id { let en = e(); let i = en.objs.len() as Id; en.objs.push(Some(Box::new(Obj { ty, up, kids: vec![], own: vec![], names: vec![], map: None, props: vec![], ctx: ctx.clone(), funcs: vec![], sigs: vec![], hands: vec![], scopes: vec![], js: None, dflt: None, done: false, anch: false, n: types::nat(ty), what: what.into(), memo: vec![] }))); if let Some(f) = en.fresh.last_mut() { f.push(i) } if types::is(ty, T::Window) { en.wins.push(i) } i }
fn build(d: &Rc<Def>, ctx: &Rc<Ctx>, up: Id) -> Result<Id, String> {
    if d.ty == "Component" { return Ok(component(d, ctx, up)) }
    let i = match kind(&d.ty, &ctx.file)? {
        Kind::Native(t) => { let i = alloc(t, ctx, up, &d.ty); if types::visual(t) && alive(up) { ob(i).up = up } i }
        Kind::Part(p, s) => { let c = Rc::new(Ctx { up: Some(ctx.clone()), ids: Default::default(), root: Cell::new(0), file: s, data: Cell::new(0) }); let i = build(&p, &c, up)?; c.root.set(i); ob(i).what = d.ty.as_str().into(); i }
        Kind::File(s) => { let c = Rc::new(Ctx { up: Some(ctx.clone()), ids: Default::default(), root: Cell::new(0), file: s.clone(), data: Cell::new(0) }); let i = build(&s.f.root, &c, up)?; c.root.set(i); ob(i).what = d.ty.as_str().into(); i }
    };
    apply(d, i, ctx, "")?; Ok(i)
}
fn is_handler(n: &str) -> Option<String> { let (pre, l) = n.rsplit_once('.').map(|(a, b)| (format!("{a}."), b)).unwrap_or((String::new(), n)); let r = l.strip_prefix("on")?; let c = r.chars().next()?; if !c.is_ascii_uppercase() { return None } Some(format!("{pre}{}{}", c.to_ascii_lowercase(), &r[1..])) }
fn lit(l: &Lit) -> V { match l { Lit::Num(n) => V::F(*n), Lit::Str(s) => V::S(s.as_str().into()), Lit::Bool(b) => V::B(*b) } }
/// what one description says about an object: its own properties, bindings, functions, handlers and children
fn apply(d: &Rc<Def>, i: Id, ctx: &Rc<Ctx>, pre: &str) -> Result<(), String> {
    if !d.id.is_empty() { ctx.ids.borrow_mut().push((at(&d.id), i)) } let dflt = ob(i).dflt;
    for x in &d.decls { let a = at(&x.name); if x.default { ob(i).dflt = Some(a) } if x.required && x.ty.is_empty() { continue }
        let ty = if x.list { Ty::List } else { types::ty_of(&x.ty) }; let mut p = Prop { val: types::zero(ty, &x.ty), ver: 0, fl: if x.readonly { RO } else { 0 }, ty, x: None };
        if types::info(ob(i).ty, a).is_some() { p.fl |= OWN }
        if x.ty == "alias" { if let Some(Val::Js(j)) = &x.init { p.fl |= ALIAS; p.x = Some(Box::new(Ext { alias: Some((j.clone(), ctx.clone())), ..Default::default() })) } match ob(i).find(a) { Some(o) => ob(i).props[o as usize] = p, None => { ob(i).push(a, p); } } continue }
        if let Some(o) = ob(i).find(a) { ob(i).props[o as usize] = p } else { ob(i).push(a, p); }
        if let Some(v) = &x.init { bind(i, a, v, ctx)? } }
    for (n, p) in &d.sigs { ob(i).sigs.push((at(n), p.clone())) }
    for (n, j) in &d.funcs { let a = at(n); if ob(i).ty == T::Connections { if let Some(s) = is_handler(n) { let c = scope_hand(j, i, ctx); let s = at(&s); ob(i).hands.push((s, c)); continue } } if types::info(ob(i).ty, a).is_some() && !e().over.contains(&a) { e().over.push(a) } ob(i).funcs.push(Func { name: a, js: j.clone(), ctx: ctx.clone(), made: None }) }
    for (n, v) in &d.binds {
        if ob(i).ty == T::ScriptAction && n == "script" { if let Val::Js(j) = v { handler(i, "@script", Hand::Js(j.clone(), ctx.clone())); continue } }
        if let Some(s) = is_handler(n) { if let Val::Js(j) = v { if !(ob(i).find(at(n)).is_some()) { handler(i, &s, Hand::Js(j.clone(), ctx.clone())); continue } } }
        let full = if pre.is_empty() { n.clone() } else { format!("{pre}.{n}") }; bind(i, at(&full), v, ctx)?
    }
    for (p, o) in &d.on { let b = build(o, ctx, i)?; ob(i).own.push(b); let a = at(p); let c = cell(i, a).ok_or_else(|| format!("{}:{}: no property {p}", ctx.file.f.path, d.line))?; match ob(b).ty { T::Behavior => { let (i, c) = real(i, c).and_then(|(i, c)| c.map(|c| (i, c))).unwrap_or((i, c)); ext(i, c).beh = b; pr(i, c).fl |= LIVE } _ => { let an = &mut ob(b).n; crate::anim::on(an, i, c); /* (it runs by itself, unless the file says when) */ if types::is(ob(b).ty, T::Animation) && ob(b).find(A().running).is_none() { put(b, A().running, V::B(true)); } } } }
    for k in &d.kids {
        if k.ty.chars().next().is_some_and(|c| c.is_ascii_lowercase()) && !k.ty.contains('.') { apply(k, i, ctx, &k.ty)?; continue }
        kid(i, dflt, k, ctx)?
    }
    Ok(())
}
fn scope_hand(j: &Rc<Js>, _: Id, ctx: &Rc<Ctx>) -> Hand { Hand::Js(j.clone(), ctx.clone()) }
/// a child goes to the default property of its parent
fn kid(i: Id, dflt: Option<Atom>, k: &Rc<Def>, ctx: &Rc<Ctx>) -> Result<(), String> {
    let mut to = i; let mut p = dflt;
    if let Some(a) = dflt { if let Some(c) = ob(i).find(a) { if pr(i, c).fl & ALIAS != 0 { let (j, cx) = { let x = ext(i, c).alias.as_ref().unwrap(); (x.0.clone(), x.1.clone()) }; let (id, rest) = j.src.split_once('.').unwrap_or((&j.src, "data")); if let Some(o) = lookup_id(&cx, at(id)) { to = o; if rest == "data" || rest == "children" { p = None } else { p = Some(at(rest)) } } } } }
    if let Some(a) = p { if to != i || ob(to).find(a).is_some() { let c = cell(to, a); if let Some(c) = c { let ty = pr(to, c).ty; if ty == Ty::Comp { let o = component(k, ctx, to); set_first(to, c, V::O(o)); return Ok(()) } let o = build(k, ctx, to)?; ob(to).own.push(o); if ty == Ty::List { let mut l = list(&pr(to, c).val); l.push(o); set_first(to, c, V::J(Jv(js::array(l.into_iter().map(wrap).collect())))) } else { set_first(to, c, V::O(o)) } return Ok(()) } } }
    let t = ob(to).ty; if let Some(a) = types::default_comp(t) { let o = component(k, ctx, to); ob(to).own.push(o); let c = cell(to, a).unwrap(); set_first(to, c, V::O(o)); return Ok(()) }
    let into = types::content(to); let o = build(k, ctx, into)?; adopt(into, o); Ok(())
}
pub fn list(v: &V) -> Vec<Id> { match v { V::J(j) if js::is_array(j.0) => (0..js::len(j.0)).map(|k| js::from(js::idx(j.0, k as u32).0).o()).filter(|i| *i != 0).collect(), V::O(i) => vec![*i], _ => vec![] } }
pub fn adopt(up: Id, o: Id) { ob(o).up = up; /* (a window that is written inside an item is still a window of its own) */ if types::visual(ob(o).ty) && types::visual(ob(up).ty) && !types::is(ob(o).ty, T::Window) { ob(up).kids.push(o); poke(up, A().kids) } else { ob(up).own.push(o) } }
fn set_first(i: Id, p: u16, v: V) { let ty = pr(i, p).ty; let v = types::conv(ty, v).unwrap_or(V::U); let pp = pr(i, p); pp.fl |= EXPL; if let Some(x) = pp.x.as_mut() { x.bind = None; if x.nat.is_some() { x.base = Some(v); pp.fl |= DIRTY; return } if x.beh != 0 { x.goal = Some(v.clone()) } } pp.fl &= !(DIRTY | NEW); pp.val = v; if pp.fl & WATCH != 0 { e().fire.push_back((i, p)) } }
pub fn component(d: &Rc<Def>, ctx: &Rc<Ctx>, up: Id) -> Id { if d.ty == "Component" { let o = alloc(T::Component, ctx, up, "Component"); if !d.id.is_empty() { ctx.ids.borrow_mut().push((at(&d.id), o)) } if let Some(k) = d.kids.first() { ob(o).n = types::Nat::Comp(k.clone(), ctx.clone()) } return o } let o = alloc(T::Component, ctx, up, "Component"); ob(o).n = types::Nat::Comp(d.clone(), ctx.clone()); o }
fn bind(i: Id, a: Atom, v: &Val, ctx: &Rc<Ctx>) -> Result<(), String> {
    let a = own_name(i, a); let Some(p) = cell(i, a) else { let n = name(a);
        // easing.type, where easing is another name for the easing of something in there
        if let Some((g, r)) = n.split_once('.') { if let Some(c) = ob(i).find(at(g)).filter(|c| pr(i, *c).fl & ALIAS != 0) { let (j, cx) = { let x = ext(i, c).alias.as_ref().unwrap(); (x.0.clone(), x.1.clone()) }; if !j.src.contains('.') { if let Some(o) = lookup_id(&cx, at(j.src.trim())) { return bind(o, at(r), v, ctx) } } if let Some((o, q)) = j.src.split_once('.') { if let Some(o) = lookup_id(&cx, at(o)) { if let Val::Js(j) = v { if let Some(c) = cell(o, at(&format!("{q}.{r}"))) { if let Ok(f) = compile(j).and_then(|f| js::call(f, scope(i, ctx), &[])) { set_first(o, c, js::from(f.0)) } return Ok(()) } } else if let Some(c) = cell(o, at(&format!("{q}.{r}"))) { if let Val::Lit(l) = v { set_first(o, c, lit(l)) } return Ok(()) } } } } } if !types::ignored(&n) { say(&format!("{}: {} has no property {n}", short(&ctx.file.f.path), ob(i).what)) } return Ok(()) };
    let (i, p) = match real(i, p) { Some((o, Some(p))) => (o, p), _ => (i, p) }; let ty = pr(i, p).ty;
    match v {
        Val::Lit(l) => set_first(i, p, lit(l)),
        Val::Js(j) => { let x = ext(i, p); x.bind = Some(Bind::Js(j.clone(), ctx.clone())); x.serial += 1; let pp = pr(i, p); pp.fl |= DIRTY | EXPL | NEW; if j.stmt || pp.fl & (WATCH | HAND) != 0 { pp.fl |= LIVE } }
        Val::Obj(o) => { let id = if ty == Ty::Comp { component(o, ctx, i) } else { build(o, ctx, i)? }; if types::visual(ob(id).ty) && !types::visual(ob(i).ty) { ob(id).up = 0 } ob(i).own.push(id); set_first(i, p, V::O(id)) }
        Val::List(l) if types::visual(ob(i).ty) && pr(i, p).x.as_ref().is_some_and(|x| x.nat.is_some()) && matches!(&*name(a_of(i, p)), "data" | "children" | "resources") => { let into = types::content(i); for o in l { let id = build(o, ctx, into)?; adopt(into, id) } }
        Val::List(l) => { let mut v = vec![]; for o in l { let id = build(o, ctx, i)?; ob(i).own.push(id); v.push(wrap(id)) } set_first(i, p, V::J(Jv(js::array(v)))) }
    } Ok(())
}
fn a_of(i: Id, p: u16) -> Atom { ob(i).names[p as usize] }
/// what to do on a signal, or when a property changes
pub fn handler(i: Id, s: &str, h: Hand) { let a = at(s); let mut i = i; if let Some(p) = s.strip_suffix("Changed") { if let Some(c) = cell(i, at(p)) { let (o, c) = real(i, c).and_then(|(o, c)| c.map(|c| (o, c))).unwrap_or((i, c)); if o != i { if let Hand::Js(j, cx) = &h { let mk = compile_hand(j, &[]).ok().and_then(|m| js::call(m, scope(i, cx), &[]).ok()); if let Some(f) = mk { let real = ob(o).names[c as usize]; listen(o, c); ob(o).hands.push((changed_name(real), Hand::Fn(i, f))); } return } } listen(i, c); i = o } } ob(i).hands.push((a, h)) }
pub fn listen(i: Id, p: u16) { if ob(i).done && pr(i, p).fl & (DIRTY | MAYBE) != 0 { read_untracked(i, p); } let pp = pr(i, p); pp.fl |= HAND | LIVE; if pp.fl & (DIRTY | MAYBE) != 0 { e().queue.push_back((i, p)) } }

thread_local! { static HOMES: RefCell<HashMap<Id, Id>> = RefCell::new(HashMap::new()); }
/// `parent: other`: it is drawn there from now on; it still belongs to what it was made in, and goes when that goes
pub fn reparent(i: Id, to: Id) {
    let from = ob(i).up; if from == to { return } let mut p = to; while p != 0 && alive(p) { if p == i { return say("an item in itself") } p = ob(p).up } if to != 0 && !types::visual(ob(to).ty) { return } let to = if to != 0 { types::content(to) } else { 0 }; if from == to { return }
    let home = HOMES.with(|h| h.borrow().get(&i).copied()).unwrap_or_else(|| { HOMES.with(|h| h.borrow_mut().insert(i, from)); from });
    if alive(from) { let u = ob(from); u.kids.retain(|k| *k != i); u.own.retain(|k| *k != i); poke(from, A().kids) } if alive(home) && !ob(home).own.contains(&i) { ob(home).own.push(i) } ob(i).up = to; if to != 0 { if home == to { ob(home).own.retain(|k| *k != i) } ob(to).kids.push(i); poke(to, A().kids) }
    fn all(i: Id) { cell(i, A().parent); cell(i, A().visible); touched(i); for k in ob(i).kids.clone() { if alive(k) { all(k) } } } all(i); e().redraw = true
}

/// makes a tree and brings it to life
pub fn make(d: &Rc<Def>, ctx: &Rc<Ctx>, up: Id, first: impl FnOnce(Id)) -> Result<Id, String> {
    e().fresh.push(vec![]); let r = quiet(|| build(d, ctx, up)); let v = e().fresh.pop().unwrap(); let i = match r { Ok(i) => i, Err(m) => { say(&m); return Err(m) } }; if ctx.root.get() == 0 { ctx.root.set(i) }
    if alive(up) && ob(i).up == up && !ob(up).kids.contains(&i) && !ob(up).own.contains(&i) { adopt(up, i) }
    first(i); let ev = std::mem::take(&mut e().evals);
    // everything somebody listens to is worked out now; the rest when it is needed
    for &o in &v { if !alive(o) { continue } for p in 0..ob(o).props.len() { let pp = &ob(o).props[p]; if pp.fl & LIVE != 0 && pp.fl & DIRTY != 0 { e().queue.push_back((o, p as u16)) } else if pp.fl & HAND != 0 && pp.x.as_ref().is_some_and(|x| x.nat.is_some()) { e().queue.push_back((o, p as u16)) } } if ob(o).ty == T::Connections { crate::io::connect(o) } }
    flush(); for &o in &v { if alive(o) { ob(o).done = true; quiet(|| types::ready(o)) } } flush();
    let c = at("Component.completed"); for &o in v.iter().rev() { if alive(o) && heard(o, c) { emit(o, c, &[]) } } e().evals = ev; Ok(i)
}
pub fn new_ctx(up: &Rc<Ctx>, data: Id) -> Rc<Ctx> { Rc::new(Ctx { up: Some(up.clone()), ids: Default::default(), root: Cell::new(0), file: up.file.clone(), data: Cell::new(data) }) }
/// one more of a Component; `data`: an object with what the model says about it
pub fn spawn(comp: Id, up: Id, data: Id, first: impl FnOnce(Id)) -> Option<Id> { if !alive(comp) { return None } let types::Nat::Comp(d, c) = &ob(comp).n else { return None }; let (d, c) = (d.clone(), new_ctx(c, data)); if !d.id.is_empty() {} let i = make(&d, &c, up, |i| { c.root.set(i); if data != 0 { ob(i).own.push(data); for k in 0..ob(data).names.len() { let (a, v) = (ob(data).names[k], ob(data).props[k].val.clone()); if ob(i).find(a).is_some() { let p = ob(i).find(a).unwrap(); if pr(i, p).fl & EXPL == 0 { set_first(i, p, v) } } } } first(i) }).ok()?; Some(i) }
/// a file as a component
pub fn file_comp(path: &str, up: Option<Rc<Ctx>>) -> Result<Id, String> { let s = load(path)?; let c = Rc::new(Ctx { up, ids: Default::default(), root: Cell::new(0), file: s.clone(), data: Cell::new(0) }); let o = alloc(T::Component, &c, 0, "Component"); ob(o).n = types::Nat::Comp(s.f.root.clone(), c); Ok(o) }
/// the one object of a file with `pragma Singleton`
pub fn single(n: &str) -> Id { if let Some(i) = e().singles.get(n) { return *i } let path = format!("{}/{n}.qml", e().dir); let s = match load(&path) { Ok(s) => s, Err(m) => { say(&m); return 0 } }; let c = Rc::new(Ctx { up: None, ids: Default::default(), root: Cell::new(0), file: s.clone(), data: Cell::new(0) });
    e().singles.insert(n.to_string(), 0); let c2 = c.clone(); let nn = n.to_string(); let ev = std::mem::take(&mut e().evals); let (qq, ff) = (std::mem::take(&mut e().queue), std::mem::take(&mut e().fire)); let r = make(&s.f.root, &c, 0, move |i| { c2.root.set(i); e().singles.insert(nn, i); }); let en = e(); for x in qq.into_iter().rev() { en.queue.push_front(x) } for x in ff.into_iter().rev() { en.fire.push_front(x) } en.evals = ev; r.unwrap_or(0) }

pub fn kill(i: Id) {
    if !alive(i) { return } e().stamp += 1; let c = at("Component.destruction"); if heard(i, c) { emit(i, c, &[]) } if !alive(i) { return }
    if let Some(h) = HOMES.with(|h| h.borrow_mut().remove(&i)) { if alive(h) { ob(h).own.retain(|k| *k != i) } }
    let up = ob(i).up; if alive(up) { let u = ob(up); let n = u.kids.len(); u.kids.retain(|k| *k != i); u.own.retain(|k| *k != i); if u.kids.len() != n { poke(up, A().kids) } }
    ob(i).up = 0; for k in std::mem::take(&mut ob(i).kids) { ob(k).up = 0; /* (one that only was drawn here) */ if HOMES.with(|h| h.borrow().get(&k).is_some_and(|h| *h != i && alive(*h))) { continue } kill(k) } if !alive(i) { return } for k in std::mem::take(&mut ob(i).own) { if alive(k) { ob(k).up = 0; kill(k) } } if !alive(i) { return } types::gone(i); if types::is(ob(i).ty, T::Window) { e().wins.retain(|w| *w != i) }
    for f in &ob(i).funcs { if let Some(m) = &f.made { crate::io::forget(m) } }
    let o = e().objs[i as usize].take(); e().redraw = true; drop(o)
}
