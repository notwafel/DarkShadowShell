//! HyprlandFocusGrab: Hyprland keeps the keyboard with these windows until you click outside of them, and then says so.
use super::*;
use std::cell::RefCell;
#[allow(dead_code, non_camel_case_types, unused_unsafe, unused_variables, non_upper_case_globals, non_snake_case, unused_imports, missing_docs, clippy::all)]
pub mod hfg {
    use wayland_client; use wayland_client::protocol::*;
    pub mod __interfaces { use wayland_client::protocol::__interfaces::*; wayland_scanner::generate_interfaces!("protocols/hyprland-focus-grab-v1.xml"); }
    use self::__interfaces::*; wayland_scanner::generate_client_code!("protocols/hyprland-focus-grab-v1.xml");
}
use hfg::{hyprland_focus_grab_manager_v1::{self as gm, HyprlandFocusGrabManagerV1}, hyprland_focus_grab_v1::{self as gg, HyprlandFocusGrabV1}};
#[derive(Default)]
pub struct Grabs { pub man: Option<HyprlandFocusGrabManagerV1>, on: Vec<(Id, HyprlandFocusGrabV1)> }
thread_local! { static ALL: RefCell<Vec<Id>> = const { RefCell::new(vec![]) }; }
pub fn born(i: Id) { ALL.with(|v| v.borrow_mut().push(i)) }
impl App {
    pub fn grabs_do(&mut self, qh: &QueueHandle<Self>) {
        let Some(man) = &self.grabs.man else { return }; let all = ALL.with(|v| { let mut v = v.borrow_mut(); v.retain(|i| alive(*i)); v.clone() }); let on = at("active"); self.grabs.on.retain(|(i, g)| { let k = alive(*i) && yes(*i, on); if !k { g.destroy() } k });
        for i in all { if !yes(i, on) || self.grabs.on.iter().any(|g| g.0 == i) { continue }
            let sf: Vec<_> = if let V::J(j) = peek(i, at("windows")) { (0..js::len(j.0)).filter_map(|k| { let w = js::from(js::idx(j.0, k as u32).keep()).o(); self.surf.iter().find(|s| s.win == w).map(|s| s.sf.clone()) }).collect() } else { vec![] }; if sf.is_empty() { continue }
            let g = man.create_grab(qh, Own); for s in &sf { g.add_surface(s) } g.commit(); self.grabs.on.push((i, g)) }
    }
}
impl Dispatch2<HyprlandFocusGrabManagerV1, App> for Own { fn event(&self, _: &mut App, _: &HyprlandFocusGrabManagerV1, _: gm::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<HyprlandFocusGrabV1, App> for Own {
    fn event(&self, a: &mut App, g: &HyprlandFocusGrabV1, _: gg::Event, _: &Connection, _: &QueueHandle<App>) { let Some(k) = a.grabs.on.iter().position(|x| x.1 == *g) else { return }; let (i, g) = a.grabs.on.remove(k); g.destroy(); if alive(i) { put(i, at("active"), V::B(false)); eng::emit(i, at("cleared"), &[]); eng::flush() } }
}
