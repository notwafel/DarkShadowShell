//! rice-settings-rs [PAGE]: the Settings of DarkShadowShell, drawn by Rust alone (no Qt, no graphics driver).
//! It opens on that page; when it is open already it goes there, and without a page it closes (like rice-settings).
//! rice-settings-rs --shot FILE.png PAGE WIDTH HEIGHT [SCALE [SECONDS [SCROLL]]]: a picture of it, without a window (tests).
mod anim; mod gfx; mod pages; mod state; mod sys; mod text; mod theme; mod ui; mod view;
use gfx::{Canvas, TILE};
use smithay_client_toolkit::{compositor::{CompositorHandler, CompositorState, FrameCallbackData}, delegate_registry, dispatch2::Dispatch2, output::{OutputHandler, OutputState}, reexports::{calloop::{channel, EventLoop}, calloop_wayland_source::WaylandSource, protocols::wp::{cursor_shape::v1::client::wp_cursor_shape_device_v1::{Shape, WpCursorShapeDeviceV1}, fractional_scale::v1::client::{wp_fractional_scale_manager_v1::WpFractionalScaleManagerV1, wp_fractional_scale_v1::{self, WpFractionalScaleV1}}, viewporter::client::{wp_viewport::WpViewport, wp_viewporter::WpViewporter}}},
    registry::{ProvidesRegistryState, RegistryState}, registry_handlers, seat::{pointer::{cursor_shape::CursorShapeManager, PointerEvent, PointerEventKind, PointerHandler}, Capability, SeatHandler, SeatState}, shell::{xdg::{window::{Window, WindowConfigure, WindowDecorations, WindowHandler}, XdgShell}, WaylandSurface}, shm::{slot::{Buffer, SlotPool}, Shm, ShmHandler}};
use state::S;
use std::{io::{Read, Write}, os::unix::net::{UnixListener, UnixStream}, path::PathBuf, time::{Duration, Instant, SystemTime}};
use sys::Ev;
use theme::{conf, home, Prefs, Seed};
use ui::{Lang, Ui};
use wayland_client::{globals::registry_queue_init, protocol::{wl_keyboard, wl_output, wl_pointer, wl_seat, wl_shm, wl_surface}, Connection, Proxy, QueueHandle, WEnum};

