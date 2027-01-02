//! The lock screen (ext-session-lock): WlSessionLock asks the compositor for it, every screen gets a window of its own. If this
//! program should ever end without unlocking, the session stays locked: that is the compositor's promise, not ours.
use super::*;
use smithay_client_toolkit::{reexports::client::protocol::wl_output::WlOutput, session_lock::{SessionLock, SessionLockHandler, SessionLockState, SessionLockSurface, SessionLockSurfaceConfigure}};
use std::cell::RefCell;
#[derive(Default)]
pub struct Locks { pub state: Option<SessionLockState>, pub now: Option<SessionLock>, of: Id, faces: Vec<(WlOutput, Id)>, /// the compositor said no, or it ended without us
    no: bool }
thread_local! { static ALL: RefCell<Vec<Id>> = const { RefCell::new(vec![]) }; }
pub fn born(i: Id) { ALL.with(|v| v.borrow_mut().push(i)) }
impl App {
    pub fn lock_do(&mut self, qh: &QueueHandle<Self>) {
        let Some(l) = ALL.with(|v| { let mut v = v.borrow_mut(); v.retain(|i| alive(*i)); v.first().copied() }) else { return }; let on = yes(l, at("locked"));
        if !on { self.locks.no = false; if let Some(k) = self.locks.now.take() { /* (first open, then take the windows away: the other way round would show a blank screen) */ if k.is_locked() { k.unlock() } for (_, w) in std::mem::take(&mut self.locks.faces) { eng::kill(w) } put(l, at("secure"), V::B(false)); eng::flush() } return }
        if self.locks.no { return }
        // the windows are made and drawn once before the screen is asked for: from that moment on it is black until they are there
        let first = self.locks.now.is_none(); if first && self.locks.state.is_none() { return }
        let here: Vec<WlOutput> = self.out.outputs().collect(); let gone: Vec<Id> = self.locks.faces.iter().filter(|f| !here.contains(&f.0)).map(|f| f.1).collect(); self.locks.faces.retain(|f| here.contains(&f.0)); for w in gone { eng::kill(w) }
        for o in here { if self.locks.faces.iter().any(|f| f.0 == o) { continue } let Some(name) = self.out.info(&o).and_then(|i| i.name) else { continue }; let Some(s) = self.screens.iter().find(|s| *js::from(js::gets(s.1.0, "name").0).s() == *name).map(|s| s.1.clone()) else { continue };
            let c = peek(l, at("surface")).o(); let Some(w) = eng::spawn(c, l, 0, |w| { put(w, at("screen"), V::J(s)); }) else { self.locks.no = true; return }; self.locks.faces.push((o.clone(), w)); eng::flush();
            if first { if let Some((w_, h_, k)) = self.out.info(&o).and_then(|i| { let m = i.modes.iter().find(|m| m.current).map(|m| (m.dimensions.0 / i.scale_factor, m.dimensions.1 / i.scale_factor)); i.logical_size.or(m).map(|s| (s.0, s.1, i.scale_factor)) }) { if w_ > 0 && h_ > 0 && alive(w) { put(w, A().width, V::F(w_ as f64)); put(w, A().height, V::F(h_ as f64)); eng::flush(); draw::turn_begins(); let mut c = Canvas::default(); draw::frame(w, &mut c, w_ as f64, h_ as f64, k as f32) } } } }
        if first { let Some(st) = &self.locks.state else { return }; match st.lock(qh) { Ok(k) => { self.locks.now = Some(k); self.locks.of = l } Err(e) => { eng::say(&format!("[lock] this compositor cannot lock: {e}")); self.locks.no = true; for (_, w) in std::mem::take(&mut self.locks.faces) { eng::kill(w) } } } }
    }
    /// the surface of one of its windows
    pub fn lock_face(&self, win: Id, sf: &WlSurface, qh: &QueueHandle<Self>) -> Option<SessionLockSurface> { let o = self.locks.faces.iter().find(|f| f.1 == win)?; Some(self.locks.now.as_ref()?.create_lock_surface(sf.clone(), &o.0, qh)) }
    pub fn locked_now(&self) -> bool { self.locks.now.as_ref().is_some_and(|k| k.is_locked()) }
}
impl SessionLockHandler for App {
    fn locked(&mut self, _: &Connection, _: &QueueHandle<Self>, _: SessionLock) { let l = self.locks.of; if alive(l) { put(l, at("secure"), V::B(true)); eng::flush() } }
    fn finished(&mut self, _: &Connection, _: &QueueHandle<Self>, _: SessionLock) { eng::say("[lock] the compositor ended the lock"); let l = self.locks.of; self.locks.no = true; self.locks.now = None; for (_, w) in std::mem::take(&mut self.locks.faces) { eng::kill(w) } if alive(l) { put(l, at("secure"), V::B(false)); eng::flush() } }
    fn configure(&mut self, _: &Connection, _: &QueueHandle<Self>, s: SessionLockSurface, c: SessionLockSurfaceConfigure, _: u32) { if let Some(k) = self.surf.iter().position(|x| x.sf == *s.wl_surface()) { self.sized(k, c.new_size.0, c.new_size.1) } }
}
