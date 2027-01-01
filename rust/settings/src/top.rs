//! The windows of the desktop: which one is in front, and whether it is over the whole screen (ToplevelManager.activeToplevel).
use super::*;
use smithay_client_toolkit::reexports::protocols_wlr::foreign_toplevel::v1::client::{zwlr_foreign_toplevel_handle_v1::{self as hn, ZwlrForeignToplevelHandleV1}, zwlr_foreign_toplevel_manager_v1::{self as mg, ZwlrForeignToplevelManagerV1}};
#[derive(Default)]
pub struct Tops { pub man: Option<ZwlrForeignToplevelManagerV1>, all: Vec<(ZwlrForeignToplevelHandleV1, String, String, u32)>, said: String }
impl Tops {
    fn say(&mut self) {
        let a = self.all.iter().find(|t| t.3 & 4 != 0); let s = a.map(|a| format!("{}\u{1f}{}\u{1f}{}", a.1, a.2, a.3)).unwrap_or_default(); if s == self.said { return } self.said = s;
        let v = match a { Some(a) => { let o = js::obj(); js::set(o, "title", js::text(&a.1)); js::set(o, "appId", js::text(&a.2)); for (k, b) in [("maximized", 1), ("minimized", 2), ("activated", 4), ("fullscreen", 8)] { js::set(o, k, js::to(&V::B(a.3 & b != 0))) } V::J(Jv(o)) } None => V::N }; crate::qt::tell("tops", "activeToplevel", v)
    }
}
impl Dispatch2<ZwlrForeignToplevelManagerV1, App> for Own {
    fn event(&self, a: &mut App, _: &ZwlrForeignToplevelManagerV1, e: mg::Event, _: &Connection, _: &QueueHandle<App>) { if let mg::Event::Toplevel { toplevel } = e { a.tops.all.push((toplevel, String::new(), String::new(), 0)) } }
    fn event_created_child(_: u16, qh: &QueueHandle<App>) -> std::sync::Arc<dyn wayland_client::backend::ObjectData> { qh.make_data::<ZwlrForeignToplevelHandleV1, _>(Own) }
}
impl Dispatch2<ZwlrForeignToplevelHandleV1, App> for Own {
    fn event(&self, a: &mut App, h: &ZwlrForeignToplevelHandleV1, e: hn::Event, _: &Connection, _: &QueueHandle<App>) {
        if let hn::Event::Closed = e { a.tops.all.retain(|t| t.0 != *h); h.destroy(); a.tops.say(); return } let Some(t) = a.tops.all.iter_mut().find(|t| t.0 == *h) else { return };
        match e { hn::Event::Title { title } => t.1 = title, hn::Event::AppId { app_id } => t.2 = app_id, hn::Event::State { state } => t.3 = state.chunks_exact(4).map(|b| 1 << u32::from_ne_bytes([b[0], b[1], b[2], b[3]]).min(8)).sum(), hn::Event::Done => a.tops.say(), _ => {} }
    }
}
