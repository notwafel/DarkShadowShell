//! The blur behind parts of a window on niri and DriftWM (NiriBlur.qml): the compositor is told where, with every picture.
use super::{App, Own};
use crate::{draw, eng::{self, alive, num, ob, peek}, gfx, js::{at, Id}, types::{A, T}};
use smithay_client_toolkit::{compositor::Region, dispatch2::Dispatch2};
use wayland_client::{protocol::wl_surface::WlSurface, Connection, Proxy, QueueHandle, WEnum};
use wayland_protocols::ext::background_effect::v1::client::{ext_background_effect_manager_v1::{self as m, ExtBackgroundEffectManagerV1}, ext_background_effect_surface_v1::ExtBackgroundEffectSurfaceV1};

#[derive(Default)]
pub struct Man { pub man: Option<ExtBackgroundEffectManagerV1>, pub blurs: bool }
/// one window: what it said last
#[derive(Default)]
pub struct Glass { of: Option<ExtBackgroundEffectSurfaceV1>, said: Vec<Part> }
impl Glass { pub fn end(&mut self) { if let Some(o) = self.of.take() { o.destroy() } } }
/// a box with its corners; round: an ellipse; cut: taken out
#[derive(Clone, PartialEq)]
struct Part { b: [i32; 4], r: [i32; 4], round: bool, cut: bool }

impl App {
    /// true: the blur is somewhere else now
    pub fn glass(&mut self, k: usize, qh: &QueueHandle<Self>) -> bool {
        if !self.glass.blurs { return false } let Some(man) = self.glass.man.clone() else { return false }; let win = self.surf[k].win; let (sig, prop) = (at("afterAnimating"), at("BackgroundEffect.blurRegion"));
        if ob(win).hands.iter().any(|h| h.0 == sig) { eng::emit(win, sig, &[]); eng::flush(); } if !alive(win) { return false }
        let r = peek(win, prop).o(); let mut v = vec![]; if alive(r) { parts(r, &mut v) } let s = &mut self.surf[k]; if v == s.glass.said { return false }
        let sf: &WlSurface = &s.sf; let of = s.glass.of.get_or_insert_with(|| man.get_background_effect(sf, qh, Own));
        if v.is_empty() { of.set_blur_region(None) } else if let Ok(r) = Region::new(&self.comp) { for p in &v { rows(p, |x, y, w, h| if p.cut { r.subtract(x, y, w, h) } else { r.add(x, y, w, h) }) } of.set_blur_region(Some(r.wl_region())) }
        s.glass.said = v; true
    }
}
fn parts(r: Id, v: &mut Vec<Part>) {
    let a = A(); let i = peek(r, a.item).o(); let (cut, round) = (num(r, at("intersection")) as i32 == 1, num(r, at("shape")) as i32 == 1); let c = [a.rtl, a.rtr, a.rbl, a.rbr].map(|k| num(r, k) as i32);
    if alive(i) { let m = draw::scene(i); let b = gfx::corners(&m, 0.0, 0.0, num(i, a.width) as f32, num(i, a.height) as f32).map(|x| x.round() as i32); if b[2] > b[0] && b[3] > b[1] { v.push(Part { b: [b[0], b[1], b[2] - b[0], b[3] - b[1]], r: c, round, cut }) } }
    else { let b = [a.x, a.y, a.width, a.height].map(|k| num(r, k) as i32); if b[2] > 0 && b[3] > 0 { v.push(Part { b, r: c, round, cut }) } }
    let mut kids = eng::list(&peek(r, at("regions"))); for k in &ob(r).own { if alive(*k) && ob(*k).ty == T::Region && !kids.contains(k) { kids.push(*k) } } for k in kids { if alive(k) { parts(k, v) } }
}
/// the shape as boxes: one for every line that is narrower than the rest
fn rows(p: &Part, mut f: impl FnMut(i32, i32, i32, i32)) {
    let [x, y, w, h] = p.b;
    if p.round { let (rx, ry) = (w as f32 / 2.0, h as f32 / 2.0); let mut n = 0; while n < h { let d = (n as f32 + 0.5 - ry) / ry; let half = rx * (1.0 - d * d).max(0.0).sqrt(); let (l, e) = ((rx - half).round() as i32, (rx + half).round() as i32); if e > l { f(x + l, y + n, e - l, 1) } n += 1 } return }
    let m = w.min(h) / 2; let [tl, tr, bl, br] = p.r.map(|r| r.clamp(0, m)); let (t, b) = (tl.max(tr), bl.max(br)); let inset = |r: i32, n: i32| if n >= r { 0 } else { let d = r as f32 - n as f32 - 0.5; (r as f32 - ((r * r) as f32 - d * d).max(0.0).sqrt()).round() as i32 };
    for n in 0..t { let (l, e) = (inset(tl, n), inset(tr, n)); if w > l + e { f(x + l, y + n, w - l - e, 1) } } for n in 0..b { let (l, e) = (inset(bl, n), inset(br, n)); if w > l + e { f(x + l, y + h - 1 - n, w - l - e, 1) } } if h > t + b { f(x, y + t, w, h - t - b) }
}
impl Dispatch2<ExtBackgroundEffectManagerV1, App> for Own { fn event(&self, a: &mut App, _: &ExtBackgroundEffectManagerV1, e: m::Event, _: &Connection, _: &QueueHandle<App>) { if let m::Event::Capabilities { flags: WEnum::Value(c) } = e { a.glass.blurs = c.contains(m::Capability::Blur); for s in &mut a.surf { s.glass.said.clear(); s.dirty = true } } } }
impl Dispatch2<ExtBackgroundEffectSurfaceV1, App> for Own { fn event(&self, _: &mut App, _: &ExtBackgroundEffectSurfaceV1, _: <ExtBackgroundEffectSurfaceV1 as Proxy>::Event, _: &Connection, _: &QueueHandle<App>) {} }
