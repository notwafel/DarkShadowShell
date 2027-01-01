//! The windows: Wayland, the mouse and the keyboard, and when it is time for the next picture.
use crate::{anim, boot, draw, eng::{self, alive, e, num, ob, peek, put, yes}, gfx::{Canvas, TILE}, img, input, io::{self, Ev}, js::{self, at, Id, Jv, V}, layout, types::{A, T}};
use smithay_client_toolkit::{compositor::{CompositorHandler, CompositorState, FrameCallbackData, Region}, delegate_registry, dispatch2::Dispatch2, output::{OutputHandler, OutputState}, reexports::{calloop::{channel, EventLoop}, calloop_wayland_source::WaylandSource, protocols::wp::{cursor_shape::v1::client::wp_cursor_shape_device_v1::{Shape, WpCursorShapeDeviceV1}, fractional_scale::v1::client::{wp_fractional_scale_manager_v1::WpFractionalScaleManagerV1, wp_fractional_scale_v1::{self, WpFractionalScaleV1}}, viewporter::client::{wp_viewport::WpViewport, wp_viewporter::WpViewporter}}},
    registry::{ProvidesRegistryState, RegistryState}, registry_handlers, seat::{pointer::{cursor_shape::CursorShapeManager, PointerEvent, PointerEventKind, PointerHandler}, Capability, SeatHandler, SeatState}, shell::{wlr_layer::{Anchor, KeyboardInteractivity, Layer, LayerShell, LayerShellHandler, LayerSurface, LayerSurfaceConfigure}, xdg::{window::{Window, WindowConfigure, WindowDecorations, WindowHandler}, XdgShell}, WaylandSurface}, shm::{slot::{Buffer, SlotPool}, Shm, ShmHandler}};
use std::{io::{Read, Write}, os::unix::net::{UnixListener, UnixStream}, path::PathBuf, time::{Duration, Instant}};
use wayland_client::{globals::registry_queue_init, protocol::{wl_keyboard, wl_output, wl_pointer, wl_seat, wl_shm, wl_surface::WlSurface}, Connection, Proxy, QueueHandle, WEnum};

