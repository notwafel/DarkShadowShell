//! QuickJS, and how values go in and out of it.
use rquickjs_sys as q;
use std::{cell::RefCell, collections::HashMap, ffi::{c_char, c_int, c_void, CString}, rc::Rc};
pub use q::{JSAtom as Atom, JSContext, JSValue};

pub static mut CTX: *mut JSContext = std::ptr::null_mut();
pub static mut RT: *mut q::JSRuntime = std::ptr::null_mut();
#[inline] pub fn cx() -> *mut JSContext { unsafe { CTX } }
pub const UNDEF: JSValue = q::JS_UNDEFINED;

/// a JavaScript value we hold on to
pub struct Jv(pub JSValue);
impl Clone for Jv { fn clone(&self) -> Self { unsafe { Jv(q::JS_DupValue(cx(), self.0)) } } }
impl Drop for Jv { fn drop(&mut self) { unsafe { q::JS_FreeValue(cx(), self.0) } } }
pub type Id = u32;
#[derive(Clone)]
pub enum V { U, N, B(bool), F(f64), S(Rc<str>), C([f32; 4]), O(Id), A(Id, u8), J(Jv) }
impl V {
    pub fn f(&self) -> f64 { match self { V::F(v) => *v, V::B(b) => *b as i32 as f64, V::S(s) => s.trim().parse().unwrap_or(f64::NAN), V::N => 0.0, V::J(j) => { let mut d = 0.0; unsafe { q::JS_ToFloat64(cx(), &mut d, j.0); } d } _ => f64::NAN } }
    pub fn num(&self) -> f64 { let v = self.f(); if v.is_finite() { v } else { 0.0 } }
    pub fn b(&self) -> bool { match self { V::U | V::N => false, V::B(b) => *b, V::F(v) => *v != 0.0 && !v.is_nan(), V::S(s) => !s.is_empty(), _ => true } }
    pub fn s(&self) -> Rc<str> { match self { V::S(s) => s.clone(), V::U => "".into(), V::N => "".into(), V::F(v) => num_text(*v).into(), V::B(b) => if *b { "true".into() } else { "false".into() }, V::C(c) => color_text(*c).into(), V::J(j) => to_text(j.0).into(), V::O(_) | V::A(..) => "[object Object]".into() } }
    pub fn o(&self) -> Id { if let V::O(i) = self { *i } else { 0 } }
    pub fn same(&self, o: &V) -> bool { match (self, o) { (V::U, V::U) | (V::N, V::N) => true, (V::B(a), V::B(b)) => a == b, (V::F(a), V::F(b)) => a == b || (a.is_nan() && b.is_nan()), (V::S(a), V::S(b)) => a == b, (V::C(a), V::C(b)) => a == b, (V::O(a), V::O(b)) => a == b, (V::A(a, x), V::A(b, y)) => a == b && x == y, _ => false } }
}
pub fn num_text(v: f64) -> String { if v == v.trunc() && v.abs() < 1e15 { format!("{}", v as i64) } else { to_text(q::JS_NewFloat64(v)) } }
pub fn color_text(c: [f32; 4]) -> String { let h = |v: f32| (v.clamp(0.0, 1.0) * 255.0).round() as u8; if h(c[3]) == 255 { format!("#{:02x}{:02x}{:02x}", h(c[0]), h(c[1]), h(c[2])) } else { format!("#{:02x}{:02x}{:02x}{:02x}", h(c[3]), h(c[0]), h(c[1]), h(c[2])) } }
pub fn to_text(v: JSValue) -> String { unsafe { let mut n = 0usize; let p = q::JS_ToCStringLen(cx(), &mut n, v); if p.is_null() { let e = q::JS_GetException(cx()); q::JS_FreeValue(cx(), e); return String::new() } let s = String::from_utf8_lossy(std::slice::from_raw_parts(p as *const u8, n)).into_owned(); q::JS_FreeCString(cx(), p); s } }
pub fn text(s: &str) -> JSValue { unsafe { q::JS_NewStringLen(cx(), s.as_ptr() as *const c_char, s.len() as _) } }

