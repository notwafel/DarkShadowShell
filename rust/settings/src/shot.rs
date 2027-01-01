//! ScreencopyView: a live picture of a window, for the task view and ALT + Tab. Hyprland paints the window into memory of ours
//! (hyprland-toplevel-export), a thread makes it as small as it is shown.
use super::*;
use smithay_client_toolkit::reexports::protocols_wlr::{foreign_toplevel::v1::client::zwlr_foreign_toplevel_handle_v1::ZwlrForeignToplevelHandleV1, screencopy::v1::client::{zwlr_screencopy_frame_v1::{self as wf, ZwlrScreencopyFrameV1}, zwlr_screencopy_manager_v1::{self as wm, ZwlrScreencopyManagerV1}}};
use std::{cell::RefCell, os::fd::{AsFd, FromRawFd}, sync::Arc};
use wayland_client::protocol::{wl_buffer::{self, WlBuffer}, wl_shm_pool::{self, WlShmPool}};
#[allow(dead_code, non_camel_case_types, unused_unsafe, unused_variables, non_upper_case_globals, non_snake_case, unused_imports, missing_docs, clippy::all)]
pub mod hte {
    use smithay_client_toolkit::reexports::protocols_wlr::foreign_toplevel::v1::client::*;
    use wayland_client; use wayland_client::protocol::*;
    pub mod __interfaces { use smithay_client_toolkit::reexports::protocols_wlr::foreign_toplevel::v1::client::__interfaces::*; use wayland_client::protocol::__interfaces::*; wayland_scanner::generate_interfaces!("protocols/hyprland-toplevel-export-v1.xml"); }
    use self::__interfaces::*; wayland_scanner::generate_client_code!("protocols/hyprland-toplevel-export-v1.xml");
}
use hte::{hyprland_toplevel_export_frame_v1::{self as hf, HyprlandToplevelExportFrameV1}, hyprland_toplevel_export_manager_v1::{self as hm, HyprlandToplevelExportManagerV1}};
enum Frame { Hy(HyprlandToplevelExportFrameV1), Wl(ZwlrScreencopyFrameV1) }
impl Frame { fn end(&self) { match self { Frame::Hy(f) => f.destroy(), Frame::Wl(f) => f.destroy() } } }
struct Room { buf: WlBuffer, map: Arc<memmap2::MmapRaw>, w: u32, h: u32, stride: u32, fmt: u32 }
impl Drop for Room { fn drop(&mut self) { self.buf.destroy() } }
/// one view: whose picture, what is being painted, and when it may be asked for again
struct Cam { view: Id, of: u32, frame: Option<Frame>, room: Option<Room>, ask: Option<(u32, u32, u32, u32)>, flip: bool, busy: bool, next: f64 }
#[derive(Default)]
pub struct Cams { pub man: Option<HyprlandToplevelExportManagerV1>, pub wlr: Option<ZwlrScreencopyManagerV1>, all: Vec<Cam> }
thread_local! { static VIEWS: RefCell<Vec<Id>> = const { RefCell::new(vec![]) }; static DONE: RefCell<Vec<Id>> = const { RefCell::new(vec![]) }; }
/// a view is there
pub fn born(i: Id) { VIEWS.with(|v| v.borrow_mut().push(i)) }
extern "C" { fn memfd_create(n: *const std::ffi::c_char, f: u32) -> i32; }
/// how often: a little slower than the desktop itself, this program has no graphics card to help it
const EVERY: f64 = 0.066;
impl App {
    pub fn cams_do(&mut self, qh: &QueueHandle<Self>, now: f64) -> f64 {
        for i in DONE.with(|d| std::mem::take(&mut *d.borrow_mut())) { if let Some(c) = self.cams.all.iter_mut().find(|c| c.view == i) { c.busy = false } }
        let views = VIEWS.with(|v| { let mut v = v.borrow_mut(); v.retain(|i| alive(*i)); v.clone() }); self.cams.all.retain(|c| { let on = views.contains(&c.view); if !on { if let Some(f) = &c.frame { f.end() } } on }); if views.is_empty() || (self.cams.man.is_none() && self.cams.wlr.is_none()) { return f64::MAX }
        let (live, has, src) = (at("live"), at("hasContent"), at("captureSource")); let mut soon = f64::MAX;
        for i in views {
            let of = { let s = peek(i, src).o(); if alive(s) { peek(s, at("__id")).num() as u32 } else { 0 } }; if !self.cams.all.iter().any(|c| c.view == i) { self.cams.all.push(Cam { view: i, of: 0, frame: None, room: None, ask: None, flip: false, busy: false, next: 0.0 }) }
            let seen = yes(i, A().visible) && num(i, A().width) > 1.0 && (yes(i, live) || !yes(i, has)); let k = self.cams.all.iter().position(|c| c.view == i).unwrap(); let c = &mut self.cams.all[k]; if c.of != of { c.of = of; if let Some(f) = c.frame.take() { f.end() } c.ask = None; put(i, has, V::B(false)); }
            if of == 0 || !seen { if let Some(f) = c.frame.take() { f.end(); c.ask = None } continue } if c.frame.is_some() || c.busy { continue } if now < c.next { soon = soon.min(c.next); continue }
            let Some(h) = self.tops.handle(of) else { continue }; c.flip = false; c.ask = None; c.frame = if let Some(m) = &self.cams.man { Some(Frame::Hy(m.capture_toplevel_with_wlr_toplevel_handle(0, &h, qh, Own))) } else if let (Some(m), Some(o)) = (&self.cams.wlr, self.out.outputs().next()) { Some(Frame::Wl(m.capture_output(0, &o, qh, Own))) } else { None };
        }
        soon
    }
    fn cam(&mut self, hy: Option<&HyprlandToplevelExportFrameV1>, wl: Option<&ZwlrScreencopyFrameV1>) -> Option<usize> { self.cams.all.iter().position(|c| match &c.frame { Some(Frame::Hy(f)) => Some(f) == hy, Some(Frame::Wl(f)) => Some(f) == wl, None => false }) }
    /// what kind of memory it wants is known: here it is
    fn cam_room(&mut self, k: usize, qh: &QueueHandle<Self>) {
        let shm = self.shm.wl_shm().clone(); let c = &mut self.cams.all[k]; let Some((fmt, w, h, stride)) = c.ask else { return self.cam_bad(k) }; if w == 0 || h == 0 || stride < w * 4 || stride as u64 * h as u64 > 256 << 20 { return self.cam_bad(k) }
        if !c.room.as_ref().is_some_and(|r| (r.fmt, r.w, r.h, r.stride) == (fmt, w, h, stride)) { c.room = None; let size = (stride * h) as usize; let fd = unsafe { memfd_create(c"rice-shot".as_ptr(), 1) }; if fd < 0 { return self.cam_bad(k) } let f = unsafe { std::fs::File::from_raw_fd(fd) }; if f.set_len(size as u64).is_err() { return self.cam_bad(k) } let Ok(map) = memmap2::MmapOptions::new().len(size).map_raw(&f) else { return self.cam_bad(k) }; let Ok(fm) = wl_shm::Format::try_from(fmt) else { return self.cam_bad(k) };
            let p = shm.create_pool(f.as_fd(), size as i32, qh, Own); let buf = p.create_buffer(0, w as i32, h as i32, stride as i32, fm, qh, Own); p.destroy(); c.room = Some(Room { buf, map: Arc::new(map), w, h, stride, fmt }) }
        let b = &c.room.as_ref().unwrap().buf; let first = !yes(c.view, at("hasContent")); match &c.frame { Some(Frame::Hy(f)) => f.copy(b, first as i32), Some(Frame::Wl(f)) => if first { f.copy(b) } else { f.copy_with_damage(b) }, None => {} }
    }
    fn cam_bad(&mut self, k: usize) { let now = self.now(); let c = &mut self.cams.all[k]; if let Some(f) = c.frame.take() { f.end() } c.ask = None; c.next = now + 1.0 }
    /// it is painted: a thread makes it small
    fn cam_good(&mut self, k: usize) {
        let now = self.now(); let c = &mut self.cams.all[k]; if let Some(f) = c.frame.take() { f.end() } c.next = now + EVERY; let Some(r) = &c.room else { return }; let (map, w, h, st, fmt, flip, i) = (r.map.clone(), r.w as usize, r.h as usize, r.stride as usize, r.fmt, c.flip, c.view); let s = super::scale(); let (tw, th) = ((num(i, A().width) * s).max(1.0) as i32, (num(i, A().height) * s).max(1.0) as i32); c.busy = true;
        let _ = std::thread::Builder::new().stack_size(1 << 20).spawn(move || {
            let b = unsafe { std::slice::from_raw_parts(map.as_ptr(), map.len()) }; let (solid, swap) = match fmt { 0 => (false, false), 1 => (true, false), 0x34324241 => (false, true), 0x34324258 => (true, true), _ => (true, false) };
            // (every second or third pixel is enough when it gets much smaller, and the rest is done by halves)
            let by = ((w as i32 / (tw * 2)).min(h as i32 / (th * 2)).max(1)) as usize; let (nw, nh) = (w / by, h / by); let mut d = Vec::with_capacity(nw * nh); for y in 0..nh { let q = y * by; let q = if flip { h - 1 - q } else { q }; let row = &b[q * st..q * st + w * 4]; for x in 0..nw { let p = &row[x * by * 4..]; let v = u32::from_le_bytes([p[0], p[1], p[2], p[3]]); let v = if swap { v & 0xff00ff00 | (v & 0xff) << 16 | v >> 16 & 0xff } else { v }; d.push(if solid { v | 0xff000000 } else { v }) } }
            let mut m = crate::gfx::Img { w: nw as i32, h: nh as i32, d }; while m.w >= tw * 2 && m.h >= th * 2 && m.w > 3 && m.h > 3 { m = crate::img::half(&m) }
            io::tell(Ev::Call(Box::new(move || { DONE.with(|d| d.borrow_mut().push(i)); if alive(i) { img::shown(i, m); put(i, at("hasContent"), V::B(true)); eng::flush(); e().redraw = true } })));
        });
    }
}
impl Dispatch2<HyprlandToplevelExportManagerV1, App> for Own { fn event(&self, _: &mut App, _: &HyprlandToplevelExportManagerV1, _: hm::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<ZwlrScreencopyManagerV1, App> for Own { fn event(&self, _: &mut App, _: &ZwlrScreencopyManagerV1, _: wm::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<WlShmPool, App> for Own { fn event(&self, _: &mut App, _: &WlShmPool, _: wl_shm_pool::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<WlBuffer, App> for Own { fn event(&self, _: &mut App, _: &WlBuffer, _: wl_buffer::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<HyprlandToplevelExportFrameV1, App> for Own {
    fn event(&self, a: &mut App, f: &HyprlandToplevelExportFrameV1, e: hf::Event, _: &Connection, qh: &QueueHandle<App>) {
        let Some(k) = a.cam(Some(f), None) else { return }; match e { hf::Event::Buffer { format, width, height, stride } => a.cams.all[k].ask = Some((format.into(), width, height, stride)), hf::Event::BufferDone => a.cam_room(k, qh), hf::Event::Flags { flags } => a.cams.all[k].flip = u32::from(flags) & 1 != 0, hf::Event::Ready { .. } => a.cam_good(k), hf::Event::Failed => a.cam_bad(k), _ => {} }
    }
}
impl Dispatch2<ZwlrScreencopyFrameV1, App> for Own {
    fn event(&self, a: &mut App, f: &ZwlrScreencopyFrameV1, e: wf::Event, _: &Connection, qh: &QueueHandle<App>) {
        let Some(k) = a.cam(None, Some(f)) else { return }; match e { wf::Event::Buffer { format, width, height, stride } => a.cams.all[k].ask = Some((format.into(), width, height, stride)), wf::Event::BufferDone => a.cam_room(k, qh), wf::Event::Flags { flags } => a.cams.all[k].flip = u32::from(flags) & 1 != 0, wf::Event::Ready { .. } => a.cam_good(k), wf::Event::Failed => a.cam_bad(k), _ => {} }
    }
}
impl super::top::Tops { /** the window with this number */ pub fn handle(&self, id: u32) -> Option<ZwlrForeignToplevelHandleV1> { self.find(id) } }