#[path = "dnd.rs"] mod dnd;
enum Role { Win(Window), Lay(LayerSurface) }
struct Buf { b: Buffer, tiles: Vec<u64>, w: i32, h: i32 }
struct Surf { win: Id, role: Role, sf: WlSurface, view: Option<WpViewport>, frac: Option<WpFractionalScaleV1>, w: u32, h: u32, scale: f64, bufs: Vec<Buf>, cv: Canvas, ready: bool, waiting: bool, dirty: bool, lim: ((u32, u32), (u32, u32)), hole: Vec<i32>, title: String, full: bool }
struct App {
    t0: Instant, reg: RegistryState, out: OutputState, seat: SeatState, shm: Shm, pool: SlotPool, comp: CompositorState, xdg: XdgShell, layers: Option<LayerShell>, viewer: Option<WpViewporter>, fracs: Option<WpFractionalScaleManagerV1>, surf: Vec<Surf>, others: Vec<Id>, shapes: Option<CursorShapeManager>, shape: Option<WpCursorShapeDeviceV1>, pointer: Option<wl_pointer::WlPointer>, keys: Option<wl_keyboard::WlKeyboard>, enter: u32, cur: i32, on: Id,
    exit: bool, map: Option<kbvm::lookup::LookupTable>, mods: kbvm::Components, repeat: Option<(u32, f64, f64)>, rate: (f64, f64), paints: (u64, f64, f64), screens: usize, dnd: dnd::Dnd,
}
impl App {
    fn now(&self) -> f64 { self.t0.elapsed().as_secs_f64() + 10.0 }
    fn add(&mut self, win: Id, qh: &QueueHandle<Self>) {
        let sf = self.comp.create_surface(qh); let view = self.viewer.as_ref().map(|v| v.get_viewport(&sf, qh, Own)); let frac = if view.is_some() { self.fracs.as_ref().map(|f| f.get_fractional_scale(&sf, qh, Own)) } else { None }; let a = A(); let (mut w, mut h) = (num(win, a.implicitWidth).max(1.0) as u32, num(win, a.implicitHeight).max(1.0) as u32); let mut lim = Default::default();
        let role = if ob(win).ty == T::FloatingWindow {
            // never translated: Hyprland and niri find the window by this title (its blur, size and floating rules)
            let x = self.xdg.create_window(sf.clone(), WindowDecorations::RequestServer, qh); x.set_title(peek(win, a.title).s().to_string()); x.set_app_id(app_id()); lim = limits(win, w, h); apply(&x, lim); x.commit(); Role::Win(x)
        } else {
            let Some(l) = &self.layers else { return }; let want = peek(win, at("screen")); let name = if let V::J(j) = &want { js::from(js::gets(j.0, "name").0).s().to_string() } else { String::new() }; let out = self.out.outputs().find(|o| self.out.info(o).and_then(|i| i.name).as_deref() == Some(&name)); let lv = match num(win, a.wlayer) as i32 { 0 => Layer::Background, 1 => Layer::Bottom, 3 => Layer::Overlay, _ => Layer::Top }; let y = l.create_layer_surface(qh, sf.clone(), lv, Some(peek(win, a.wspace).s().to_string()), out.as_ref());
            let mut an = Anchor::empty(); for (k, v) in [(a.aleft, Anchor::LEFT), (a.aright, Anchor::RIGHT), (a.atop, Anchor::TOP), (a.abottom, Anchor::BOTTOM)] { if yes(win, k) { an |= v } } y.set_anchor(an); if an.contains(Anchor::LEFT | Anchor::RIGHT) { w = 0 } if an.contains(Anchor::TOP | Anchor::BOTTOM) { h = 0 } y.set_size(w, h); y.set_exclusive_zone(if num(win, at("exclusionMode")) as i32 == 1 { -1 } else { 0 }); y.set_keyboard_interactivity(match num(win, at("WlrLayershell.keyboardFocus")) as i32 { 1 => KeyboardInteractivity::Exclusive, 2 => KeyboardInteractivity::OnDemand, _ => KeyboardInteractivity::None }); y.commit(); Role::Lay(y)
        };
        self.surf.push(Surf { win, role, sf, view, frac, w, h, scale: 1.0, bufs: vec![], cv: Canvas::default(), ready: false, waiting: false, dirty: true, lim, hole: vec![], title: peek(win, A().title).s().to_string(), full: false })
    }
    fn draw(&mut self, k: usize, qh: &QueueHandle<Self>, now: f64) {
        let t = Instant::now(); let s = &mut self.surf[k]; SCALE.store((s.scale * 1000.0) as u32, std::sync::atomic::Ordering::Relaxed); let hold = !s.ready || s.waiting; if hold { return } s.dirty = false; draw::frame(s.win, &mut s.cv, s.w as f64, s.h as f64, s.scale as f32); let (pw, ph) = (s.cv.pw, s.cv.ph); if pw <= 0 || ph <= 0 { return } s.bufs.retain(|b| b.w == pw && b.h == ph); let tiles = s.cv.tiles(); let mut at_ = None; for (i, b) in s.bufs.iter().enumerate() { if self.pool.canvas(&b.b).is_some() { at_ = Some(i); if i + 1 == s.bufs.len() { break } } }
        let i = match at_ { Some(i) => i, None => { let Ok((b, _)) = self.pool.create_buffer(pw, ph, pw * 4, wl_shm::Format::Argb8888) else { return }; s.bufs.push(Buf { b, tiles: vec![], w: pw, h: ph }); s.bufs.len() - 1 } };
        let old = std::mem::take(&mut s.bufs[i].tiles); let tw = (pw + TILE - 1) / TILE; let mut rects: Vec<[i32; 4]> = vec![];
        for ty in 0..(ph + TILE - 1) / TILE { let mut x = 0; while x < tw { let ch = |x: i32| old.get((ty * tw + x) as usize) != Some(&tiles[(ty * tw + x) as usize]); if !ch(x) { x += 1; continue } let a = x; while x < tw && ch(x) { x += 1 } let r = [a * TILE, ty * TILE, (x * TILE).min(pw), ((ty + 1) * TILE).min(ph)]; match rects.last_mut() { Some(l) if l[0] == r[0] && l[2] == r[2] && l[3] == r[1] => l[3] = r[3], _ => rects.push(r) } } }
        if !rects.is_empty() {
            if let Some(cv) = self.pool.canvas(&s.bufs[i].b) { let (_, px, _) = unsafe { cv.align_to_mut::<u32>() }; layout::with(|t| s.cv.paint(px, &rects, t)) } for r in &rects { s.sf.damage_buffer(r[0], r[1], r[2] - r[0], r[3] - r[1]) } let _ = s.bufs[i].b.attach_to(&s.sf); if let Some(v) = &s.view { v.set_destination(s.w as i32, s.h as i32) } else { s.sf.set_buffer_scale(s.scale.round() as i32) }
        }
        s.bufs[i].tiles = tiles; let last = s.bufs.len() - 1; s.bufs.swap(i, last); if s.bufs.len() > 3 { s.bufs.remove(0); } if let Role::Lay(_) = &s.role { let hole = holes(s.win, s.w as f64, s.h as f64); if hole != s.hole { if let Ok(r) = Region::new(&self.comp) { for (q, h) in hole.chunks(5).enumerate() { let _ = q; if h[4] == 0 { r.add(h[0], h[1], h[2], h[3]) } else { r.subtract(h[0], h[1], h[2], h[3]) } } s.sf.set_input_region(Some(r.wl_region())) } s.hole = hole } }
        let d = t.elapsed().as_secs_f64(); self.paints.0 += 1; self.paints.1 += d; self.paints.2 = self.paints.2.max(d); if !rects.is_empty() || anim::busy() || input::busy() || crate::media::busy() { s.sf.frame(qh, FrameCallbackData(s.sf.clone())); s.waiting = true } s.sf.commit(); let _ = now;
    }
    /// what the files say about the windows themselves: shown or not, how large they may be
    fn windows(&mut self, qh: &QueueHandle<Self>) {
        if e().quit { self.exit = true; return } let others = self.others.clone(); for w in others { if !alive(w) { continue } let on = yes(w, A().shown); let have = self.surf.iter().position(|s| s.win == w); match (on, have) { (true, None) => self.add(w, qh), (false, Some(k)) => { self.surf.remove(k); } _ => {} } }
        if let Some(s) = self.surf.first_mut() { if let Role::Win(x) = &s.role { let l = limits(s.win, s.w, s.h); if l != s.lim { s.lim = l; apply(x, l); x.commit() } let t = peek(s.win, A().title).s(); if *t != *s.title { s.title = t.to_string(); x.set_title(s.title.clone()) } let f = yes(s.win, at("fullscreen")); if f != s.full { s.full = f; if f { x.set_fullscreen(None) } else { x.unset_fullscreen() } } if !yes(s.win, A().shown) { self.exit = true } } }
    }
    fn screens(&mut self) {
        let v: Vec<_> = self.out.outputs().filter_map(|o| self.out.info(&o)).collect(); if v.len() == self.screens && self.screens > 0 { return } self.screens = v.len(); let g = js::eval("Quickshell", "").unwrap(); let l = v.iter().map(|i| { let o = js::obj(); let (w, h) = i.logical_size.or_else(|| i.modes.iter().find(|m| m.current).map(|m| (m.dimensions.0 / i.scale_factor, m.dimensions.1 / i.scale_factor))).unwrap_or((1920, 1080)); let (x, y) = i.logical_position.unwrap_or(i.location); for (k, n) in [("width", w), ("height", h), ("x", x), ("y", y), ("devicePixelRatio", i.scale_factor)] { js::set(o, k, js::to(&V::F(n as f64))) } js::set(o, "name", js::text(i.name.as_deref().unwrap_or(""))); js::set(o, "model", js::text(&i.model)); o }).collect(); js::set(g.0, "screens", js::array(l));
    }
    fn key(&mut self, code: u32, down: bool, rep: bool) { let Some(map) = &self.map else { return }; let l = map.lookup(self.mods.group, self.mods.mods, kbvm::Keycode::from_evdev(code)); let (mut sym, mut ch) = (0u32, None); for k in l { sym = k.keysym().0; ch = k.char() } let t = match ch { Some(c) if !c.is_control() => c.to_string(), _ => String::new() }; input::key(qt_key(sym, ch), &t, down, rep); eng::flush() }
}
/// Settings finds its window by this name; the apps say theirs in QS_APP_ID, like for Quickshell
fn app_id() -> String { std::env::var("QS_APP_ID").ok().filter(|s| !s.is_empty() && crate::app()).unwrap_or("org.quickshell".into()) }
static SCALE: std::sync::atomic::AtomicU32 = std::sync::atomic::AtomicU32::new(1000);
/// how many pixels of the screen one of ours is
pub fn scale() -> f64 { SCALE.load(std::sync::atomic::Ordering::Relaxed) as f64 / 1000.0 }
fn limits(w: Id, _: u32, _: u32) -> ((u32, u32), (u32, u32)) { let g = |a| if let V::J(j) = peek(w, a) { (js::from(js::gets(j.0, "width").0).num().max(0.0) as u32, js::from(js::gets(j.0, "height").0).num().max(0.0) as u32) } else { (0, 0) }; let (a, b) = (g(A().minsize), g(A().maxsize)); (a, if b.0 >= 16384 { (0, 0) } else { b }) }
fn apply(x: &Window, l: ((u32, u32), (u32, u32))) { x.set_min_size(if l.0 .0 > 0 { Some(l.0) } else { None }); x.set_max_size(if l.1 .0 > 0 { Some(l.1) } else { None }) }
/// where a layer takes clicks: x, y, w, h and 1 for what is cut out of it
fn holes(w: Id, ww: f64, wh: f64) -> Vec<i32> { let m = peek(w, A().mask).o(); if !alive(m) { return vec![0, 0, ww as i32, wh as i32, 0] } let mut v = vec![]; fn go(r: Id, v: &mut Vec<i32>) { let i = peek(r, A().item).o(); if alive(i) { let m = draw::scene(i); let c = crate::gfx::corners(&m, 0.0, 0.0, num(i, A().width) as f32, num(i, A().height) as f32); v.extend([c[0] as i32, c[1] as i32, (c[2] - c[0]) as i32, (c[3] - c[1]) as i32, (num(r, at("intersection")) as i32 == 1) as i32]) } for k in ob(r).own.clone() { if alive(k) && ob(k).ty == T::Region { go(k, v) } } } go(m, &mut v); v }
fn qt_key(s: u32, ch: Option<char>) -> i32 {
    (match s { 0xff1b => 0x01000000, 0xff09 => 0x01000001, 0xfe20 => 0x01000002, 0xff08 => 0x01000003, 0xff0d => 0x01000004, 0xff8d => 0x01000005, 0xff63 | 0xff9e => 0x01000006, 0xffff | 0xff9f => 0x01000007, 0xff13 => 0x01000008, 0xff61 => 0x01000009, 0xff50 | 0xff95 => 0x01000010, 0xff57 | 0xff9c => 0x01000011, 0xff51 | 0xff96 => 0x01000012, 0xff52 | 0xff97 => 0x01000013, 0xff53 | 0xff98 => 0x01000014, 0xff54 | 0xff99 => 0x01000015, 0xff55 | 0xff9a => 0x01000016, 0xff56 | 0xff9b => 0x01000017, 0xffe1 | 0xffe2 => 0x01000020, 0xffe3 | 0xffe4 => 0x01000021, 0xffe7 | 0xffe8 => 0x01000022, 0xffe9 | 0xffea => 0x01000023, 0xffe5 => 0x01000024, 0xff7f => 0x01000025, 0xff14 => 0x01000026, 0xffeb => 0x01000053, 0xffec => 0x01000054, 0xff67 => 0x01000055, 0xfe03 => 0x01001103, 0xffbe..=0xffe0 => 0x01000030 + s - 0xffbe,
        0x1008ff11 => 0x01000070, 0x1008ff12 => 0x01000071, 0x1008ff13 => 0x01000072, 0x1008ff14 => 0x01000080, 0x1008ff15 => 0x01000081, 0x1008ff16 => 0x01000082, 0x1008ff17 => 0x01000083, 0x1008ff02 => 0x010000b2, 0x1008ff03 => 0x010000b3, _ => match ch { Some(c) if c >= ' ' => { let u = c.to_uppercase().next().unwrap_or(c) as u32; if u < 0x1000000 { u } else { 0 } } _ => { if (0x20..0x7f).contains(&s) { (s as u8).to_ascii_uppercase() as u32 } else { 0x01ffffff } } } }) as i32
}