/// everything but the window: what is drawn and what it knows
struct Core { ui: Ui, s: S, seed: Seed, dir: PathBuf, stamps: Vec<Option<SystemTime>>, next_look: f64, clock: i64 }
const FILES: [&str; 8] = ["colors.css", "tone.json", "minimal.json", "glass.json", "settings-app.json", "fonts.json", "sfx.json", "../../.cache/rice/flat"];
fn stamps() -> Vec<Option<SystemTime>> { FILES.iter().map(|f| std::fs::metadata(conf(f)).and_then(|m| m.modified()).ok()).collect() }
fn letters(p: &Prefs) -> text::Text {
    let j = theme::read("fonts.json"); let old = j["v"].as_f64().unwrap_or(if j.is_null() { 2.0 } else { 1.0 }) < 2.0; let g = |k: &str| { let v = j[k].as_str().unwrap_or("").to_string(); if old && v == "JetBrainsMono Nerd Font" { String::new() } else { v } };
    let mut t = text::Text::new(&|k| match k { text::Kind::Main => g("main"), text::Kind::Title => g("title"), text::Kind::Number => g("numbers"), text::Kind::Reading => g("reading"), text::Kind::Mono => g("mono"), text::Kind::Icons => g("icons"), text::Kind::Symbols => String::new() }); t.size = p.text; t.round = p.round; t
}
impl Core {
    fn new() -> Self {
        let p = Prefs::load(); let seed = Seed::load(); let dir = std::env::var_os("RICE_SETTINGS_DIR").map(PathBuf::from).unwrap_or_else(|| home().join(".config/quickshell/rice-settings")); let lang = Lang::load(&p.lang, &dir); let tx = letters(&p); let m = theme::roles(seed.accent, seed.light, seed.sq, seed.light as u8 as f32, p.tint / 100.0, 1.0);
        Core { ui: Ui::new(Canvas::new(), tx, m, p, lang), s: S::new(), seed, dir, stamps: stamps(), next_look: 0.0, clock: 0 }
    }
    /// a file of the shell was written (another theme, another wallpaper, this window's own settings)
    fn watch(&mut self) -> bool {
        let n = stamps(); if n == self.stamps { return false } let old = std::mem::replace(&mut self.stamps, n); let ch = |i: usize| old[i] != self.stamps[i]; let fonts = ch(5); if ch(6) { self.ui.sfx = ui::Sfx::load() }
        self.seed = Seed::load(); if ch(4) { let p = Prefs::load(); let l = p.lang != self.ui.p.lang; let (t, r, sz) = (p.text, p.round, p.size != self.ui.p.size); self.ui.p = p; if l { self.ui.lang = Lang::load(&self.ui.p.lang, &self.dir); self.s.forget_index() } if sz { self.s.resize = true } if self.ui.tx.size != t || self.ui.tx.round != r { self.ui.tx.size = t; self.ui.tx.round = r; self.ui.tx.forget() } } if fonts { self.ui.tx = letters(&self.ui.p) } true
    }
    fn solid(&self) -> f32 { let p = &self.ui.p; if self.seed.flat || self.seed.min_solid { 1.0 } else if self.seed.noblur || self.s.noblur { 0.97 } else if p.with_glass { self.seed.glass } else { 1.0 - p.clear / 100.0 * if self.seed.light { 0.7 } else { 1.0 } } }
    /// one picture; `now` in seconds
    fn build(&mut self, now: f64, w: f32, h: f32, scale: f32) {
        if self.next_look == 0.0 { self.next_look = now + 1.0 }
        let min = now as i64 / 60; if min != self.clock { self.clock = min; self.s.uptime() } if let Some(t) = self.s.stamp.get("sv").copied() { if now >= t { self.s.stamp.remove("sv"); self.s.services() } }
        if let Some(l) = self.s.tone.take() { self.seed.light = l } self.ui.an.begin(now); self.ui.begin(); let day = self.ui.an.to(ui::id("day", 0), self.seed.light as u8 as f32, 420.0, anim::Ease::InOutCubic); let tint = self.ui.an.to(ui::id("tint", 0), self.ui.p.tint / 100.0, if self.s.drag.is_some() { 0.0 } else { 260.0 }, anim::Ease::OutCubic); let solid = self.solid(); let solid = self.ui.an.to(ui::id("solid", 0), solid, 240.0, anim::Ease::Lin);
        self.ui.m = theme::roles(self.seed.accent, self.seed.light, self.seed.sq, day, tint, if solid >= 0.96 { 1.0 } else { (solid * 0.94).max(0.42) });
        let (pw, ph) = ((w * scale).round() as i32, (h * scale).round() as i32); self.ui.cv.begin(pw, ph, scale); view::frame(&mut self.ui, &mut self.s, w, h, solid); self.ui.end();
    }
    fn got(&mut self, e: Ev) { match e { Ev::Got("pic", t) => self.s.got_pic(&t), Ev::Got(tag, t) => self.s.got(&mut self.ui, tag, t), Ev::Show(_) => {} } }
}

