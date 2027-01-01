//! Files that are dragged: out of a window of ours, into it, or from one place in it to another. All of it goes through the compositor.
use super::*;
use input::Drop_; use smithay_client_toolkit::{data_device_manager::{data_device::{DataDevice, DataDeviceHandler}, data_offer::{DataOfferHandler, DragOffer}, data_source::{DataSourceHandler, DragSource}, DataDeviceManagerState, WritePipe}, reexports::client::protocol::{wl_data_device::WlDataDevice, wl_data_device_manager::DndAction, wl_data_source::WlDataSource}};
#[derive(Default)]
pub struct Dnd { pub man: Option<DataDeviceManagerState>, pub dev: Option<DataDevice>, pub serial: u32, out: Option<(DragSource, WlSurface, Option<Buffer>)>, act: i32, data: Drop_, pos: (f64, f64), win: Id, offer: Option<DragOffer>, wait: bool, turn: u32 }
fn dnd(a: i32) -> DndAction { let mut d = DndAction::empty(); if a & 1 != 0 { d |= DndAction::Copy } if a & 2 != 0 { d |= DndAction::Move } d }
fn qt(a: DndAction) -> i32 { a.contains(DndAction::Copy) as i32 | (a.contains(DndAction::Move) as i32) << 1 }
impl App {
    /// a MouseArea of ours wants to drag its files out
    pub fn drag_out(&mut self, qh: &QueueHandle<Self>) {
        if !input::starting() { return } let (Some(m), Some(dev)) = (&self.dnd.man, &self.dnd.dev) else { input::drag_done(0); return }; let Some(org) = self.surf.iter().find(|s| s.win == self.on).or(self.surf.first()).map(|s| s.sf.clone()) else { input::drag_done(0); return };
        let (types, acts, hot, pic) = input::ext(|e| { let e = e.unwrap(); (e.data.iter().map(|d| d.0.clone()).collect::<Vec<_>>(), e.acts, e.hot, e.pic.clone()) }); let src = m.create_drag_and_drop_source(qh, types, dnd(acts)); let sf = self.comp.create_surface(qh); let mut buf = None;
        if let Some(p) = crate::draw::grabbed(&pic) { if let Ok((b, px)) = self.pool.create_buffer(p.w, p.h, p.w * 4, wl_shm::Format::Argb8888) { for (o, v) in px.chunks_exact_mut(4).zip(&p.d) { o.copy_from_slice(&v.to_ne_bytes()) } let (x, y) = (-hot.0 as i32, -hot.1 as i32); if sf.version() >= 5 { sf.offset(x, y); let _ = b.attach_to(&sf); } else { let _ = b.activate(); sf.attach(Some(b.wl_buffer()), x, y) } sf.damage_buffer(0, 0, p.w, p.h); buf = Some(b) } }
        src.start_drag(dev, &org, Some(&sf), self.dnd.serial); sf.commit(); self.dnd.out = Some((src, sf, buf)); self.dnd.act = 0
    }
    fn ended(&mut self, act: i32) { if let Some((_, sf, _)) = self.dnd.out.take() { sf.destroy(); input::drag_done(act); e().redraw = true } }
    fn over(&mut self) { let d = &self.dnd; let Some(o) = &d.offer else { return }; let (x, y) = d.pos; let a = input::over(d.win, x, y, &d.data); let m = ["text/uri-list", "text/plain"].iter().find(|t| d.data.types.iter().any(|q| q == *t)).map(|t| t.to_string()); if a != 0 && m.is_some() { o.accept_mime_type(o.serial, m); o.set_actions(dnd(d.data.acts), dnd(a)) } else { o.accept_mime_type(o.serial, None); o.set_actions(DndAction::empty(), DndAction::empty()) } eng::flush(); e().redraw = true }
    fn let_go(&mut self) { let (x, y) = self.dnd.pos; input::over(self.dnd.win, x, y, &self.dnd.data); let a = input::dropped(x, y, &self.dnd.data); if let Some(o) = self.dnd.offer.take() { if a != 0 { o.set_actions(dnd(self.dnd.data.acts), dnd(a)); o.finish() } o.destroy() } self.dnd.wait = false; e().redraw = true }
}
/// what the other program gave us came through
pub fn came(a: &mut App, turn: u32, t: String) { if a.dnd.turn != turn { return } if a.dnd.data.types.iter().any(|t| t == "text/uri-list") { a.dnd.data.uris = Some(t) } else { a.dnd.data.text = Some(t) } if a.dnd.wait { a.let_go() } }
impl DataDeviceHandler for App {
    fn enter(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataDevice, x: f64, y: f64, s: &WlSurface) {
        anim::set_now(self.now()); io::set_now(self.now()); let Some(win) = self.surf.iter().find(|q| q.sf == *s).map(|q| q.win) else { return }; let Some(o) = self.dnd.dev.as_ref().and_then(|d| d.data().drag_offer()) else { return }; let types = o.with_mime_types(|t| t.to_vec()); self.dnd.win = win; self.dnd.pos = (x, y); self.dnd.turn += 1; self.dnd.wait = false; let mut d = Drop_ { acts: qt(o.source_actions), types, ..Default::default() };
        let own = input::ext(|e| e.map(|e| e.data.clone())); if let Some(v) = own { for (k, t) in v { if k == "text/uri-list" { d.uris = Some(t) } else { d.text = Some(t) } } } else if let Some(t) = ["text/uri-list", "text/plain;charset=utf-8", "text/plain"].iter().find(|t| d.types.iter().any(|q| q == *t)) { if let Ok(mut p) = o.receive(t.to_string()) { let turn = self.dnd.turn; let _ = io::small().spawn(move || { let mut b = vec![]; let _ = (&mut p).take(4 << 20).read_to_end(&mut b); io::tell(Ev::Dropped(turn, String::from_utf8_lossy(&b).into_owned())) }); } }
        self.dnd.data = d; self.dnd.offer = Some(o); self.over()
    }
    fn leave(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataDevice) { if self.dnd.wait { return } self.dnd.offer = None; input::over_ends(); e().redraw = true }
    fn motion(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataDevice, x: f64, y: f64) { anim::set_now(self.now()); self.dnd.pos = (x, y); self.over() }
    fn selection(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataDevice) {}
    fn drop_performed(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataDevice) { anim::set_now(self.now()); io::set_now(self.now()); if let Some(o) = self.dnd.dev.as_ref().and_then(|d| d.data().drag_offer()) { self.dnd.offer = Some(o) } if self.dnd.data.uris.is_none() && self.dnd.data.text.is_none() && !self.dnd.data.types.is_empty() { self.dnd.wait = true } else { self.let_go() } }
}
impl DataOfferHandler for App {
    fn source_actions(&mut self, _: &Connection, _: &QueueHandle<Self>, o: &mut DragOffer, a: DndAction) { if self.dnd.offer.as_ref() == Some(o) && self.dnd.data.acts != qt(a) { self.dnd.data.acts = qt(a); self.over() } }
    fn selected_action(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &mut DragOffer, _: DndAction) {}
}
impl DataSourceHandler for App {
    fn accept_mime(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataSource, _: Option<String>) {}
    fn send_request(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataSource, mime: String, mut fd: WritePipe) { let t = input::ext(|e| e.and_then(|e| e.data.iter().find(|d| d.0 == mime).map(|d| d.1.clone()))).unwrap_or_default(); let _ = io::small().spawn(move || { let _ = fd.write_all(t.as_bytes()); }); }
    fn cancelled(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataSource) { self.ended(0) }
    fn dnd_dropped(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataSource) {}
    fn dnd_finished(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataSource) { let a = self.dnd.act; self.ended(a) }
    fn action(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlDataSource, a: DndAction) { self.dnd.act = qt(a) }
}