pub fn run(args: &[String]) {
    let close = args.first().map(String::as_str) == Some("--close"); let page: Option<usize> = args.first().and_then(|a| a.parse().ok());
    // one window: a second start talks to the first
    let sock = PathBuf::from(std::env::var("XDG_RUNTIME_DIR").unwrap_or_else(|_| "/tmp".into())).join("rice-settings-rs.sock"); let many = crate::app(); if many {} else if let Ok(mut c) = UnixStream::connect(&sock) { let _ = c.write_all(page.map(|p| p.to_string()).unwrap_or_else(|| "close".into()).as_bytes()); return } if close { return }
    if many {} else if let Ok(l) = { let _ = std::fs::remove_file(&sock); UnixListener::bind(&sock) } { let _ = io::small().spawn(move || for c in l.incoming().flatten() { let mut s = String::new(); let _ = c.take(32).read_to_string(&mut s); io::tell(Ev::Show(s)) }); }
    let conn = match Connection::connect_to_env() { Ok(c) => c, Err(e) => { eprintln!("no Wayland: {e}"); std::process::exit(3) } }; let (globals, mut q) = registry_queue_init(&conn).unwrap(); let qh = q.handle(); let (tx, rx) = channel::channel::<Ev>(); io::listen(Box::new(move |e| { let _ = tx.send(e); }));
    let shm = Shm::bind(&globals, &qh).expect("wl_shm"); let pool = SlotPool::new(1152 * 799 * 4 * 2, &shm).expect("memory"); let viewer = globals.bind::<WpViewporter, _, _>(&qh, 1..=1, Own).ok();
    let mut app = App { t0: Instant::now(), reg: RegistryState::new(&globals), out: OutputState::new(&globals, &qh), seat: SeatState::new(&globals, &qh), shm, pool, comp: CompositorState::bind(&globals, &qh).expect("wl_compositor"), xdg: XdgShell::bind(&globals, &qh).expect("xdg_shell"), layers: LayerShell::bind(&globals, &qh).ok(), fracs: globals.bind::<WpFractionalScaleManagerV1, _, _>(&qh, 1..=1, Own).ok(), viewer, surf: vec![], others: vec![], shapes: CursorShapeManager::bind(&globals, &qh).ok(), shape: None, pointer: None, keys: None, enter: 0, cur: -1, on: 0, exit: false, map: None, mods: kbvm::Components::default(), repeat: None, rate: (0.6, 0.04), paints: (0, 0.0, 0.0), screens: 0, dnd: Default::default() }; app.dnd.man = smithay_client_toolkit::data_device_manager::DataDeviceManagerState::bind(&globals, &qh).ok();
    q.roundtrip(&mut app).unwrap(); let t = app.now(); anim::set_now(t); io::set_now(t); let (win, others) = match boot(|| app.screens()) { Ok(w) => w, Err(m) => { eprintln!("{m}"); if !many { let _ = std::fs::remove_file(&sock); } std::process::exit(4) } }; app.others = others; if let Some(p) = page { crate::go(win, p) } let sc = js::eval("Quickshell.screens[0] || null", "").unwrap(); put(win, at("screen"), V::J(sc)); app.add(win, &qh); let (w, h) = (app.surf[0].w, app.surf[0].h); put(win, A().width, V::F(w as f64)); put(win, A().height, V::F(h as f64));
    let mut el: EventLoop<App> = EventLoop::try_new().unwrap(); WaylandSource::new(conn, q).insert(el.handle()).unwrap(); el.handle().insert_source(rx, move |ev, _, a: &mut App| if let channel::Event::Msg(ev) = ev { io::set_now(a.now()); anim::set_now(a.now()); match ev { Ev::Show(t) => match t.trim().parse::<usize>() { Ok(p) => crate::go(win, p), Err(_) => { a.exit = true } }, Ev::Dropped(n, t) => dnd::came(a, n, t), ev => io::got(ev) } }).unwrap();
    let _ = std::fs::create_dir_all(format!("{}/.cache/rice", crate::home())); if !many { let _ = std::fs::write(format!("{}/.cache/rice/settings-rs-pid", crate::home()), std::process::id().to_string()); } let mut tidy = t + 5.0; let mut wink = 0.0f64;
    while !app.exit {
        let now = app.now(); io::due(now); anim::set_now(now); if let Some((k, at_, every)) = app.repeat { if now >= at_ { app.repeat = Some((k, now + every, every)); app.key(k, true, true) } } if e().clean || now > tidy { let c = std::mem::take(&mut e().clean); if c { js::gc() } img::tidy(); if c { draw::tidy(); io::trim() } tidy = now + 10.0 } app.drag_out(&qh); app.windows(&qh); if app.exit { break }
        let typing = { let h = input::holder(); h != 0 && ob(h).ty == T::TextInput }; if typing && now >= wink { wink = now + 0.5; e().redraw = true }
        let live = anim::busy() || input::busy() || crate::media::busy(); let free = app.surf.iter().any(|s| s.ready && !s.waiting);
        if free && (live || e().redraw || app.surf.iter().any(|s| s.dirty)) { anim::tick(now); input::tick(now); crate::media::tick(); eng::flush(); let moved = std::mem::take(&mut e().redraw); for k in 0..app.surf.len() { app.draw(k, &qh, now) } e().redraw = !e().queue.is_empty() || !e().fire.is_empty(); if moved { input::again(app.surf[0].win) } let c = input::cursor(); if c != app.cur { if let Some(d) = &app.shape { d.set_shape(app.enter, match c { 13 => Shape::Pointer, 4 => Shape::Text, 17 => Shape::Grab, 18 => Shape::Grabbing, 5 => Shape::NsResize, 6 => Shape::EwResize, 9 => Shape::AllScroll, 2 => Shape::Crosshair, 14 => Shape::NotAllowed, _ => Shape::Default }); app.cur = c } } }
        let now = app.now(); let mut t = io::next().min(tidy).min(now + 1.0); if typing { t = t.min(wink) } if let Some(r) = app.repeat { t = t.min(r.1) } if app.surf.iter().any(|s| s.ready && !s.waiting) && (e().redraw || anim::busy() || crate::media::busy()) { t = now } if el.dispatch(Some(Duration::from_secs_f64((t - now).clamp(0.0, 1.0))), &mut app).is_err() { break }
    }
    if std::env::var_os("RICE_RS_TIMES").is_some() { eprintln!("{} pictures, {:.2} ms each, {:.1} at most, {} objects", app.paints.0, app.paints.1 / app.paints.0.max(1) as f64 * 1000.0, app.paints.2 * 1000.0, e().objs.iter().flatten().count()) }
    if !many { let _ = std::fs::remove_file(&sock); } crate::qt::stop(); for i in 1..e().objs.len() as Id { if alive(i) && ob(i).ty == T::Process { crate::io::gone(i) } } std::process::exit(0)
}