struct Buf { b: Buffer, tiles: Vec<u64>, w: i32, h: i32 }
struct App {
    core: Core, t0: Instant, reg: RegistryState, out: OutputState, seat: SeatState, shm: Shm, pool: SlotPool, bufs: Vec<Buf>, window: Window, w: u32, h: u32, scale: f64, frac: bool, view: Option<WpViewport>, shapes: Option<CursorShapeManager>, shape: Option<WpCursorShapeDeviceV1>, pointer: Option<wl_pointer::WlPointer>, keys: Option<wl_keyboard::WlKeyboard>, enter: u32, cur: Option<Shape>,
    ready: bool, waiting: bool, dirty: bool, exit: bool, map: Option<kbvm::lookup::LookupTable>, mods: kbvm::Components, repeat: Option<(u32, f64, f64)>, rate: (f64, f64), free: f64, paints: (u64, f64),
}
impl App {
    fn now(&self) -> f64 { self.t0.elapsed().as_secs_f64() + 10.0 }
    fn draw(&mut self, qh: &QueueHandle<Self>) {
        if !self.ready || self.waiting { return } let t = Instant::now(); let now = self.now(); let sc = self.scale as f32; self.dirty = false; if self.core.s.opened == 0.0 { self.core.s.opened = now } self.core.build(now, self.w as f32, self.h as f32, sc);
        if self.core.s.quit { self.exit = true; return } if self.core.s.resize { self.core.s.resize = false; self.size() }
        let (pw, ph) = (self.core.ui.cv.pw, self.core.ui.cv.ph); self.bufs.retain(|b| b.w == pw && b.h == ph); let tiles = self.core.ui.cv.tiles(); let mut at = None; for (i, b) in self.bufs.iter().enumerate() { if self.pool.canvas(&b.b).is_some() { at = Some(i); if i + 1 == self.bufs.len() { break } } }
        let i = match at { Some(i) => i, None => { let Ok((b, _)) = self.pool.create_buffer(pw, ph, pw * 4, wl_shm::Format::Argb8888) else { return }; self.bufs.push(Buf { b, tiles: vec![], w: pw, h: ph }); self.bufs.len() - 1 } };
        let sf = self.window.wl_surface().clone(); let old = std::mem::take(&mut self.bufs[i].tiles); let tw = (pw + TILE - 1) / TILE; let mut rects: Vec<[i32; 4]> = vec![];
        for ty in 0..(ph + TILE - 1) / TILE { let mut x = 0; while x < tw { let ch = |x: i32| old.get((ty * tw + x) as usize) != Some(&tiles[(ty * tw + x) as usize]); if !ch(x) { x += 1; continue } let a = x; while x < tw && ch(x) { x += 1 } let r = [a * TILE, ty * TILE, (x * TILE).min(pw), ((ty + 1) * TILE).min(ph)]; match rects.last_mut() { Some(l) if l[0] == r[0] && l[2] == r[2] && l[3] == r[1] => l[3] = r[3], _ => rects.push(r) } } }
        if !rects.is_empty() {
            if let Some(cv) = self.pool.canvas(&self.bufs[i].b) { let (_, px, _) = unsafe { cv.align_to_mut::<u32>() }; self.core.ui.cv.paint(px, &rects, &mut self.core.ui.tx); }
            for r in &rects { sf.damage_buffer(r[0], r[1], r[2] - r[0], r[3] - r[1]) } let _ = self.bufs[i].b.attach_to(&sf); if let Some(v) = &self.view { v.set_destination(self.w as i32, self.h as i32) } else { sf.set_buffer_scale(self.scale.round() as i32) }
        }
        self.bufs[i].tiles = tiles; let last = self.bufs.len() - 1; self.bufs.swap(i, last); if self.bufs.len() > 3 { self.bufs.remove(0); }
        self.paints.0 += 1; self.paints.1 += t.elapsed().as_secs_f64();
        if self.core.ui.an.busy || !rects.is_empty() { sf.frame(qh, FrameCallbackData(sf.clone())); self.waiting = true } sf.commit(); if self.core.ui.an.busy { self.dirty = true }
        let i = &self.core.ui.i; let want = if i.text { Shape::Text } else if i.cursor { Shape::Pointer } else { Shape::Default }; if self.cur != Some(want) { if let Some(d) = &self.shape { d.set_shape(self.enter, want); self.cur = Some(want) } }
    }
    fn size(&mut self) { let (w, h) = want(self.screen(), self.core.ui.p.size); self.window.set_min_size(Some((w, h))); self.window.set_max_size(Some((w, h))); self.window.commit(); self.free = self.now() + 1.2; sys::run(&["rice-settings-size", &w.to_string(), &h.to_string()]) }
    fn screen(&self) -> (i32, i32) { self.out.outputs().next().and_then(|o| self.out.info(&o)).and_then(|i| i.logical_size.or_else(|| i.modes.iter().find(|m| m.current).map(|m| (m.dimensions.0 / i.scale_factor, m.dimensions.1 / i.scale_factor)))).unwrap_or((1920, 1080)) }
    fn key(&mut self, code: u32) {
        let Some(map) = &self.map else { return }; let l = map.lookup(self.mods.group, self.mods.mods, kbvm::Keycode::from_evdev(code)); let (mut sym, mut ch) = (0u32, None); for k in l { sym = k.keysym().0; ch = k.char() }
        let now = self.now(); let c = &mut self.core; let f = c.s.find.on; self.dirty = true; c.s.awake = now;
        match sym { 0xff1b if f || !c.s.find.text.is_empty() => { c.s.find.text.clear(); c.s.find.hits.clear(); c.s.find.on = false } 0xff1b => { self.exit = true; return }
            0xff54 if f => c.s.find.sel = (c.s.find.sel + 1).min(c.s.find.hits.len().saturating_sub(1)), 0xff52 if f => c.s.find.sel = c.s.find.sel.saturating_sub(1), 0xff0d | 0xff8d if f => { let i = c.s.find.sel; view::open_hit(&mut c.ui, &mut c.s, i) }
            0xff08 if f => { c.s.find.text.pop(); c.s.look(&c.ui, &c.dir) } 0xff55 | 0xff56 if !f => { let h = c.s.tall * 0.8; let p = c.s.page; if let Some(sc) = c.s.scroll.get_mut(&p) { let from = if sc.gliding { sc.goal } else { sc.y }; sc.run(from + if sym == 0xff56 { h } else { -h }, 0.13, now) } }
            _ => if let (true, Some(ch)) = (f, ch) { if !ch.is_control() { c.ui.play("type"); c.s.find.text.push(ch); c.s.look(&c.ui, &c.dir) } } }
        if f && !c.s.find.hits.is_empty() { let t = c.s.find.sel as f32 * 56.0; let sc = &mut c.s.find.scroll; let view = c.s.tall - 170.0; if t < sc.y { sc.run(t, 0.1, now) } else if t + 54.0 > sc.y + view { sc.run(t + 54.0 - view, 0.1, now) } }
    }
}
fn want((sw, sh): (i32, i32), k: f32) -> (u32, u32) { let (w, h) = (sw as f32, sh as f32); let ww = (1000f32.min(w - 40.0).max(1180f32.min((w * 0.6).round())) * k).round().min(w - 20.0); let hh = (680f32.min(h - 60.0).max(820f32.min((h * 0.74).round())) * k).round().min(h - 40.0); (ww as u32, hh as u32) }

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect(); if args.first().map(String::as_str) == Some("--version") { println!("rice-settings-rs {}", env!("CARGO_PKG_VERSION")); return } if args.first().map(String::as_str) == Some("--has") { std::process::exit(if args.get(1).and_then(|p| p.parse().ok()).is_some_and(pages::ported) { 0 } else { 1 }) } if args.first().map(String::as_str) == Some("--shot") { shot(&args[1..]); return }
    let close = args.first().map(String::as_str) == Some("--close"); let page: Option<usize> = args.first().and_then(|a| a.parse().ok());
    // one window: a second start talks to the first
    let sock = PathBuf::from(std::env::var("XDG_RUNTIME_DIR").unwrap_or_else(|_| "/tmp".into())).join("rice-settings-rs.sock");
    if let Ok(mut c) = UnixStream::connect(&sock) { let _ = c.write_all(page.map(|p| p.to_string()).unwrap_or_else(|| "close".into()).as_bytes()); return } if close { return }
    let _ = std::fs::remove_file(&sock); if let Ok(l) = UnixListener::bind(&sock) { let _ = std::thread::Builder::new().stack_size(64 << 10).spawn(move || for c in l.incoming().flatten() { let mut s = String::new(); let _ = c.take(32).read_to_string(&mut s); sys::tell(Ev::Show(s)) }); }
    let conn = match Connection::connect_to_env() { Ok(c) => c, Err(e) => { eprintln!("no Wayland: {e}"); std::process::exit(3) } }; let (globals, mut q) = registry_queue_init(&conn).unwrap(); let qh = q.handle();
    let comp = CompositorState::bind(&globals, &qh).expect("wl_compositor"); let xdg = XdgShell::bind(&globals, &qh).expect("xdg_shell"); let shm = Shm::bind(&globals, &qh).expect("wl_shm");
    let sf = comp.create_surface(&qh); let view = globals.bind::<WpViewporter, _, _>(&qh, 1..=1, Own).ok().map(|v| v.get_viewport(&sf, &qh, Own)); let frac = if view.is_some() { globals.bind::<WpFractionalScaleManagerV1, _, _>(&qh, 1..=1, Own).ok().map(|f| f.get_fractional_scale(&sf, &qh, Own)) } else { None };
    // never translated: Hyprland and niri find the window by this title (its blur, size and floating rules)
    let window = xdg.create_window(sf, WindowDecorations::RequestServer, &qh); window.set_title("Rice Settings"); window.set_app_id("org.quickshell"); let pool = SlotPool::new(1152 * 799 * 4 * 2, &shm).expect("memory");
    let mut core = Core::new(); if let Some(p) = page { if p < core.s.tab.pages.len() && !core.s.tab.pages[p].0.is_empty() { core.s.page = p; core.s.hero = p; let g = core.s.tab.rail_of(p); core.s.last_in.insert(g, p); } }
    let mut app = App { core, t0: Instant::now(), reg: RegistryState::new(&globals), out: OutputState::new(&globals, &qh), seat: SeatState::new(&globals, &qh), shm, pool, bufs: vec![], window, w: 1152, h: 799, scale: 1.0, frac: frac.is_some(), view, shapes: CursorShapeManager::bind(&globals, &qh).ok(), shape: None, pointer: None, keys: None, enter: 0, cur: None, ready: false, waiting: false, dirty: true, exit: false, map: None, mods: kbvm::Components::default(), repeat: None, rate: (0.6, 0.04), free: 0.0, paints: (0, 0.0) };
    q.roundtrip(&mut app).unwrap(); let (w, h) = want(app.screen(), app.core.ui.p.size); app.w = w; app.h = h; app.window.set_min_size(Some((w, h))); app.window.set_max_size(Some((w, h))); app.window.commit(); app.free = app.now() + 1.2;
    let mut el: EventLoop<App> = EventLoop::try_new().unwrap(); WaylandSource::new(conn, q).insert(el.handle()).unwrap(); let (tx, rx) = channel::channel::<Ev>(); sys::listen(Box::new(move |e| { let _ = tx.send(e); }));
    el.handle().insert_source(rx, |e, _, a: &mut App| if let channel::Event::Msg(e) = e { a.dirty = true; match e { Ev::Show(t) => match t.trim().parse::<usize>() { Ok(p) => { let n = a.now(); a.core.s.go(p, n, false) } Err(_) => a.exit = true }, e => a.core.got(e) } }).unwrap();
    app.core.s.start(); let (now, me) = (app.now(), std::process::id()); let _ = std::fs::create_dir_all(home().join(".cache/rice")); let _ = std::fs::write(home().join(".cache/rice/settings-rs-pid"), me.to_string()); let mut sized = now + 0.6;
    while !app.exit {
        let now = app.now(); if sized > 0.0 && now >= sized && app.ready { sized = 0.0; let (w, h) = (app.w.to_string(), app.h.to_string()); sys::run(&["rice-settings-size", &w, &h]) }
        if app.free > 0.0 && now >= app.free { app.free = 0.0; app.window.set_min_size(None); app.window.set_max_size(None); app.window.commit() }
        if now >= app.core.next_look { app.core.next_look = now + 1.0; if app.core.watch() { app.dirty = true } let min = now as i64 / 60; if min != app.core.clock { app.dirty = true } }
        if let Some((k, at, every)) = app.repeat { if now >= at { app.repeat = Some((k, now + every, every)); app.key(k) } }
        let soon = app.core.ui.soon; if soon > 0.0 && now >= soon { app.dirty = true; app.core.ui.soon = 0.0 }
        if app.dirty && !app.waiting { app.draw(&qh) }
        let mut t = app.core.next_look; for x in [app.core.ui.soon, app.free, sized, app.repeat.map(|r| r.1).unwrap_or(0.0)] { if x > 0.0 { t = t.min(x) } } if app.dirty && !app.waiting { t = now }
        if el.dispatch(Some(Duration::from_secs_f64((t - app.now()).clamp(0.0, 1.0))), &mut app).is_err() { break }
    }
    if std::env::var_os("RICE_RS_TIMES").is_some() { eprintln!("{} pictures, {:.2} ms each", app.paints.0, app.paints.1 / app.paints.0.max(1) as f64 * 1000.0) }
    let _ = std::fs::remove_file(&sock); app.core.s.live.clear();
}

