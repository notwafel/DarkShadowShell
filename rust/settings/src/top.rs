//! The windows of the desktop and nobody at the computer: the protocols behind ToplevelManager and IdleMonitor (services.js).
use super::*;
use smithay_client_toolkit::reexports::{protocols::ext::idle_notify::v1::client::{ext_idle_notification_v1::{self as idn, ExtIdleNotificationV1}, ext_idle_notifier_v1::{self as idm, ExtIdleNotifierV1}}, protocols_wlr::foreign_toplevel::v1::client::{zwlr_foreign_toplevel_handle_v1::{self as hn, ZwlrForeignToplevelHandleV1}, zwlr_foreign_toplevel_manager_v1::{self as mg, ZwlrForeignToplevelManagerV1}}};
struct Top { h: ZwlrForeignToplevelHandleV1, id: u32, title: String, app: String, st: u32, outs: Vec<wayland_client::protocol::wl_output::WlOutput>, on: String, said: Option<(String, String, u32, String)> }
#[derive(Default)]
pub struct Tops { pub man: Option<ZwlrForeignToplevelManagerV1>, pub idle: Option<ExtIdleNotifierV1>, all: Vec<Top>, n: u32, wait: Vec<(Id, ExtIdleNotificationV1, Jv)> }
thread_local! { static AGAIN: std::cell::Cell<bool> = const { std::cell::Cell::new(false) }; }
pub fn again() { AGAIN.with(|a| a.set(true)) }
impl App {
    /// what the files asked for since the last time
    pub fn tops_do(&mut self, qh: &QueueHandle<Self>) {
        if AGAIN.with(|a| a.replace(false)) { for t in &mut self.tops.all { t.said = None; say(t) } }
        for (id, w) in crate::serv::asked() { let Some(t) = self.tops.all.iter().find(|t| t.id == id) else { continue }; match w.as_str() { "close" => t.h.close(), _ => if let Some(s) = self.seat.seats().next() { if t.st & 2 != 0 { t.h.unset_minimized() } t.h.activate(&s) } } }
        for (i, ms, all, f) in crate::serv::idles() { self.tops.wait.retain(|w| if w.0 == i { w.1.destroy(); false } else { true }); let (Some(f), Some(m), Some(s)) = (f, &self.tops.idle, self.seat.seats().next()) else { continue }; let n = if all || m.version() < 2 { m.get_idle_notification(ms, &s, qh, Own) } else { m.get_input_idle_notification(ms, &s, qh, Own) }; self.tops.wait.push((i, n, f)) }
    }
}
fn say(t: &mut Top) { let now = (t.title.clone(), t.app.clone(), t.st, t.on.clone()); if t.said.as_ref() == Some(&now) { return } t.said = Some(now); crate::serv::told(t.id, Some((&t.title, &t.app, t.st, &t.on))) }
impl Dispatch2<ZwlrForeignToplevelManagerV1, App> for Own {
    fn event(&self, a: &mut App, _: &ZwlrForeignToplevelManagerV1, e: mg::Event, _: &Connection, _: &QueueHandle<App>) { if let mg::Event::Toplevel { toplevel } = e { a.tops.n += 1; a.tops.all.push(Top { h: toplevel, id: a.tops.n, title: String::new(), app: String::new(), st: 0, outs: vec![], on: String::new(), said: None }) } }
    fn event_created_child(_: u16, qh: &QueueHandle<App>) -> std::sync::Arc<dyn wayland_client::backend::ObjectData> { qh.make_data::<ZwlrForeignToplevelHandleV1, _>(Own) }
}
impl Dispatch2<ZwlrForeignToplevelHandleV1, App> for Own {
    fn event(&self, a: &mut App, h: &ZwlrForeignToplevelHandleV1, e: hn::Event, _: &Connection, _: &QueueHandle<App>) {
        let Some(k) = a.tops.all.iter().position(|t| t.h == *h) else { return }; if let hn::Event::Closed = e { let t = a.tops.all.remove(k); h.destroy(); crate::serv::told(t.id, None); return } let t = &mut a.tops.all[k];
        match e { hn::Event::Title { title } => t.title = title, hn::Event::AppId { app_id } => t.app = app_id, hn::Event::State { state } => t.st = state.chunks_exact(4).map(|b| 1 << u32::from_ne_bytes([b[0], b[1], b[2], b[3]]).min(8)).sum(), hn::Event::OutputEnter { output } => { if !t.outs.contains(&output) { t.outs.push(output) } } hn::Event::OutputLeave { output } => t.outs.retain(|o| *o != output),
            hn::Event::Done => { t.on = t.outs.iter().filter_map(|o| a.out.info(o).and_then(|i| i.name)).collect::<Vec<_>>().join("\n"); say(t) } _ => {} }
    }
}
impl Dispatch2<ExtIdleNotifierV1, App> for Own { fn event(&self, _: &mut App, _: &ExtIdleNotifierV1, _: idm::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<ExtIdleNotificationV1, App> for Own { fn event(&self, a: &mut App, n: &ExtIdleNotificationV1, e: idn::Event, _: &Connection, _: &QueueHandle<App>) { let Some(f) = a.tops.wait.iter().find(|w| w.1 == *n).map(|w| w.2.clone()) else { return }; crate::serv::idle_says(&f, matches!(e, idn::Event::Idled)) } }
impl Tops { pub fn find(&self, id: u32) -> Option<ZwlrForeignToplevelHandleV1> { self.all.iter().find(|t| t.id == id).map(|t| t.h.clone()) } }