// ---------- Wayland ----------
struct Own;
impl Dispatch2<WpViewporter, App> for Own { fn event(&self, _: &mut App, _: &WpViewporter, _: <WpViewporter as Proxy>::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<WpViewport, App> for Own { fn event(&self, _: &mut App, _: &WpViewport, _: <WpViewport as Proxy>::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<WpFractionalScaleManagerV1, App> for Own { fn event(&self, _: &mut App, _: &WpFractionalScaleManagerV1, _: <WpFractionalScaleManagerV1 as Proxy>::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<WpFractionalScaleV1, App> for Own { fn event(&self, a: &mut App, f: &WpFractionalScaleV1, e: wp_fractional_scale_v1::Event, _: &Connection, _: &QueueHandle<App>) { if let wp_fractional_scale_v1::Event::PreferredScale { scale } = e { for s in &mut a.surf { if s.frac.as_ref() == Some(f) { s.scale = scale as f64 / 120.0; s.dirty = true } } } } }
impl Dispatch2<wl_keyboard::WlKeyboard, App> for Own {
    fn event(&self, a: &mut App, _: &wl_keyboard::WlKeyboard, e: wl_keyboard::Event, _: &Connection, _: &QueueHandle<App>) {
        use wl_keyboard::{Event as E, KeyState}; anim::set_now(a.now()); io::set_now(a.now());
        match e {
            E::Keymap { format: WEnum::Value(wl_keyboard::KeymapFormat::XkbV1), fd, size } => { let f = std::fs::File::from(fd); if let Ok(m) = unsafe { memmap2::MmapOptions::new().len(size as usize).map_copy_read_only(&f) } { let d = &m[..]; let d = &d[..d.iter().position(|b| *b == 0).unwrap_or(d.len())]; let c = kbvm::xkb::Context::builder().build(); if let Ok(k) = c.keymap_from_bytes(kbvm::xkb::diagnostic::WriteToLog, None, d) { a.map = Some(k.to_builder().build_lookup_table()) } } }
            E::Modifiers { mods_depressed, mods_latched, mods_locked, group, .. } => { let m = &mut a.mods; m.mods_pressed = kbvm::ModifierMask(mods_depressed); m.mods_latched = kbvm::ModifierMask(mods_latched); m.mods_locked = kbvm::ModifierMask(mods_locked); m.group_locked = kbvm::GroupIndex(group); m.update_effective(); let b = mods_depressed | mods_latched; input::set_mods((if b & 1 != 0 { 0x02000000 } else { 0 }) | (if b & 4 != 0 { 0x04000000 } else { 0 }) | (if b & 8 != 0 { 0x08000000 } else { 0 }) | (if b & 64 != 0 { 0x10000000 } else { 0 })) }
            E::Key { key, state: WEnum::Value(KeyState::Pressed), .. } => { a.key(key, true, false); let rep = a.map.as_ref().is_some_and(|m| m.repeats(kbvm::Keycode::from_evdev(key))); a.repeat = if rep && a.rate.1 > 0.0 { Some((key, a.now() + a.rate.0, a.rate.1)) } else { None } }
            E::Key { key, .. } => { if a.repeat.is_some_and(|r| r.0 == key) { a.repeat = None } a.key(key, false, false) } E::Leave { .. } => { a.repeat = None; a.mods = kbvm::Components::default(); input::set_mods(0) } E::RepeatInfo { rate, delay } => a.rate = (delay as f64 / 1000.0, if rate > 0 { 1.0 / rate as f64 } else { 0.0 }), _ => {}
        }
    }
}
impl PointerHandler for App {
    fn pointer_frame(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &wl_pointer::WlPointer, ev: &[PointerEvent]) {
        let now = self.now(); anim::set_now(now); io::set_now(now);
        for ev in ev { let Some(win) = self.surf.iter().find(|s| s.sf == ev.surface).map(|s| s.win) else { continue }; let (x, y) = ev.position; let btn = |b: u32| match b { 0x110 => 1, 0x111 => 2, 0x112 => 4, 0x113 => 8, 0x114 => 16, _ => 0 };
            match ev.kind {
                PointerEventKind::Enter { serial } => { self.enter = serial; self.cur = -1; self.on = win; input::moved(win, x, y, now); e().redraw = true } PointerEventKind::Leave { .. } => { self.on = 0; input::left() } PointerEventKind::Motion { .. } => input::moved(win, x, y, now),
                PointerEventKind::Press { button, serial, .. } => { self.dnd.serial = serial; let b = btn(button); if b != 0 { input::pressed(win, b, x, y, now) } } PointerEventKind::Release { button, .. } => { let b = btn(button); if b != 0 { input::released(win, b, x, y, now) } }
                PointerEventKind::Axis { vertical, horizontal, source, .. } => { let mouse = !matches!(source, Some(wl_pointer::AxisSource::Finger | wl_pointer::AxisSource::Continuous)); let g = |a: &smithay_client_toolkit::seat::pointer::AxisScroll| { let v = if a.value120 != 0 { a.value120 as f64 } else { a.discrete as f64 * 120.0 }; if v != 0.0 { (-v, 0.0) } else if mouse { (-a.absolute * 8.0, 0.0) } else { (-a.absolute * 12.0, -a.absolute) } }; let (v, h) = (g(&vertical), g(&horizontal)); if v.0 != 0.0 || h.0 != 0.0 { input::wheel(win, x, y, (h.0, v.0), (h.1, v.1), mouse) } }
            } eng::flush() }
    }
}
impl SeatHandler for App {
    fn seat_state(&mut self) -> &mut SeatState { &mut self.seat } fn new_seat(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_seat::WlSeat) {} fn remove_seat(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_seat::WlSeat) {}
    fn new_capability(&mut self, _: &Connection, qh: &QueueHandle<Self>, seat: wl_seat::WlSeat, c: Capability) { if c == Capability::Keyboard && self.keys.is_none() { self.keys = Some(seat.get_keyboard(qh, Own)) } if self.dnd.dev.is_none() { self.dnd.dev = self.dnd.man.as_ref().map(|m| m.get_data_device(qh, &seat)) } if c == Capability::Pointer && self.pointer.is_none() { if let Ok(p) = self.seat.get_pointer(qh, &seat) { self.shape = self.shapes.as_ref().map(|s| s.get_shape_device(&p, qh)); self.pointer = Some(p) } } }
    fn remove_capability(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_seat::WlSeat, c: Capability) { if c == Capability::Keyboard { if let Some(k) = self.keys.take() { k.release() } self.repeat = None } if c == Capability::Pointer { self.shape = None; if let Some(p) = self.pointer.take() { p.release() } } }
}
impl App { fn sized(&mut self, k: usize, w: u32, h: u32) { let s = &mut self.surf[k]; if w > 0 { s.w = w } if h > 0 { s.h = h } s.ready = true; s.dirty = true; s.waiting = false; let (i, w, h) = (s.win, s.w as f64, s.h as f64); if num(i, A().width) != w { put(i, A().width, V::F(w)); } if num(i, A().height) != h { put(i, A().height, V::F(h)); } } }
impl WindowHandler for App {
    fn request_close(&mut self, _: &Connection, _: &QueueHandle<Self>, w: &Window) { if let Some(s) = self.surf.iter().find(|s| matches!(&s.role, Role::Win(x) if x == w)) { put(s.win, A().visible, V::B(false)); } }
    fn configure(&mut self, _: &Connection, _: &QueueHandle<Self>, w: &Window, c: WindowConfigure, _: u32) { if let Some(k) = self.surf.iter().position(|s| matches!(&s.role, Role::Win(x) if x == w)) { self.sized(k, c.new_size.0.map(|v| v.get().max(200)).unwrap_or(0), c.new_size.1.map(|v| v.get().max(200)).unwrap_or(0)) } }
}
impl LayerShellHandler for App {
    fn closed(&mut self, _: &Connection, _: &QueueHandle<Self>, l: &LayerSurface) { self.surf.retain(|s| !matches!(&s.role, Role::Lay(x) if x == l)) }
    fn configure(&mut self, _: &Connection, _: &QueueHandle<Self>, l: &LayerSurface, c: LayerSurfaceConfigure, _: u32) { if let Some(k) = self.surf.iter().position(|s| matches!(&s.role, Role::Lay(x) if x == l)) { self.sized(k, c.new_size.0, c.new_size.1) } }
}
impl CompositorHandler for App {
    fn scale_factor_changed(&mut self, _: &Connection, _: &QueueHandle<Self>, sf: &WlSurface, f: i32) { for s in &mut self.surf { if &s.sf == sf && s.frac.is_none() { s.scale = f as f64; s.dirty = true } } } fn transform_changed(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlSurface, _: wl_output::Transform) {}
    fn frame(&mut self, _: &Connection, _: &QueueHandle<Self>, sf: &WlSurface, _: u32) { for s in &mut self.surf { if &s.sf == sf { s.waiting = false } } } fn surface_enter(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlSurface, _: &wl_output::WlOutput) {} fn surface_leave(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &WlSurface, _: &wl_output::WlOutput) {}
}
impl OutputHandler for App { fn output_state(&mut self) -> &mut OutputState { &mut self.out } fn new_output(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_output::WlOutput) {} fn update_output(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_output::WlOutput) {} fn output_destroyed(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_output::WlOutput) {} }
impl ShmHandler for App { fn shm_state(&mut self) -> &mut Shm { &mut self.shm } }
impl ProvidesRegistryState for App { fn registry(&mut self) -> &mut RegistryState { &mut self.reg } registry_handlers![OutputState, SeatState]; }
delegate_registry!(App);
smithay_client_toolkit::delegate_dispatch2!(App);
#[allow(unused)] fn _j(_: Jv) {}