/// a picture without a window: what the tests compare
fn shot(a: &[String]) {
    let g = |i: usize, d: f32| a.get(i).and_then(|v| v.parse::<f32>().ok()).unwrap_or(d); let (w, h, sc, secs, scroll) = (g(2, 1152.0), g(3, 799.0), g(4, 1.0), g(5, 3.0), g(6, 0.0)); let (tx, rx) = std::sync::mpsc::channel(); sys::listen(Box::new(move |e| { let _ = tx.send(e); }));
    let mut c = Core::new(); c.s.fixed = true; let p = g(1, 0.0) as usize; c.s.page = p; c.s.hero = p; c.s.start(); let t0 = Instant::now(); while t0.elapsed().as_secs_f32() < secs { if let Ok(e) = rx.recv_timeout(Duration::from_millis(50)) { c.got(e) } }
    if let Ok(q) = std::env::var("RICE_RS_FIND") { c.s.find.text = q; c.s.find.on = true; c.s.look(&c.ui, &c.dir) }
    let tb = Instant::now(); if std::env::var_os("RICE_RS_BENCH").is_some() { c.s.fixed = false; let mut last: Vec<u64> = vec![]; let mut ch = 0usize; for i in 0..400 { c.s.awake = 30.0 + i as f64 * 0.016; c.build(30.0 + i as f64 * 0.016, w, h, sc); let t = c.ui.cv.tiles(); ch += t.iter().zip(&last).filter(|(a, b)| a != b).count(); last = t } eprintln!("working one out: {:.2} ms, {:.0} of {} squares change", tb.elapsed().as_secs_f64() * 1000.0 / 400.0, ch as f64 / 400.0, last.len()) }
    for i in 0..200 { c.build(20.0 + i as f64 * 0.016, w, h, sc); if i == 1 { if let Some(q) = c.s.scroll.get_mut(&p) { q.y = scroll.min(q.max) } } while let Ok(e) = rx.try_recv() { c.got(e) } }
    let (pw, ph) = (c.ui.cv.pw, c.ui.cv.ph); let mut px = vec![0u32; (pw * ph) as usize]; let t = Instant::now(); let n = std::env::var("RICE_RS_BENCH").ok().and_then(|v| v.parse().ok()).unwrap_or(1); for _ in 0..n { c.ui.cv.paint(&mut px, &[[0, 0, pw, ph]], &mut c.ui.tx) } if n > 1 { eprintln!("a whole picture: {:.2} ms, {} things", t.elapsed().as_secs_f64() * 1000.0 / n as f64, c.ui.cv.items.len()) }
    let mut im = image::RgbaImage::new(pw as u32, ph as u32); for (o, v) in im.pixels_mut().zip(&px) { let al = v >> 24; let q = |s: u32| if al == 0 { 0 } else { (((v >> s & 255) * 255 + al / 2) / al).min(255) as u8 }; *o = image::Rgba([q(16), q(8), q(0), al as u8]) } im.save(&a[0]).expect("the picture");
}

