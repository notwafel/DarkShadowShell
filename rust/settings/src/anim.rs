//! Motion: Qt's own curves and springs, so everything moves like in the Quickshell version.
use std::collections::HashMap;
use crate::gfx::C;

#[derive(Clone, Copy, Debug)]
pub enum Ease { Lin, OutCubic, InCubic, InOutCubic, InOutSine, OutBack(f32), Bez([f32; 4]) }
pub const DECEL: Ease = Ease::Bez([0.05, 0.7, 0.1, 1.0]);
pub const ACCEL: Ease = Ease::Bez([0.3, 0.0, 0.8, 0.15]);
pub const EMPH: Ease = Ease::Bez([0.2, 0.0, 0.0, 1.0]);
pub fn ease(e: Ease, t: f32) -> f32 {
    let t = t.clamp(0.0, 1.0);
    match e {
        Ease::Lin => t, Ease::OutCubic => { let p = t - 1.0; p * p * p + 1.0 } Ease::InCubic => t * t * t,
        Ease::InOutCubic => if t < 0.5 { 4.0 * t * t * t } else { let p = 2.0 * t - 2.0; 0.5 * p * p * p + 1.0 },
        Ease::InOutSine => -0.5 * ((std::f32::consts::PI * t).cos() - 1.0),
        Ease::OutBack(s) => { let p = t - 1.0; p * p * ((s + 1.0) * p + s) + 1.0 }
        Ease::Bez([x1, y1, x2, y2]) => { let f = |a: f32, b: f32, u: f32| { let v = 1.0 - u; 3.0 * v * v * u * a + 3.0 * v * u * u * b + u * u * u }; let (mut lo, mut hi) = (0.0, 1.0);
            for _ in 0..22 { let m = (lo + hi) / 2.0; if f(x1, x2, m) < t { lo = m } else { hi = m } } f(y1, y2, (lo + hi) / 2.0) }
    }
}
struct A { from: C, to: C, t0: f64, ms: f32, e: Ease, seen: u32 }
struct S { v: f32, sp: f32, at: f64, seen: u32 }
#[derive(Default)]
pub struct Anims { m: HashMap<u64, A>, s: HashMap<u64, S>, pub now: f64, pub busy: bool, frame: u32 }
impl Anims {
    pub fn begin(&mut self, now: f64) { self.now = now; self.busy = false; self.frame += 1; if self.frame % 240 == 0 { let f = self.frame; self.m.retain(|_, a| f - a.seen < 240); self.s.retain(|_, a| f - a.seen < 240) } }
    fn at(&self, a: &A) -> C { if a.ms <= 0.0 { return a.to } let k = ease(a.e, ((self.now - a.t0) * 1000.0) as f32 / a.ms); std::array::from_fn(|i| a.from[i] + (a.to[i] - a.from[i]) * k) }
    /// a color that glides to the new one
    pub fn col(&mut self, id: u64, to: C, ms: f32, e: Ease) -> C {
        let f = self.frame;
        let v = match self.m.get(&id) { None => { self.m.insert(id, A { from: to, to, t0: self.now, ms: 0.0, e, seen: f }); return to } Some(a) => self.at(a) };
        let now = self.now; let a = self.m.get_mut(&id).unwrap();
        // it was not on the screen a moment ago: it is simply there
        if f - a.seen > 1 && f - a.seen < u32::MAX / 2 { *a = A { from: to, to, t0: now, ms: 0.0, e, seen: f }; return to }
        a.seen = f;
        if a.to != to { *a = A { from: v, to, t0: now, ms, e, seen: f }; self.busy = true; return v }
        if ((now - a.t0) * 1000.0) < a.ms as f64 { self.busy = true }
        v
    }
    pub fn to(&mut self, id: u64, to: f32, ms: f32, e: Ease) -> f32 { self.col(id, [to, 0.0, 0.0, 0.0], ms, e)[0] }
    /// begin at `from` now, whatever it was
    pub fn play(&mut self, id: u64, from: f32, to: f32, ms: f32, e: Ease) { let f = self.frame; self.m.insert(id, A { from: [from, 0.0, 0.0, 0.0], to: [to, 0.0, 0.0, 0.0], t0: self.now, ms, e, seen: f }); self.busy = true }
    pub fn played(&mut self, id: u64, idle: f32) -> f32 { let f = self.frame; let now = self.now; match self.m.get_mut(&id) { None => idle, Some(a) => { a.seen = f; if ((now - a.t0) * 1000.0) < a.ms as f64 { self.busy = true } let a = &self.m[&id]; self.at(a)[0] } } }
    pub fn jump(&mut self, id: u64, v: f32) -> f32 { let f = self.frame; self.m.insert(id, A { from: [v, 0.0, 0.0, 0.0], to: [v, 0.0, 0.0, 0.0], t0: self.now, ms: 0.0, e: Ease::Lin, seen: f }); v }
    /// Qt's SpringAnimation: steps of 16 ms
    pub fn spring(&mut self, id: u64, to: f32, spring: f32, damping: f32, eps: f32) -> f32 {
        let (f, now) = (self.frame, self.now); let s = self.s.entry(id).or_insert(S { v: to, sp: 0.0, at: now, seen: f }); s.seen = f;
        if (s.v - to).abs() <= eps && s.sp.abs() <= eps { s.v = to; s.sp = 0.0; s.at = now; return to }
        if now - s.at > 0.2 { s.at = now - 0.016 }
        while now - s.at >= 0.016 { s.sp += spring * (to - s.v) - damping * s.sp; s.v += s.sp * 0.016; s.at += 0.016 }
        self.busy = true; s.v
    }
}