thread_local! { static ATOMS: RefCell<HashMap<Rc<str>, Atom>> = RefCell::new(HashMap::new()); static NAMES: RefCell<HashMap<Atom, Rc<str>>> = RefCell::new(HashMap::new()); }
pub fn at(s: &str) -> Atom { ATOMS.with(|a| { if let Some(x) = a.borrow().get(s) { return *x } let x = unsafe { q::JS_NewAtomLen(cx(), s.as_ptr() as *const c_char, s.len() as _) }; let r: Rc<str> = s.into(); a.borrow_mut().insert(r.clone(), x); NAMES.with(|n| n.borrow_mut().insert(x, r)); x }) }
pub fn name(a: Atom) -> Rc<str> { NAMES.with(|n| { if let Some(s) = n.borrow().get(&a) { return s.clone() } let v = Jv(unsafe { q::JS_AtomToString(cx(), a) }); let s: Rc<str> = to_text(v.0).into(); unsafe { q::JS_DupAtom(cx(), a); } n.borrow_mut().insert(a, s.clone()); s }) }

/// runs a piece of text; Err is what JavaScript said
pub fn eval(src: &str, file: &str) -> Result<Jv, String> { unsafe { let s = CString::new(src.replace('\0', "")).unwrap(); let f = CString::new(file).unwrap(); let v = q::JS_Eval(cx(), s.as_ptr(), s.as_bytes().len() as _, f.as_ptr(), 0); if q::JS_IsException(v) { Err(error()) } else { Ok(Jv(v)) } } }
pub fn error() -> String { unsafe { let e = Jv(q::JS_GetException(cx())); let mut s = to_text(e.0); if q::JS_IsObject(e.0) { let st = Jv(q::JS_GetPropertyStr(cx(), e.0, c"stack".as_ptr())); if q::JS_IsString(st.0) { let t = to_text(st.0); if let Some(l) = t.lines().next() { s += " "; s += l.trim() } } } s } }
pub fn call(f: JSValue, this: JSValue, args: &[JSValue]) -> Result<Jv, String> { unsafe { let v = q::JS_Call(cx(), f, this, args.len() as c_int, args.as_ptr() as *mut JSValue); if q::JS_IsException(v) { Err(error()) } else { Ok(Jv(v)) } } }
pub fn is_fn(v: JSValue) -> bool { unsafe { q::JS_IsFunction(cx(), v) as i32 != 0 } }
pub fn is_array(v: JSValue) -> bool { unsafe { q::JS_IsObject(v) && q::JS_IsArray(v) as i32 != 0 } }
pub fn get(o: JSValue, a: Atom) -> Jv { unsafe { let v = q::JS_GetProperty(cx(), o, a); if q::JS_IsException(v) { let _ = error(); return Jv(UNDEF) } Jv(v) } }
pub fn gets(o: JSValue, k: &str) -> Jv { get(o, at(k)) }
pub fn idx(o: JSValue, i: u32) -> Jv { unsafe { let v = q::JS_GetPropertyUint32(cx(), o, i); if q::JS_IsException(v) { let _ = error(); return Jv(UNDEF) } Jv(v) } }
pub fn len(o: JSValue) -> usize { let l = gets(o, "length"); from(l.0).num().max(0.0) as usize }
pub fn set(o: JSValue, k: &str, v: JSValue) { unsafe { q::JS_SetPropertyStr(cx(), o, CString::new(k).unwrap().as_ptr(), v); } }
pub fn obj() -> JSValue { unsafe { q::JS_NewObject(cx()) } }
pub fn array(v: Vec<JSValue>) -> JSValue { unsafe { let a = q::JS_NewArray(cx()); for (i, x) in v.into_iter().enumerate() { q::JS_SetPropertyUint32(cx(), a, i as u32, x); } a } }
pub fn throw(s: &str) -> JSValue { unsafe { let c = CString::new(s.replace('%', "%%")).unwrap(); q::JS_ThrowTypeError(cx(), c.as_ptr()) } }
pub type Cfn = unsafe extern "C" fn(*mut JSContext, JSValue, c_int, *mut JSValue) -> JSValue;
pub fn def(o: JSValue, k: &str, n: i32, f: Cfn) { unsafe { let c = CString::new(k).unwrap(); #[allow(clippy::missing_transmute_annotations)] let v = q::JS_NewCFunction2(cx(), Some(std::mem::transmute(f)), c.as_ptr(), n, q::JSCFunctionEnum_JS_CFUNC_generic, 0); q::JS_SetPropertyStr(cx(), o, c.as_ptr(), v); } }
/// what a native function was called with
pub unsafe fn args<'a>(n: c_int, a: *mut JSValue) -> &'a [JSValue] { if n <= 0 { &[] } else { std::slice::from_raw_parts(a, n as usize) } }
pub fn arg(a: &[JSValue], i: usize) -> V { a.get(i).map(|v| from(*v)).unwrap_or(V::U) }

// ---------- the classes: an object of ours, a group of its properties (font., anchors.), a scope, a color, an anchor line ----------
pub static mut OBJ: q::JSClassID = 0; pub static mut GROUP: q::JSClassID = 0; pub static mut SCOPE: q::JSClassID = 0; pub static mut COLOR: q::JSClassID = 0; pub static mut LINE: q::JSClassID = 0;
pub unsafe fn opaque(v: JSValue, c: q::JSClassID) -> *mut c_void { q::JS_GetOpaque(v, c) }
pub fn class(slot: *mut q::JSClassID, nm: &std::ffi::CStr, fin: q::JSClassFinalizer, ex: Option<q::JSClassExoticMethods>) { unsafe { q::JS_NewClassID(RT, slot); let e = ex.map(|e| Box::into_raw(Box::new(e))).unwrap_or(std::ptr::null_mut()); let d = Box::into_raw(Box::new(q::JSClassDef { class_name: nm.as_ptr(), finalizer: fin, gc_mark: None, call: None, exotic: e })); q::JS_NewClass(RT, *slot, d); let p = q::JS_NewObject(cx()); q::JS_SetClassProto(cx(), *slot, p); } }
pub fn color(c: [f32; 4]) -> JSValue { unsafe { let o = q::JS_NewObjectClass(cx(), COLOR as _); q::JS_SetOpaque(o, Box::into_raw(Box::new(c)) as *mut c_void); o } }

pub fn from(v: JSValue) -> V { unsafe {
    let t = q::JS_VALUE_GET_TAG(v) as i32;
    if t == q::JS_TAG_INT as i32 { return V::F(q::JS_VALUE_GET_INT(v) as f64) } if t == q::JS_TAG_BOOL as i32 { return V::B(q::JS_VALUE_GET_BOOL(v)) } if t == q::JS_TAG_UNDEFINED as i32 || t == q::JS_TAG_UNINITIALIZED as i32 || t == q::JS_TAG_EXCEPTION as i32 { return V::U } if t == q::JS_TAG_NULL as i32 { return V::N }
    if q::JS_IsNumber(v) { let mut d = 0.0; q::JS_ToFloat64(cx(), &mut d, v); return V::F(d) } if q::JS_IsString(v) { return V::S(to_text(v).into()) }
    if q::JS_IsObject(v) {
        let p = opaque(v, OBJ); if !p.is_null() { let id = p as usize as Id; return if crate::eng::alive(id) { V::O(id) } else { V::N } }
        let p = opaque(v, COLOR) as *const [f32; 4]; if !p.is_null() { return V::C(*p) } let p = opaque(v, LINE) as usize; if p != 0 { return V::A((p >> 8) as Id, (p & 255) as u8) }
    }
    V::J(Jv(q::JS_DupValue(cx(), v)))
} }
pub fn to(v: &V) -> JSValue { match v { V::U => UNDEF, V::N => q::JS_NULL, V::B(b) => if *b { q::JS_TRUE } else { q::JS_FALSE }, V::F(f) => q::JS_NewFloat64(*f), V::S(s) => text(s), V::C(c) => color(*c), V::O(i) => crate::eng::wrap(*i), V::A(i, e) => unsafe { let o = q::JS_NewObjectClass(cx(), LINE as _); q::JS_SetOpaque(o, ((*i as usize) << 8 | *e as usize) as *mut c_void); o }, V::J(j) => j.clone().keep() } }
impl Jv { pub fn keep(self) -> JSValue { let v = self.0; std::mem::forget(self); v } }
unsafe extern "C" fn color_free(_: *mut q::JSRuntime, v: JSValue) { let p = q::JS_GetOpaque(v, COLOR) as *mut [f32; 4]; if !p.is_null() { drop(Box::from_raw(p)) } }
pub fn start() { unsafe { RT = q::JS_NewRuntime(); q::JS_SetMaxStackSize(RT, 6 << 20); q::JS_SetGCThreshold(RT, 6 << 20); CTX = q::JS_NewContext(RT); class(&raw mut COLOR, c"color", Some(color_free), None); class(&raw mut LINE, c"line", None, None); } }
pub fn gc() { unsafe { q::JS_RunGC(RT) } }
pub fn int(v: i32) -> JSValue { q::JS_MKVAL(q::JS_TAG_INT, v) }