// ---------- Wayland ----------
struct Own;
impl Dispatch2<WpViewporter, App> for Own { fn event(&self, _: &mut App, _: &WpViewporter, _: <WpViewporter as Proxy>::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<WpViewport, App> for Own { fn event(&self, _: &mut App, _: &WpViewport, _: <WpViewport as Proxy>::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<WpFractionalScaleManagerV1, App> for Own { fn event(&self, _: &mut App, _: &WpFractionalScaleManagerV1, _: <WpFractionalScaleManagerV1 as Proxy>::Event, _: &Connection, _: &QueueHandle<App>) {} }
impl Dispatch2<WpFractionalScaleV1, App> for Own { fn event(&self, a: &mut App, _: &WpFractionalScaleV1, e: wp_fractional_scale_v1::Event, _: &Connection, _: &QueueHandle<App>) { if let wp_fractional_scale_v1::Event::PreferredScale { scale } = e { a.scale = scale as f64 / 120.0; a.dirty = true } } }
impl Dispatch2<wl_keyboard::WlKeyboard, App> for Own {
    fn event(&self, a: &mut App, _: &wl_keyboard::WlKeyboard, e: wl_keyboard::Event, _: &Connection, _: &QueueHandle<App>) {
        use wl_keyboard::{Event as E, KeyState};
        match e {
            E::Keymap { format: WEnum::Value(wl_keyboard::KeymapFormat::XkbV1), fd, size } => { let f = std::fs::File::from(fd); if let Ok(m) = unsafe { memmap2::MmapOptions::new().len(size as usize).map_copy_read_only(&f) } { let d = &m[..]; let d = &d[..d.iter().position(|b| *b == 0).unwrap_or(d.len())]; let c = kbvm::xkb::Context::builder().build(); if let Ok(k) = c.keymap_from_bytes(kbvm::xkb::diagnostic::WriteToLog, None, d) { a.map = Some(k.to_builder().build_lookup_table()) } } }
            E::Modifiers { mods_depressed, mods_latched, mods_locked, group, .. } => { let m = &mut a.mods; m.mods_pressed = kbvm::ModifierMask(mods_depressed); m.mods_latched = kbvm::ModifierMask(mods_latched); m.mods_locked = kbvm::ModifierMask(mods_locked); m.group_locked = kbvm::GroupIndex(group); m.update_effective() }
            E::Key { key, state: WEnum::Value(KeyState::Pressed), .. } => { a.key(key); let rep = a.map.as_ref().is_some_and(|m| m.repeats(kbvm::Keycode::from_evdev(key))); a.repeat = if rep && a.rate.1 > 0.0 { Some((key, a.now() + a.rate.0, a.rate.1)) } else { None } }
            E::Key { key, .. } => if a.repeat.is_some_and(|r| r.0 == key) { a.repeat = None },
            E::Leave { .. } => { a.repeat = None; a.dirty = true } E::RepeatInfo { rate, delay } => a.rate = (delay as f64 / 1000.0, if rate > 0 { 1.0 / rate as f64 } else { 0.0 }), _ => {}
        }
    }
}
impl PointerHandler for App {
    fn pointer_frame(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &wl_pointer::WlPointer, ev: &[PointerEvent]) {
        let sc = self.scale as f32; let now = self.now();
        for e in ev { if &e.surface != self.window.wl_surface() { continue } let i = &mut self.core.ui.i; i.x = e.position.0 as f32 * sc; i.y = e.position.1 as f32 * sc;
            match e.kind {
                PointerEventKind::Enter { serial } => { i.inside = true; self.enter = serial; self.cur = None; self.dirty = true } PointerEventKind::Leave { .. } => { i.inside = false; if i.held == 0 { i.hot = 0 } self.dirty = true }
                PointerEventKind::Motion { .. } => { let (h, _) = i.at(); if i.held != 0 || h != i.hot || now - self.core.s.awake > 0.05 { self.dirty = true } if i.held == 0 { i.hot = h } self.core.s.awake = now }
                PointerEventKind::Press { button: 0x110, .. } => { let (h, _) = i.at(); i.hot = h; i.held = h; i.down = true; if h == 0 { self.core.s.find.on = false } self.core.s.awake = now; self.dirty = true }
                PointerEventKind::Release { button: 0x110, .. } => { let (h, _) = i.at(); if h != 0 && h == i.held { i.hit = h } i.held = 0; i.hot = h; i.down = false; self.dirty = true }
                PointerEventKind::Axis { vertical, .. } => { let (v120, px) = (if vertical.value120 != 0 { vertical.value120 as f32 } else { vertical.discrete as f32 * 120.0 }, vertical.absolute as f32); if v120 == 0.0 && px == 0.0 { continue } let sp = self.core.ui.p.scroll; let s = &mut self.core.s; let (x, y) = (e.position.0 as f32, e.position.1 as f32); let p = s.page; let t = if !s.find.text.is_empty() && x < 420.0 && y > 130.0 { &mut s.find.scroll } else if x < s.rail_w() { &mut s.side } else { s.scroll.entry(p).or_default() }; t.wheel(v120, px, sp, now); s.awake = now; self.dirty = true }
                _ => {}
            } }
    }
}
impl SeatHandler for App {
    fn seat_state(&mut self) -> &mut SeatState { &mut self.seat } fn new_seat(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_seat::WlSeat) {} fn remove_seat(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_seat::WlSeat) {}
    fn new_capability(&mut self, _: &Connection, qh: &QueueHandle<Self>, seat: wl_seat::WlSeat, c: Capability) { if c == Capability::Keyboard && self.keys.is_none() { self.keys = Some(seat.get_keyboard(qh, Own)) } if c == Capability::Pointer && self.pointer.is_none() { if let Ok(p) = self.seat.get_pointer(qh, &seat) { self.shape = self.shapes.as_ref().map(|s| s.get_shape_device(&p, qh)); self.pointer = Some(p) } } }
    fn remove_capability(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_seat::WlSeat, c: Capability) { if c == Capability::Keyboard { if let Some(k) = self.keys.take() { k.release() } self.repeat = None } if c == Capability::Pointer { self.shape = None; if let Some(p) = self.pointer.take() { p.release() } } }
}
impl WindowHandler for App {
    fn request_close(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &Window) { self.exit = true }
    fn configure(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &Window, c: WindowConfigure, _: u32) { if let Some(w) = c.new_size.0 { self.w = w.get().max(360) } if let Some(h) = c.new_size.1 { self.h = h.get().max(260) } self.ready = true; self.dirty = true; self.waiting = false }
}
impl CompositorHandler for App {
    fn scale_factor_changed(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &wl_surface::WlSurface, f: i32) { if !self.frac { self.scale = f as f64; self.dirty = true } } fn transform_changed(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &wl_surface::WlSurface, _: wl_output::Transform) {}
    fn frame(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &wl_surface::WlSurface, _: u32) { self.waiting = false } fn surface_enter(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &wl_surface::WlSurface, _: &wl_output::WlOutput) {} fn surface_leave(&mut self, _: &Connection, _: &QueueHandle<Self>, _: &wl_surface::WlSurface, _: &wl_output::WlOutput) {}
}
impl OutputHandler for App { fn output_state(&mut self) -> &mut OutputState { &mut self.out } fn new_output(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_output::WlOutput) {} fn update_output(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_output::WlOutput) {} fn output_destroyed(&mut self, _: &Connection, _: &QueueHandle<Self>, _: wl_output::WlOutput) {} }
impl ShmHandler for App { fn shm_state(&mut self) -> &mut Shm { &mut self.shm } }
impl ProvidesRegistryState for App { fn registry(&mut self) -> &mut RegistryState { &mut self.reg } registry_handlers![OutputState, SeatState]; }
delegate_registry!(App);
smithay_client_toolkit::delegate_dispatch2!(App);
