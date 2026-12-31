//! The pages. A page is a list of rows (like the QML ones); `column` stacks them, joins neighbours into one card and folds sections.
use crate::{anim::{Ease, DECEL, EMPH}, gfx::*, state::S, sys::{ask, run}, text::Kind, theme::{hsl, lighter, to_hsl}, ui::{id, mid, Ui}};
use serde_json::{json, Value};

pub struct Cx { pub x: f32, pub y: f32, pub w: f32, pub jp: bool, pub jn: bool }
type Draw = Box<dyn FnOnce(&mut Ui, &mut S, Cx)>;
pub struct It { h: f32, row: bool, title: Option<String>, k: u64, f: Draw }
impl It { fn new(k: u64, h: f32, f: impl FnOnce(&mut Ui, &mut S, Cx) + 'static) -> It { It { h, row: false, title: None, k, f: Box::new(f) } } }

pub fn column(ui: &mut Ui, s: &mut S, page: usize, items: Vec<It>, x: f32, y0: f32, w: f32, gap: f32) -> f32 {
    let mut keep: Vec<It> = vec![]; let mut hidden = false;
    for i in items { if let Some(t) = &i.title { hidden = ui.p.folded(&format!("{page}|{t}")); keep.push(i) } else if !hidden { keep.push(i) } }
    let kinds: Vec<bool> = keep.iter().map(|i| i.row).collect(); let mut y = y0; let gliding = ui.an.now - s.folding < 0.42; let ms = ui.d(340.0); let clip = ui.cv.st.clip;
    for (n, i) in keep.into_iter().enumerate() {
        let (jp, jn) = (i.row && n > 0 && kinds[n - 1], i.row && kinds.get(n + 1) == Some(&true)); let at = if gliding { ui.an.to(i.k ^ 0x7777, y, ms, EMPH) } else { ui.an.jump(i.k ^ 0x7777, y) };
        let (_, t) = ui.cv.px(x, at - 40.0); let (_, b) = ui.cv.px(x, at + i.h + 40.0);
        if b > clip[1] && t < clip[3] { (i.f)(ui, s, Cx { x, y: at, w, jp, jn }) }
        y += i.h + if jn { 3.0 } else { gap };
    }
    y - y0 - gap
}
/// SectionTitle.qml
fn title(ui: &mut Ui, page: usize, en: &str, sub: &str, sym: &str, top: f32) -> It {
    let key = format!("{page}|{en}"); let folded = ui.p.folded(&key); let k = id(en, page); let (en, sub, sym) = (en.to_string(), sub.to_string(), sym.to_string());
    let subh = if sub.is_empty() || folded { 0.0 } else { 17.0 }; let _ = subh;
    let h = { let l = ui.get("x", Kind::Title, 19.0, 600).h; let s = if sub.is_empty() { 0.0 } else { 2.0 + ui.get("x", Kind::Reading, 12.0, 400).h }; top + if folded { 44.0 } else { (l + s).max(44.0) } + 6.0 };
    It { h, row: false, title: Some(en.clone()), k, f: Box::new(move |ui, s, c| {
        let m = ui.m.clone(); let y = c.y + top; let sg = if !sym.is_empty() { sym } else { let q = s.tab.sign(&en); if q.is_empty() { "auto_awesome".into() } else { q } };
        let r = ui.r(15.0 * ui.p.corners); ui.cv.rect(c.x + 4.0, y, 44.0, 44.0, r, m.primary_c); ui.icon(&sg, "", 21.0, c.x + 4.0, y, 44.0, 44.0, m.ink_primary_c);
        let tw = c.w - 62.0 - 56.0; let ty = y + if !sub.is_empty() && !folded { 0.0 } else { 10.0 }; let t = ui.t(&en); let (_, h) = ui.text(&t, Kind::Title, 19.0, 600, c.x + 62.0, ty, tw, m.ink);
        if !sub.is_empty() && !folded { let t = ui.t(&sub); ui.text(&t, Kind::Reading, 12.0, 400, c.x + 62.0, ty + h + 2.0, tw, m.dim); }
        let r = ui.area(k, c.x, y - 4.0, c.w, 54.0, 1); let q = ui.an.to(k ^ 1 << 40, if r.down { 12.0 } else { 18.0 }, 150.0, Ease::Lin); let col = ui.an.col(k ^ 1 << 41, if r.hov { m.highest } else { a(m.highest, if folded { 0.7 } else { 0.0 }) }, 140.0, Ease::Lin); let q = ui.r(q); let bx = c.x + c.w - 44.0; ui.cv.rect(bx, y + 4.0, 36.0, 36.0, q, col);
        let e = ui.springy(1.3); let ms = ui.d(320.0); let rot = ui.an.to(k ^ 1 << 42, if folded { -90.0 } else { 0.0 }, ms, e); chevron(ui, bx + 18.0, y + 22.0, 22.0, rot, m.dim);
        if r.hit { ui.play("click"); ui.p.fold(&key, !folded); s.folding = ui.an.now }
    }) }
}
/// expand_more, turned: drawn as a line, letters cannot be turned
pub fn chevron(ui: &mut Ui, cx: f32, cy: f32, size: f32, rot: f32, c: C) {
    if rot.abs() < 0.01 { let l = ui.icon_l("expand_more", "\u{f078}", size); ui.cv.text(&l, cx - 18.0 + mid(36.0, l.w), cy - 18.0 + mid(36.0, l.h), c); return }
    if (rot + 90.0).abs() < 0.01 { let l = ui.icon_l("chevron_right", "\u{f054}", size); ui.cv.text(&l, cx - 18.0 + mid(36.0, l.w), cy - 18.0 + mid(36.0, l.h), c); return }
    ui.turned("v", cx, cy, (size * 1.15).round(), rot, c)
}
/// SettingRow.qml: gives back whether the arrow that puts it back was pressed
#[allow(clippy::too_many_arguments)]
fn row(ui: &mut Ui, c: &Cx, k: u64, label: &str, desc: &str, h: f32, reserved: f32, changed: bool) -> bool {
    let m = ui.m.clone(); let (o, i) = (ui.rs(22.0), ui.rs(6.0)); let t = ui.an.to(k ^ 1 << 50, if c.jp { i } else { o }, 220.0, Ease::OutCubic); let b = ui.an.to(k ^ 1 << 51, if c.jn { i } else { o }, 220.0, Ease::OutCubic);
    let hov = ui.hover(c.x, c.y, c.w, h); let col = ui.an.col(k ^ 1 << 52, if hov { m.card_hi } else { m.card }, 160.0, Ease::Lin); ui.cv.rect4(c.x, c.y, c.w, h, [t, t, b, b], col, None, 0.0, CLEAR);
    let e = ui.springy(2.0); let ms = ui.d(320.0); let ch = ui.an.to(k ^ 1 << 53, changed as u8 as f32, 200.0, Ease::Lin); let cs = ui.an.to(k ^ 1 << 54, if changed { 1.0 } else { 0.2 }, ms, e); let two = !desc.is_empty();
    if ch > 0.01 { let d = 6.0 * cs; ui.cv.rect(c.x + 11.0 - d / 2.0, c.y + h / 2.0 - if two { 12.0 } else { 3.0 } + 3.0 - d / 2.0, d, d, d / 2.0, a(m.primary, ch)) }
    let mut back = false;
    if ch > 0.01 { let (bx, by) = (c.x + c.w - reserved - 26.0, c.y + mid(h, 34.0)); let r = ui.area(k ^ 1 << 55, bx, by, 34.0, 34.0, 1); let q = ui.an.to(k ^ 1 << 56, if r.hov { 12.0 } else { 17.0 }, 180.0, Ease::OutCubic); let q = ui.r(q); if r.hov { ui.cv.rect(bx, by, 34.0, 34.0, q, a(m.secondary_c, ch)) } ui.icon("restart_alt", "\u{f0e2}", 17.0, bx, by, 34.0, 34.0, a(if r.hov { m.ink_secondary_c } else { m.dim }, ch)); back = r.hit && changed }
    let tw = (c.w - 20.0 - 18.0 - reserved - if changed { 32.0 } else { 0.0 }).max(40.0); let t = ui.t(label); let l = ui.cut(&t, Kind::Main, 14.0, 500, tw);
    if two { let t = ui.t(desc); let d = ui.cut(&t, Kind::Reading, 12.0, 400, tw); let y = c.y + mid(h, l.h + 3.0 + d.h); ui.cv.text(&l, c.x + 20.0, y, m.ink); ui.cv.text(&d, c.x + 20.0, y + l.h + 3.0, m.dim) } else { ui.cv.text(&l, c.x + 20.0, c.y + mid(h, l.h), m.ink) }
    back
}
fn rh(desc: &str) -> f32 { if desc.is_empty() { 60.0 } else { 72.0 } }
fn is_row(mut i: It) -> It { i.row = true; i }
#[allow(clippy::too_many_arguments)]
fn toggle(page: usize, label: &'static str, desc: &'static str, on: bool, dflt: Option<bool>, enabled: bool, act: impl FnOnce(&mut Ui, &mut S, bool) + 'static) -> It {
    let k = id(label, page * 1000 + desc.len()); let h = rh(desc);
    is_row(It::new(k, h, move |ui, s, c| { ui.cv.save(); if !enabled { ui.cv.fade(0.45) } let back = row(ui, &c, k, label, desc, h, 96.0, dflt.is_some_and(|d| d != on)); let hit = ui.tog(k ^ 1 << 57, c.x + c.w - 68.0, c.y + mid(h, 32.0), on); ui.cv.restore(); if enabled { if hit { act(ui, s, !on) } else if back { act(ui, s, dflt.unwrap()) } } }))
}
#[allow(clippy::too_many_arguments)]
fn slider(page: usize, label: &'static str, desc: &'static str, (from, to, step): (f32, f32, f32), dec: usize, unit: &'static str, value: f32, dflt: Option<f32>, live: Option<fn(&mut Ui, &mut S, f32)>, act: impl FnOnce(&mut Ui, &mut S, f32) + 'static) -> It {
    let k = id(label, page * 1000 + desc.len()); let h = rh(desc);
    is_row(It::new(k, h, move |ui, s, c| {
        let changed = dflt.is_some_and(|d| (value - d).abs() > (step / 2.0).max(1e-6)); let back = row(ui, &c, k, label, desc, h, 300.0, changed); let sx = c.x + c.w - 216.0; let sh = (30.0 * ui.p.thick).round().max(32.0);
        let (shown, done) = ui.slide(k ^ 1 << 57, sx, c.y + mid(h, sh), from, to, step, value, &mut s.drag); let l = ui.get(&format!("{shown:.dec$}{unit}"), Kind::Main, 13.0, 400); ui.cv.text(&l, sx - 12.0 - l.w, c.y + mid(h, sh) + mid(sh, l.h), ui.m.dim);
        if let (Some(f), true) = (live, ui.i.held == k ^ 1 << 57) { f(ui, s, shown) } if done { act(ui, s, shown) } else if back { act(ui, s, dflt.unwrap()) }
    }))
}
fn seg(page: usize, label: &'static str, desc: &'static str, o: Vec<(String, String)>, cur: String, dflt: Option<&'static str>, act: impl FnOnce(&mut Ui, &mut S, String) + 'static) -> It {
    let k = id(label, page * 1000 + desc.len()); let h = rh(desc);
    is_row(It::new(k, h, move |ui, s, c| { let w = ui.seg_w(&o, &cur); let back = row(ui, &c, k, label, desc, h, w + 48.0, dflt.is_some_and(|d| d != cur)); if let Some(v) = ui.seg(k, c.x + c.w - 16.0, c.y + mid(h, 36.0), &o, &cur) { act(ui, s, v) } else if back { act(ui, s, dflt.unwrap().into()) } }))
}
/// buttons beside each other
fn buttons(k: u64, l: Vec<(&'static str, &'static str, u8, Draw)>) -> It { It::new(k, 40.0, move |ui, s, c| { let mut x = c.x; for (n, (t, sym, kind, f)) in l.into_iter().enumerate() { let t = ui.t(t); let (w, hit) = ui.btn(k ^ id("b", n), x, c.y, &t, sym, "", kind); if hit { f(ui, s, Cx { ..c }) } x += w + 8.0 } }) }
/// Head of WindowsPage.qml: a sign in your shape, a small title in the key color
fn head(ui: &mut Ui, sym: &'static str, t: String, sub: String) -> It { let k = id(&t, 77); let hh = ui.get("x", Kind::Title, 15.0, 600).h + 2.0 + ui.get("x", Kind::Reading, 12.0, 400).h; It::new(k, 16.0 + 40f32.max(hh), move |ui, _, c| { let m = ui.m.clone(); let y = c.y + 16.0; let sh = ui.p.shape.clone(); ui.blob(&sh, c.x, y, 40.0, 0.0, m.secondary_c); ui.icon(sym, "", 18.0, c.x, y, 40.0, 40.0, m.ink_secondary_c);
    let y = c.y + mid(16.0 + 40f32.max(hh), hh); let (_, h) = ui.text(&t, Kind::Title, 15.0, 600, c.x + 60.0, y, c.w - 70.0, m.primary); ui.text(&sub, Kind::Reading, 12.0, 400, c.x + 54.0, y + h + 2.0, c.w - 70.0, m.dim); }) }

pub fn pname(k: &str) -> &'static str { match k { "power-saver" => "Power saver", "balanced" => "Balanced", _ => "Performance" } }

/// the pages that are here (rice-settings opens the others in Quickshell)
pub fn ported(p: usize) -> bool { matches!(p, 0 | 6 | 25 | 60) }

/// draws the page and gives back how high it is, without the room for the card on top
pub fn draw(ui: &mut Ui, s: &mut S, p: usize, y0: f32, w: f32) -> f32 {
    match p { 0 => home(ui, s, y0, w), 6 => island(ui, s, y0, w), 25 => windows(ui, s, y0, w), 60 => look(ui, s, y0, w), _ => other(ui, s, p, y0, w) }
}

fn num(ui: &Ui, v: f64) -> String { let t = if v < 10.0 { format!("{v:.1}") } else { format!("{v:.0}") }; if matches!(ui.lang.code.as_str(), "en" | "ja" | "ko" | "zh-CN") { t } else { t.replace('.', ",") } }
fn speed(ui: &Ui, b: f64) -> String { if b >= 1048576.0 { num(ui, b / 1048576.0) + " MB/s" } else { format!("{:.0} kB/s", b / 1024.0) } }
fn wx_icon(c: &str, night: bool) -> &'static str { let s = c.to_lowercase(); let h = |l: &[&str]| l.iter().any(|x| s.contains(x)); if h(&["thunder"]) { "thunderstorm" } else if h(&["snow", "sleet", "ice", "blizzard"]) { "weather_snowy" } else if h(&["rain", "drizzle", "shower"]) { "rainy" } else if h(&["fog", "mist", "haze"]) { "foggy" } else if h(&["partly"]) { if night { "partly_cloudy_night" } else { "partly_cloudy_day" } } else if h(&["cloud", "overcast"]) { "cloud" } else if night { "bedtime" } else { "clear_day" } }
fn n(v: &Value) -> f64 { v.as_f64().unwrap_or(0.0) }

fn home(ui: &mut Ui, s: &mut S, y0: f32, w: f32) -> f32 {
    let mut l: Vec<It> = vec![];
    l.push(It::new(id("gauges", 0), 116.0, |ui, s, c| {
        let st = s.stats.clone(); let on = st.is_object(); let meas = ui.t("Measuring..."); let sp = |v: Vec<String>| v.into_iter().filter(|x| !x.is_empty()).collect::<Vec<_>>().join("  ·  "); let th = ui.t("threads");
        let mut g: Vec<(String, f64, String, String, bool)> = vec![
            (ui.t("Processor"), n(&st["cpu"]), if on { sp(vec![if n(&st["temp"]) > 0.0 { format!("{} °C", n(&st["temp"])) } else { String::new() }, format!("{} {th}", n(&st["cores"]))]) } else { meas.clone() }, String::new(), false),
            (ui.t("Memory"), n(&st["ram"]), if on { format!("{} / {} GB", num(ui, n(&st["ramu"])), num(ui, n(&st["ramt"]))) } else { meas.clone() }, String::new(), false),
            (ui.t("Disk"), n(&st["disk"]), if on { format!("{} / {} GB", num(ui, n(&st["disku"])), num(ui, n(&st["diskt"]))) } else { meas.clone() }, String::new(), false)];
        if on && st["bat"].as_f64().unwrap_or(-1.0) >= 0.0 { g.push((ui.t("Battery"), n(&st["bat"]), ui.t(if st["charging"] == json!(true) { "Charging" } else { "On battery" }), String::new(), true)) }
        else if on && (n(&st["gpu"]) > 0.0 || n(&st["gtemp"]) > 0.0) { g.push((ui.t("Graphics"), n(&st["gpu"]), if n(&st["gtemp"]) > 0.0 { format!("{} °C", n(&st["gtemp"])) } else { String::new() }, String::new(), false)) }
        else { g.push((ui.t("Network"), -1.0, if on { format!("↓ {}", speed(ui, n(&st["rx"]))) } else { meas }, if on { format!("↑ {}", speed(ui, n(&st["tx"]))) } else { String::new() }, false)) }
        let cw = (c.w - 36.0) / 4.0; let m = ui.m.clone();
        for (i, (name, v, d, d2, good)) in g.into_iter().enumerate() {
            let x = c.x + i as f32 * (cw + 12.0); let k = id("gauge", i); let r = ui.area(k, x, c.y, cw, 116.0, 1); let col = ui.an.col(k ^ 1 << 40, if r.hov { m.card_hi } else { m.card }, 140.0, Ease::Lin); let q = ui.rs(24.0); ui.cv.rect(x, c.y, cw, 116.0, q, col);
            if v >= 0.0 { let ry = c.y + 18.0; let warn = if good { v <= 15.0 } else { v >= 90.0 }; let ms = ui.d(700.0); let sh = ui.an.to(k ^ 1 << 41, v as f32, ms, Ease::OutCubic); ui.arc(x + 56.0, ry + 40.0, 35.0, 35.0, 135.0, 270.0, 8.0, 0.0, m.highest); ui.arc(x + 56.0, ry + 40.0, 35.0, 35.0, 135.0, (270.0 * sh.min(100.0) / 100.0).max(1.0), 8.0, 0.0, if warn { m.error } else { m.primary });
                let t = ui.get(&format!("{}", v.round()), Kind::Main, 21.0, 600); let pc = ui.get("%", Kind::Main, 11.0, 400); let (tx, ty) = (x + 16.0 + mid(80.0, t.w + pc.w), ry + mid(80.0, t.h)); ui.cv.text(&t, tx, ty, m.ink); ui.cv.text(&pc, tx + t.w, ty + t.base() - pc.base(), m.dim) }
            else { let q = ui.r(32.0); ui.cv.rect(x + 20.0, c.y + 26.0, 64.0, 64.0, q, m.primary_c); ui.icon("swap_vert", "\u{f07d}", 28.0, x + 20.0, c.y + 26.0, 64.0, 64.0, m.ink_primary_c) }
            let tw = cw - 122.0; let a1 = ui.cut(&name, Kind::Main, 14.0, 600, tw); let b1 = ui.cut(&d, Kind::Reading, 12.0, 400, tw); let c1 = ui.cut(&d2, Kind::Reading, 12.0, 400, tw); let hh = a1.h + if d.is_empty() { 0.0 } else { 4.0 + b1.h } + if d2.is_empty() { 0.0 } else { 4.0 + c1.h }; let mut y = c.y + mid(116.0, hh); ui.cv.text(&a1, x + 110.0, y, m.ink); y += a1.h + 4.0; if !d.is_empty() { ui.cv.text(&b1, x + 110.0, y, m.dim); y += b1.h + 4.0 } if !d2.is_empty() { ui.cv.text(&c1, x + 110.0, y, m.dim) }
            if r.hit { ui.play("click"); s.go(41, ui.an.now, false) }
        }
    }));
    l.push(It::new(id("music", 0), 172.0, music));
    // the switches
    let h = s.sv["have"].clone(); let has = |k: &str| h[k] == json!(true) || h[k].as_str().is_some_and(|x| !x.is_empty()); let on = |k: &str| s.sv[k] == json!(true); let mut t: Vec<(&'static str, &'static str, &'static str, &'static str, bool)> = vec![];
    if has("nmcli") { t.push(("wifi", "Wi-Fi", "wifi", "wifi_off", on("wifi"))) } if has("bluetoothctl") { t.push(("bluetooth", "Bluetooth", "bluetooth", "bluetooth_disabled", on("bluetooth"))) } t.push(("dnd", "Do Not Disturb", "do_not_disturb_on", "notifications", on("dnd"))); if has("hyprsunset") { t.push(("nightlight", "Night light", "nightlight", "nightlight", on("nightlight"))) } t.push(("awake", "Keep awake", "coffee", "coffee", on("awake"))); t.push(("gaming", "Gaming mode", "sports_esports", "sports_esports", s.gaming));
    let cols = if t.len() > 4 && t.len() != 5 { 3 } else { t.len() }; let lines = t.len().div_ceil(cols);
    l.push(It::new(id("tiles", 0), lines as f32 * 74.0 - 10.0, move |ui, s, c| { let m = ui.m.clone(); let tw = (c.w - (cols - 1) as f32 * 10.0) / cols as f32;
        for (i, (key, name, si, so, on)) in t.into_iter().enumerate() { let (x, y) = (c.x + (i % cols) as f32 * (tw + 10.0), c.y + (i / cols) as f32 * 74.0); let k = id(key, 5); let r = ui.area(k, x, y, tw, 64.0, 1); let q = ui.an.to(k ^ 1 << 40, if on { 20.0 } else { 32.0 }, 260.0, Ease::OutBack(1.70158)); let col = ui.an.col(k ^ 1 << 41, if on { m.primary } else if r.hov { m.card_hi } else { m.card }, 160.0, Ease::Lin); let z = ui.an.to(k ^ 1 << 42, if r.down { 0.97 } else { 1.0 }, 120.0, Ease::Lin);
            ui.cv.save(); ui.cv.zoom(z, x + tw / 2.0, y + 32.0); let q = ui.r(q); ui.cv.rect(x, y, tw, 64.0, q, col); let ink = if on { m.ink_primary } else { m.ink }; let i = ui.icon_l(if on { si } else { so }, "\u{f111}", 22.0); ui.cv.text(&i, x + 22.0, y + mid(64.0, i.h), ink);
            let tx = x + 36.0 + i.w; let ww = tw - 48.0 - i.w; let n = ui.t(name); let a1 = ui.cut(&n, Kind::Main, 14.0, 600, ww); let o = ui.t(if on { "On" } else { "Off" }); let b1 = ui.cut(&o, Kind::Main, 12.0, 400, ww); let ty = y + mid(64.0, a1.h + 1.0 + b1.h); ui.cv.text(&a1, tx, ty, ink); ui.cv.text(&b1, tx, ty + a1.h + 1.0, if on { a(m.ink_primary, 0.75) } else { m.dim }); ui.cv.restore();
            if r.hit { ui.play(if on { "switch-off" } else { "switch-on" }); let v = if on { "off" } else { "on" }; if key == "gaming" { s.gaming = !on; run(&["rice-effects", "gaming", v]) } else { s.sv[key] = json!(!on); run(&["rice-services", "set", key, v]) } s.stamp.insert("sv", ui.an.now + 1.6); } } }));
    l.push(toggle(0, "Switch to Rust", "A test: this window runs in Rust instead of Quickshell. The bar and everything else stay as they are", true, None, true, |ui, s, _| { let _ = ui; run(&["rice-engine", "quickshell", "0"]); s.quit = true }));
    l.push(title(ui, 0, "This computer", "", "", 22.0));
    if !s.profiles.is_empty() { let o = ["power-saver", "balanced", "performance"].iter().filter(|k| s.profiles.iter().any(|p| p == *k)).map(|k| (ui.t(pname(k)), k.to_string())).collect(); l.push(seg(0, "Power mode", "How fast this computer runs, and how much power it uses", o, s.profile.clone(), None, |_, s, v| { ask("pp-set", &["bash", "-c", "\"$HOME/.local/bin/rice-services\" profile \"$1\" >/dev/null 2>&1; \"$HOME/.local/bin/rice-services\" profile get", "_", &v]); s.profile = v })) }
    else if s.pp_have && !["tlp", "auto-cpufreq", "tuned"].contains(&s.pp_why.as_str()) { l.push(is_row(It::new(id("pp", 0), 72.0, |ui, s, c| { row(ui, &c, id("pp", 0), "Power mode", "power-profiles-daemon is installed but not running. Turning it on asks for your password", 72.0, 180.0, false); let t = ui.t(if s.pp_busy { "Turning on…" } else { "Turn on" }); let bw = { let l = ui.get(&t, Kind::Main, 13.0, 500).w + 8.0 + ui.icon_l("bolt", "", 16.0).w + 36.0; l.max(120.0) }; if ui.btn(id("ppb", 0), c.x + c.w - 12.0 - bw, c.y + 16.0, &t, "bolt", "", 1).1 && !s.pp_busy { s.pp_busy = true; s.say(ui, "Turning on power modes…"); ask("pp-on", &["bash", "-c", "\"$HOME/.local/bin/rice-services\" pp start 2>&1 | tail -1"]) } }))) }
    l.push(toggle(0, "Window blur", "Blur behind the bar, notifications and see-through windows", s.hvb("decoration.blur.enabled", true), None, true, |ui, s, v| s.hset(ui, "decoration.blur.enabled", json!(v))));
    l.push(toggle(0, "Animations", "Windows and workspaces move smoothly. Off is the lightest", s.ha["enabled"] != json!(false), None, true, |ui, s, v| { s.ha["enabled"] = json!(v); s.queue.add(&["anim-enabled", if v { "on" } else { "off" }]); s.say(ui, "Applied") }));
    l.push(title(ui, 0, "This window", "", "", 22.0));
    l.push(slider(0, "Window size", "Make this Settings window smaller or bigger", (75.0, 150.0, 5.0), 0, " %", (ui.p.size * 100.0).round(), None, None, |ui, s, v| { ui.p.set("size", json!((v as f64 / 5.0).round() * 5.0 / 100.0)); s.resize = true }));
    l.push(slider(0, "Settings scroll speed", "Wheel and touchpad scrolling in this window", (0.3, 3.0, 0.05), 2, "x", ui.p.scroll, None, None, |ui, _, v| ui.p.set("scroll", json!((v as f64 * 20.0).round() / 20.0))));
    l.push(title(ui, 0, "Mouse & touchpad", "System-wide, for every app.", "", 22.0));
    l.push(slider(0, "Mouse wheel speed", "How far one notch scrolls, everywhere", (0.2, 3.0, 0.1), 1, "x", s.hvn("input.scroll_factor", 1.0), None, None, |ui, s, v| s.hset(ui, "input.scroll_factor", json!((v as f64 * 10.0).round() / 10.0))));
    l.push(slider(0, "Touchpad scroll speed", "Two-finger scrolling, everywhere", (0.2, 3.0, 0.1), 1, "x", s.hvn("input.touchpad.scroll_factor", 1.0), None, None, |ui, s, v| s.hset(ui, "input.touchpad.scroll_factor", json!((v as f64 * 10.0).round() / 10.0))));
    l.push(toggle(0, "Tap to click", "Touchpad: a light tap is a click", s.hvb("input.touchpad.tap-to-click", true), None, true, |ui, s, v| s.hset(ui, "input.touchpad.tap-to-click", json!(v))));
    l.push(slider(0, "Pointer speed", "How fast the cursor moves", (-1.0, 1.0, 0.05), 2, "", s.hvn("input.sensitivity", 0.0), None, None, |ui, s, v| s.hset(ui, "input.sensitivity", json!((v as f64 * 20.0).round() / 20.0))));
    column(ui, s, 0, l, 12.0, y0, w - 24.0, 12.0) + 60.0
}

fn music(ui: &mut Ui, s: &mut S, c: Cx) {
    let m = ui.m.clone(); let q = ui.rs(24.0); let mw = ((c.w - 12.0) * 0.56).round(); let p = s.play.clone(); let (x, y) = (c.x, c.y); ui.cv.rect(x, y, mw, 172.0, q, m.card); let px = (136.0 * ui.cv.st.s).round() as i32;
    let cover = if p.art.is_empty() || (ui.cv.st.s * 64.0).fract() != 0.0 && s.pics.is_empty() { None } else { s.pic(&p.art, px, ui.an.now) }; let q2 = ui.r(20.0);
    if let Some(i) = cover { ui.cv.img(&i, id(&p.art, px as usize), x + 18.0, y + 18.0, q2) } else { ui.cv.rect(x + 18.0, y + 18.0, 136.0, 136.0, q2, m.secondary_c); ui.icon("music_note", "\u{f001}", 44.0, x + 18.0, y + 18.0, 136.0, 136.0, m.ink_secondary_c) }
    let (tx, tw) = (x + 176.0, mw - 196.0); let t = if p.on { if p.title.is_empty() { ui.t("Unknown") } else { p.title.clone() } } else { ui.t("Nothing is playing") }; let (_, h) = ui.text(&t, Kind::Main, 18.0, 600, tx, y + 22.0, tw, m.ink);
    let d = if p.on { p.artist.clone() } else { ui.t("Start music or a video in any app, it shows up here") }; let dl = if p.on { ui.cut(&d, Kind::Reading, 13.0, 400, tw) } else { ui.tx.wrap(&d, Kind::Reading, 13.0, 400, tw, 3) }; ui.cv.text(&dl, tx, y + 25.0 + h, m.dim);
    if p.on {
        let pos = if p.going { ui.again(1.0); (p.pos + ui.an.now - p.at).min(if p.len > 0.0 { p.len } else { f64::MAX }) } else { p.pos }; let q3 = ui.r(3.0);
        if p.len > 0.0 { let r = ui.area(id("seek", 0), tx, y + 76.0, tw, 22.0, 1); ui.cv.rect(tx, y + 84.0, tw, 6.0, q3, m.highest); ui.cv.rect(tx, y + 84.0, tw * (pos / p.len.max(1.0)).clamp(0.0, 1.0) as f32, 6.0, q3, m.primary); if r.hit { let v = p.len * ((ui.local().0 - tx) / tw) as f64; s.play.pos = v; s.play.at = ui.an.now; run(&["playerctl", "position", &format!("{v:.1}")]) }
            let f = |v: f64| format!("{}:{:02}", v as i64 / 60, v as i64 % 60); let l = ui.get(&format!("{} / {}", f(pos), f(p.len)), Kind::Main, 12.0, 400); ui.cv.text(&l, x + mw - 20.0 - l.w, y + 122.0, m.dim) }
        let mut bx = tx; for (i, (sy, what)) in [("skip_previous", "previous"), (if p.going { "pause" } else { "play_arrow" }, "play-pause"), ("skip_next", "next")].into_iter().enumerate() { let big = i == 1; let bw = if big { 62.0 } else { 44.0 }; let k = id("mb", i); let r = ui.area(k, bx, y + 108.0, bw, 44.0, 1); let q = ui.an.to(k ^ 1 << 40, if r.down { 12.0 } else { 22.0 }, 180.0, Ease::OutBack(1.70158)); let q = ui.r(q); ui.cv.rect(bx, y + 108.0, bw, 44.0, q, if big { m.primary } else if r.hov { m.highest } else { m.secondary_c }); ui.icon(sy, "\u{f04b}", 21.0, bx, y + 108.0, bw, 44.0, if big { m.ink_primary } else { m.ink_secondary_c }); if r.hit { ui.play("click"); if big { s.play.pos = pos; s.play.at = ui.an.now; s.play.going = !p.going } run(&["playerctl", what]) } bx += bw + 8.0 }
    }
    let (wx, ww) = (x + mw + 12.0, c.w - mw - 12.0); ui.cv.rect(wx, y, ww, 172.0, q, m.card); let j = s.wx.clone();
    if j.is_null() {
        let a1 = ui.t("Weather"); let a1 = ui.get(&a1, Kind::Main, 18.0, 600); let d = ui.t(if s.wx_asked { "Say where you are, and the weather shows here, on the bar and in the widget" } else { "Measuring..." }); let b1 = ui.tx.wrap(&d, Kind::Reading, 13.0, 400, ww - 40.0, 6); let hh = a1.h + 8.0 + b1.h + if s.wx_asked { 48.0 } else { 0.0 }; let ty = y + mid(172.0, hh);
        ui.cv.text(&a1, wx + 20.0, ty, m.ink); ui.cv.text(&b1, wx + 20.0, ty + a1.h + 8.0, m.dim); if s.wx_asked { let t = ui.t("Set the place"); if ui.btn(id("place", 0), wx + 20.0, ty + a1.h + 16.0 + b1.h, &t, "location_on", "\u{f041}", 0).1 { s.go(26, ui.an.now, false) } }
        return;
    }
    let g = |k: &str| j[k].as_str().map(String::from).unwrap_or_else(|| j[k].as_f64().map(|v| format!("{v}")).unwrap_or_default()); let hour = { use chrono::Timelike; chrono::Local::now().hour() }; let night = !(6..19).contains(&hour); let cond = g("cond");
    let q = ui.r(30.0); ui.cv.rect(wx + 18.0, y + 18.0, 60.0, 60.0, q, m.primary_c); ui.icon(wx_icon(&cond, night), "\u{f0c2}", 30.0, wx + 18.0, y + 18.0, 60.0, 60.0, m.ink_primary_c); ui.text(&format!("{}°", g("temp")), Kind::Main, 38.0, 500, wx + 92.0, y + 14.0, 78.0, m.ink);
    let ct = { let c = cond.trim(); let mut it = c.chars(); it.next().map(|f| f.to_uppercase().collect::<String>() + &it.as_str().to_lowercase()).unwrap_or_default() }; let ct = ui.t(&ct); let (_, h) = ui.text(&ct, Kind::Main, 14.0, 600, wx + 170.0, y + 22.0, ww - 186.0, m.ink); let pl = [g("place"), format!("↑ {}°  ↓ {}°", g("hi"), g("lo"))].into_iter().filter(|x| !x.is_empty()).collect::<Vec<_>>().join("  ·  "); ui.text(&pl, Kind::Reading, 12.0, 400, wx + 170.0, y + 25.0 + h, ww - 186.0, m.dim);
    if let Some(h) = j["hours"].as_array() { let h: Vec<_> = h.iter().take(5).collect(); let cw = (ww - 28.0) / h.len().max(1) as f32; for (i, o) in h.iter().enumerate() { let hx = wx + 14.0 + i as f32 * cw; let hr = n(&o["h"]) as u32; let a1 = ui.get(&format!("{hr:02}:00"), Kind::Main, 11.0, 400); ui.cv.text(&a1, hx + mid(cw, a1.w), y + 92.0, m.dim); let ic = ui.icon_l(wx_icon(o["c"].as_str().unwrap_or(""), !(6..19).contains(&hr)), "\u{f0c2}", 18.0); ui.cv.text(&ic, hx + mid(cw, ic.w), y + 95.0 + a1.h, m.primary); let t = ui.get(&format!("{}°", o["t"].as_str().map(String::from).unwrap_or_else(|| format!("{}", n(&o["t"])))), Kind::Main, 13.0, 600); ui.cv.text(&t, hx + mid(cw, t.w), y + 98.0 + a1.h + ic.h, m.ink) } }
}

fn look(ui: &mut Ui, s: &mut S, y0: f32, w: f32) -> f32 {
    let mut l = vec![title(ui, 60, "One press", "Pick one, then change what you like below. You see it on this window at once.", "format_paint", 10.0)]; let cw = w - 28.0; let cols = if cw > 700.0 { 5 } else { 3 };
    l.push(It::new(id("looks", 0), if cols == 5 { 168.0 } else { 346.0 }, move |ui, s, c| { let gw = (c.w - (cols - 1) as f32 * 10.0) / cols as f32; let m = ui.m.clone();
        for (i, (name, what, clear, tint, hero)) in [("Calm", "Grey glass, a hint of color", 38, 22, "soft"), ("Ice", "The most blur", 62, 12, "soft"), ("Graphite", "No color at all", 34, 0, "plain"), ("Full color", "Everything in the color of your wallpaper", 16, 100, "color"), ("Solid", "Nothing shines through", 0, 22, "soft")].into_iter().enumerate() {
            let (x, y) = (c.x + (i % cols) as f32 * (gw + 10.0), c.y + (i / cols) as f32 * 178.0); let k = id("look", i); let on = !ui.p.with_glass && ui.p.clear.round() as i32 == clear && ui.p.tint.round() as i32 == tint && ui.p.hero == hero; let r = ui.area(k, x, y, gw, 168.0, 1);
            let q = { let v = ui.rs(if r.down { 16.0 } else { 24.0 }); ui.an.to(k ^ 1 << 40, v, 160.0, Ease::Lin) }; let col = ui.an.col(k ^ 1 << 41, if on { m.secondary_c } else if r.hov { m.card_hi } else { m.card }, 160.0, Ease::Lin); ui.cv.border(x, y, gw, 168.0, q, col, if on { 2.0 } else { 0.0 }, m.primary);
            let (mx, my, mw) = (x + 12.0, y + 12.0, gw - 24.0); let (kk, al) = (tint as f32 / 100.0, 1.0 - clear as f32 / 100.0); let mc = |l: f32, sa: f32| hsl(m.hue, m.sat * sa * kk, l); let q = ui.r(14.0); let dark = lighter(m.primary, 1.0 / 2.2); ui.cv.save(); ui.cv.clip(mx, my, mw * 0.55, 88.0); ui.cv.rect4(mx, my, mw, 88.0, [q; 4], m.primary, Some((mix(m.primary, dark, 1.0 / 0.55), true)), 0.0, CLEAR); ui.cv.restore();
            ui.cv.save(); ui.cv.clip(mx + mw * 0.55, my, mw * 0.45, 88.0); ui.cv.rect4(mx, my, mw, 88.0, [q; 4], mix(dark, m.tertiary, -0.55 / 0.45), Some((m.tertiary, true)), 0.0, CLEAR); ui.cv.restore();
            let q = ui.r(9.0); ui.cv.rect(mx + 8.0, my + 8.0, mw - 16.0, 72.0, q, a(mc(0.07, 0.5), al)); let q = ui.r(3.5); for z in 0..4 { ui.cv.rect(mx + 15.0, my + 17.0 + z as f32 * 12.0, 20.0, 7.0, q, if z == 0 { m.primary } else { a(WHITE, 0.22) }) }
            let q = ui.r(6.0); if hero != "plain" { ui.cv.rect(mx + 42.0, my + 15.0, mw - 57.0, 20.0, q, a(hsl(m.hue, m.sat * 0.8 * (0.3 + 0.7 * kk), 0.3), if hero == "color" { 1.0 } else { 0.75 })) } ui.cv.rect(mx + 48.0, my + 22.0, (mw - 57.0) * 0.4, 5.0, 2.5, a(WHITE, 0.75)); let q = ui.r(4.0); for z in 0..2 { ui.cv.rect(mx + 42.0, my + 40.0 + z as f32 * 17.0, mw - 57.0, 13.0, q, a(mc(0.17, 0.42), (al * 0.94).max(0.42))) }
            if on { let i = ui.icon_l("check_circle", "\u{f00c}", 18.0); ui.cv.text(&i, x + gw - 12.0 - i.w, y + 108.0, m.primary) } let t = ui.t(name); ui.text(&t, Kind::Main, 14.0, 600, x + 14.0, y + 108.0, gw - 40.0, m.ink); let t = ui.t(what); let d = ui.tx.wrap(&t, Kind::Main, 11.0, 400, gw - 26.0, 2); ui.cv.text(&d, x + 14.0, y + 128.0, m.dim);
            if r.hit { ui.play("select"); ui.p.set("withGlass", json!(false)); ui.p.set("clear", json!(clear)); ui.p.set("tint", json!(tint)); ui.p.set("hero", json!(hero)); s.say(ui, "Applied") }
        } }));
    let blur = !s.noblur; l.push(title(ui, 60, "Glass", if blur { "The more see-through, the more blur you see" } else { "The blur is off, so this window stays solid. Turn it on in Glass & blur." }, "blur_on", 22.0));
    l.push(toggle(60, "Like the rest of the shell", "As see-through as the bar and the menus (Glass & blur)", ui.p.with_glass, Some(false), true, |ui, _, v| ui.p.set("withGlass", json!(v))));
    if !ui.p.with_glass { l.push(slider(60, "See-through", "This window only", (0.0, 75.0, 1.0), 0, "%", ui.p.clear.round(), Some(38.0), Some(|ui, _, v| ui.p.clear = v), |ui, _, v| ui.p.set("clear", json!(v as i64)))) }
    if let (true, Some(st)) = (blur, s.glass["steps"].as_object().filter(|o| !o.is_empty())) { let p2 = |a: f64, b: f64| a * 2f64.powf(b - 1.0); let r = p2(s.hvn("decoration.blur.size", 8.0) as f64, s.hvn("decoration.blur.passes", 2.0) as f64); let best = st.iter().min_by(|a, b| (p2(n(&a.1[0]), n(&a.1[1])) - r).abs().total_cmp(&(p2(n(&b.1[0]), n(&b.1[1])) - r).abs())).and_then(|x| x.0.parse::<f32>().ok()).unwrap_or(5.0);
        l.push(slider(60, "Strength of the blur", "For the whole desktop: it is one setting of the window manager", (1.0, 10.0, 1.0), 0, "", best, None, None, |_, s, v| { let k = format!("{}", v as i64); let st = s.glass["steps"][&k].clone(); if st.is_array() { s.hv.insert("decoration.blur.size".into(), st[0].clone()); s.hv.insert("decoration.blur.passes".into(), st[1].clone()); } run(&["rice-glass", "strength", &k]) })) }
    l.push(buttons(id("gb", 60), vec![("Glass & blur", "blur_on", 0, Box::new(|ui, s, _| s.go(13, ui.an.now, false)))]));
    l.push(title(ui, 60, "Color", "From your wallpaper. Buttons and switches always keep it.", "palette", 22.0));
    l.push(slider(60, "Color in the surfaces", "0 is plain grey, 100 is how it was in 9.2.6", (0.0, 100.0, 1.0), 0, "%", ui.p.tint.round(), Some(22.0), Some(|ui, _, v| ui.p.tint = v), |ui, _, v| ui.p.set("tint", json!(v as i64))));
    l.push(title(ui, 60, "The card on top", "With the name of the page. It scrolls away with it.", "web_asset", 22.0));
    let o = [("Soft", "soft"), ("Filled", "color"), ("Only the words", "plain")].iter().map(|(a, b)| (ui.t(a), b.to_string())).collect(); l.push(seg(60, "Its look", "", o, ui.p.hero.clone(), Some("soft"), |ui, _, v| ui.p.set("hero", json!(v))));
    l.push(toggle(60, "Shapes that float in it", "", ui.p.shapes, Some(true), true, |ui, _, v| ui.p.set("shapes", json!(v))));
    l.push(title(ui, 60, "Behind the pages", "", "auto_awesome", 22.0));
    l.push(toggle(60, "Falling stars", if ui.m.light { "Stars need the dark: you see them with the dark desktop" } else { "A quiet sky with shooting stars in your color. It rests when you do nothing" }, ui.p.stars, Some(true), true, |ui, _, v| ui.p.set("stars", json!(v))));
    column(ui, s, 60, l, 14.0, y0, cw, 10.0) + 24.0
}

fn windows(ui: &mut Ui, s: &mut S, y0: f32, w: f32) -> f32 {
    let wm = s.wm; let mut l = vec![It::new(id("sample", 0), 150.0, |ui, s, c| {
        let m = ui.m.clone(); let q = ui.rs(30.0); ui.cv.grad(c.x, c.y, c.w, 150.0, q, m.stage_top, m.stage_bottom, false); let (rr, bs, on, sr) = (s.hvn("decoration.rounding", 10.0), s.hvn("general.border_size", 2.0), s.hvb("decoration.shadow.enabled", true), s.hvn("decoration.shadow.range", 4.0)); ui.cv.save(); ui.cv.clip(c.x, c.y, c.w, 150.0);
        for i in 0..2 { let (x, y, ww) = (c.x + if i == 0 { 40.0 } else { c.w / 2.0 + 10.0 }, c.y + 24.0, c.w / 2.0 - 50.0); if on { for z in 0..5 { let k = (z + 1) as f32 / 5.0; let sz = sr.min(30.0) * k; let q = ui.r(rr + sz); ui.cv.rect(x - sz, y - sz + 3.0, ww + 2.0 * sz, 102.0 + 2.0 * sz, q, [0.0, 0.0, 0.0, s.shadow / 100.0 * 0.18 * (1.0 - k * 0.8)]) } }
            let q = ui.r(rr); ui.cv.border(x, y, ww, 102.0, q, m.card, bs.min(6.0), if i == 0 { m.primary } else { m.outline_v }); let q = ui.r(4.5); for z in 0..3 { ui.cv.rect(x + 12.0 + z as f32 * 15.0, y + 10.0, 9.0, 9.0, q, a(m.ink, 0.25)) } let t = ui.t(if i == 0 { "Focused window" } else { "Other window" }); ui.text(&t, Kind::Main, 13.0, 500, x + 14.0, y + 34.0, ww - 28.0, m.ink); } ui.cv.restore(); })];
    let t = ui.t("Borders and corners"); let d = format!("{}{wm}{}", ui.t("Applied live to "), ui.t(" windows")); l.push(head(ui, "rounded_corner", t, d));
    l.push(slider(25, "Border thickness", "0 hides the border", (0.0, 8.0, 1.0), 0, " px", s.hvn("general.border_size", 2.0), None, None, |ui, s, v| s.hset(ui, "general.border_size", json!(v as i64))));
    l.push(slider(25, "Corner rounding", "Radius of window corners", (0.0, 30.0, 1.0), 0, " px", s.hvn("decoration.rounding", 10.0), None, None, |ui, s, v| s.hset(ui, "decoration.rounding", json!(v as i64))));
    let t = ui.t("Shadows"); let d = format!("{}{wm}{}", ui.t("Drawn by "), ui.t(" behind each window")); l.push(head(ui, "shadow", t, d));
    l.push(toggle(25, "Shadows", "A soft shadow behind windows", s.hvb("decoration.shadow.enabled", true), None, true, |ui, s, v| s.hset(ui, "decoration.shadow.enabled", json!(v))));
    l.push(slider(25, "Thickness", "How far the shadow reaches", (0.0, 60.0, 1.0), 0, " px", s.hvn("decoration.shadow.range", 4.0), None, None, |ui, s, v| s.hset(ui, "decoration.shadow.range", json!(v as i64))));
    l.push(slider(25, "Intensity", "How dark the shadow is", (0.0, 100.0, 5.0), 0, " %", s.shadow, None, None, |ui, s, v| { s.shadow = v; s.queue.add(&["shadow-intensity", &format!("{}", v as i64)]); s.say(ui, "Applied") }));
    let t = ui.t("Shell shadows"); let d = ui.t("Under the bar, panels, widgets and notifications; drawn by the shell itself"); l.push(head(ui, "layers", t, d)); let sh = |k: &str| s.sh.get(k).and_then(Value::as_bool).unwrap_or(true); let sn = |k: &str, d: f32| s.sh.get(k).and_then(Value::as_f64).map(|v| v as f32).unwrap_or(d);
    for (k, a, b) in [("enabled", "Enable shell shadows", "All of the ones below"), ("bar", "Bar", "Under the bar, its notch and the recording island"), ("panels", "Panels and pop-ups", "The control center, the game bar and the menus of the bar"), ("widgets", "Desktop widgets", "Under the widget cards"), ("notifications", "Notifications", "Under notification pop-ups")] { l.push(toggle(25, a, b, sh(k), None, true, move |ui, s, v| s.sh_set(ui, k, json!(v)))) }
    l.push(slider(25, "Thickness", "How far shell shadows reach", (4.0, 40.0, 1.0), 0, " px", sn("size", 18.0), None, None, |ui, s, v| s.sh_set(ui, "size", json!(v as i64)))); l.push(slider(25, "Intensity", "How dark shell shadows are", (0.0, 100.0, 5.0), 0, " %", sn("strength", 45.0), None, None, |ui, s, v| s.sh_set(ui, "strength", json!(v as i64))));
    column(ui, s, 25, l, 14.0, y0, w - 28.0, 10.0) + 24.0
}

fn island(ui: &mut Ui, s: &mut S, y0: f32, w: f32) -> f32 {
    let mut l = vec![It::new(id("stage", 0), 250.0, stage)]; let open = |t: &'static str| -> Draw { Box::new(move |_, _, _| run(&["rice-dashboard", "island", t])) };
    let on_bar = s.bar.get("style").and_then(Value::as_str) == Some("dynamic") || ["left", "center", "right"].iter().any(|z| s.bar.get("layout").is_some_and(|b| b[z].as_array().is_some_and(|a| a.contains(&json!("island")))));
    let mut b: Vec<(&'static str, &'static str, u8, Draw)> = vec![("Calendar", "calendar_month", 1, open("today")), ("System", "memory", 0, open("system")), ("Weather", "partly_cloudy_day", 0, open("weather"))]; if !on_bar { b.push(("Bar", "view_column", 0, Box::new(|ui, s, _| s.go(2, ui.an.now, false)))) } l.push(buttons(id("ib", 6), b));
    l.push(title(ui, 6, "At rest", "The island is your clock. Click it for the calendar, right-click for the system, scroll on it for the volume.", "", 22.0));
    let t = |l: &mut Vec<It>, k: &'static str, a: &'static str, b: &'static str, d: bool, en: bool| l.push(toggle(6, a, b, s.barv(k, d), Some(d), en, move |ui, s, v| s.bar_set(ui, k, json!(v))));
    t(&mut l, "island_weather", "Weather", "The weather icon and temperature beside the time", true, true); t(&mut l, "island_date", "Date", "The day and date, with the time in a pill (like the bar date)", true, true); t(&mut l, "seconds", "Seconds", "Show seconds in the time", false, true);
    l.push(title(ui, 6, "It grows into", "For a moment, then it is the clock again.", "", 22.0)); let dy = s.barv("island_dynamic", true);
    for (k, a, b) in [("island_dynamic", "Dynamic island", "Off: only the clock. It grows into nothing; volume and notifications pop up as usual, a click still opens its card"), ("island_hover", "Music on hover", "Point at the island while something plays to open the player"), ("island_volume", "Volume and microphone", "A wavy level you can drag, instead of the pop-up at the bottom"), ("island_ws", "Workspaces", "Which workspace you switched to, in your workspace style and its own color"), ("island_notifs", "Notifications", "They grow out of the island instead of popping up (urgent ones still pop up). Needs Shown by: DarkShadow"), ("island_charge", "Charger", "Plugging the charger in or out shows the battery as a wave (laptops)")] { l.push(toggle(6, a, b, s.barv(k, true), Some(true), dy || k == "island_dynamic", move |ui, s, v| s.bar_set(ui, k, json!(v)))) }
    l.push(title(ui, 6, "The card", "What a click opens. Esc, a click on the desktop or another window closes it.", "", 22.0)); let o = [("Calendar", "today"), ("Weather", "weather"), ("System", "system"), ("Music", "music")].iter().map(|(a, b)| (ui.t(a), b.to_string())).collect(); let cur = s.bar.get("island_tab").and_then(Value::as_str).unwrap_or("today").to_string();
    l.push(seg(6, "Opens on", "The card a click on the island opens", o, cur, Some("today"), |ui, s, v| s.bar_set(ui, "island_tab", json!(v)))); let cl = s.bar.get("island_close").and_then(Value::as_f64).unwrap_or(4.0) as f32; l.push(slider(6, "Closes after", "The player: seconds after the pointer leaves it", (2.0, 10.0, 1.0), 0, " s", cl, Some(4.0), None, |ui, s, v| s.bar_set(ui, "island_close", json!(v as i64))));
    column(ui, s, 6, l, 14.0, y0, w - 28.0, 10.0) + 24.0
}
/// the island's moments, one after another
fn stage(ui: &mut Ui, s: &mut S, c: Cx) {
    let m = ui.m.clone(); let now = ui.an.now; let q = ui.rs(24.0); ui.cv.grad(c.x, c.y, c.w, 250.0, q, m.stage_top, m.stage_bottom, false); if s.moment_t == 0.0 { s.moment_t = now } let stay = if s.moment == 0 { 1.6 } else { 2.3 };
    if !s.fixed && now - s.awake < 25.0 { if now - s.moment_t >= stay { s.moment = (s.moment + 1) % 6; s.moment_t = now } let left = stay - (now - s.moment_t); ui.again(left.max(0.01)) }
    let mode = s.moment; let big = mode >= 3; let (x, y, w) = (c.x, c.y, c.w); let q18 = ui.r(18.0); ui.cv.rect(x + 16.0, y + 14.0, w - 32.0, 36.0, q18, [0.0, 0.0, 0.0, 0.35]); let q4 = ui.r(4.0); let mut px = x + 30.0; for i in 0..4 { let ww = if i == 1 { 26.0 } else { 8.0 }; ui.cv.rect(px, y + 28.0, ww, 8.0, q4, if i == 1 { m.primary } else { a(WHITE, 0.3) }); px += ww + 8.0 } let q6 = ui.r(6.0); for i in 0..4 { ui.cv.rect(x + w - 30.0 - 84.0 + i as f32 * 24.0, y + 26.0, 12.0, 12.0, q6, a(WHITE, 0.45)) }
    let pw = ui.an.spring(id("pillw", 0), [104.0, 220.0, 170.0, 104.0, 104.0, 104.0][mode], 3.0, 0.32, 0.4); let pl = x + (w - pw) / 2.0; let q15 = ui.r(15.0); ui.cv.rect(pl, y + 17.0, pw, 30.0, q15, m.surface); let show = |ui: &mut Ui, n: usize, on: bool, ms: f32| ui.an.to(id("show", n), on as u8 as f32, ms, Ease::Lin); let cx = x + w / 2.0; let shape = ui.p.shape.clone();
    let o = show(ui, 0, mode == 0 || big, 200.0); if o > 0.0 { let a1 = ui.get("16:42", Kind::Main, 13.0, 700); let b1 = ui.get("7°", Kind::Main, 12.0, 400); let wx = s.barv("island_weather", true); let ww = a1.w + if wx { 8.0 + b1.w } else { 0.0 }; let hx = cx - 52.0 + mid(104.0, ww); let hy = y + 17.0 + mid(30.0, a1.h); ui.cv.text(&a1, hx, hy, a(m.ink, o)); if wx { ui.cv.text(&b1, hx + a1.w + 8.0, hy, a(m.dim, o)) } }
    let o = show(ui, 1, mode == 1, 200.0); if o > 0.0 { let hx = cx - 85.0; ui.cv.save(); ui.cv.fade(o); ui.blob(&shape, hx, y + 21.0, 22.0, 0.0, m.primary); ui.icon("volume_up", "", 13.0, hx, y + 21.0, 22.0, 22.0, m.ink_primary); ui.wavy(hx + 30.0, y + 24.0, 140.0, 16.0, 0.62, m.primary, m.highest); ui.cv.restore() }
    let o = show(ui, 2, mode == 2, 200.0); if o > 0.0 { let mut hx = cx - 39.0; let (h, sa, li) = to_hsl(m.primary); for i in 0..5 { let (ww, hh) = if i == 2 { (26.0, 18.0) } else { (7.0, 7.0) }; let q = ui.r(hh / 2.0); ui.cv.rect(hx, y + 17.0 + mid(30.0, hh), ww, hh, q, a(if i == 2 { hsl(if h < 0.0 { 0.79 } else { h + 0.24 }, sa, li) } else { WHITE }, o * if i == 2 { 1.0 } else { 0.25 })); if i == 2 { let t = ui.get("3", Kind::Main, 10.0, 700); ui.cv.text(&t, hx + mid(ww, t.w), y + 23.0 + mid(hh, t.h), a(m.ink_primary, o)) } hx += ww + 6.0 } }
    let t = ui.an.to(id("cardt", 0), big as u8 as f32, if big { 800.0 } else { 300.0 }, if big { Ease::OutBack(0.9) } else { Ease::InOutCubic }); let (tw, th) = match mode { 3 => (300.0, 70.0), 4 => (340.0, 130.0), _ => (340.0, 150.0) }; let cw = ui.an.spring(id("cw", 0), tw, 2.4, 0.36, 0.01); let ch = ui.an.spring(id("ch", 0), th, 2.4, 0.36, 0.01);
    if t > 0.02 { let u = t.clamp(0.0, 1.0); let (bw, bh) = ((pw + (cw - pw) * t.max(0.0)).max(30.0), (30.0 + (ch - 30.0) * t.max(0.0)).max(20.0)); let (bx, by) = (x + (w - bw) / 2.0, y + 17.0 + 38.0 * u); let q = ui.r((bh / 2.0).min(15.0 + 9.0 * u)); ui.cv.save(); ui.cv.fade((t * 4.0).min(1.0)); ui.cv.rect(bx, by, bw, bh, q, m.surface); ui.cv.clip(bx, by, bw, bh); let full = t > 0.8;
        let o = show(ui, 3, mode == 3 && full, 260.0); if o > 0.0 { ui.cv.save(); ui.cv.fade(o); ui.blob(&shape, bx + 14.0, by + 14.0, 40.0, 0.0, m.primary_c); ui.icon("chat", "", 18.0, bx + 14.0, by + 14.0, 40.0, 40.0, m.ink_primary_c); let s1 = ui.t("Messages"); let (_, h1) = ui.text(&s1, Kind::Main, 10.0, 400, bx + 66.0, by + 14.0, 220.0, m.dim); let s2 = ui.t("Example text"); let (_, h2) = ui.text(&s2, Kind::Main, 13.0, 700, bx + 66.0, by + 16.0 + h1, 220.0, m.ink); ui.wavy(bx + 66.0, by + 18.0 + h1 + h2, 210.0, 12.0, 0.6, m.primary, m.highest); ui.cv.restore() }
        let o = show(ui, 4, mode == 4 && full, 260.0); if o > 0.0 { ui.cv.save(); ui.cv.fade(o); ui.blob(&shape, bx + 14.0, by + 14.0, 60.0, 0.0, m.tertiary); let mut yy = by + 20.0; for (t, px, wt, col) in [("SPOTIFY", 9.0, 700, m.primary), ("A song", 15.0, 700, m.ink), ("An artist", 11.0, 400, m.dim)] { let t = ui.t(t); yy += ui.text(&t, Kind::Main, px, wt, bx + 88.0, yy, 230.0, col).1 + 2.0 } ui.wavy(bx + 14.0, by + 90.0, bw - 28.0, 16.0, 0.4, m.primary, m.highest); ui.cv.restore() }
        let o = show(ui, 5, mode == 5 && full, 260.0); if o > 0.0 { ui.cv.save(); ui.cv.fade(o); let t = ui.t("Wednesday"); let (_, h1) = ui.text(&t, Kind::Main, 11.0, 700, bx + 18.0, by + 16.0, 160.0, m.primary); let t = ui.t("4 November"); ui.text(&t, Kind::Main, 18.0, 700, bx + 18.0, by + 18.0 + h1, 170.0, m.ink); ui.blob(&shape, bx + 18.0, by + 70.0, 50.0, 0.0, m.primary_c); ui.icon("partly_cloudy_day", "", 24.0, bx + 18.0, by + 70.0, 50.0, 50.0, m.ink_primary_c); ui.text("7°C", Kind::Main, 20.0, 700, bx + 80.0, by + 82.0, 90.0, m.ink);
            for i in 0..28 { let (gx, gy) = (bx + 190.0 + (i % 7) as f32 * 20.0, by + 20.0 + (i / 7) as f32 * 20.0); if i == 9 { ui.blob(&shape, gx, gy, 16.0, 0.0, m.primary) } let t = ui.get(&format!("{}", i + 1), Kind::Main, 8.0, 400); ui.cv.text(&t, gx + mid(16.0, t.w), gy + mid(16.0, t.h), if i == 9 { m.ink_primary } else { m.ink }) } ui.cv.restore() }
        ui.cv.restore() }
    let on_bar = s.bar.get("style").and_then(Value::as_str) == Some("dynamic") || ["left", "center", "right"].iter().any(|z| s.bar.get("layout").is_some_and(|b| b[z].as_array().is_some_and(|a| a.contains(&json!("island"))))); let t = ui.t(if on_bar { "On your bar" } else { "Not on your bar yet: add Island in Bar > Modules" }); let l = ui.cut(&t, Kind::Main, 11.0, 400, w - 36.0); ui.cv.text(&l, x + 18.0, y + 250.0 - 12.0 - l.h, m.dim); let _ = DECEL;
}
/// a page that is not here yet
fn other(ui: &mut Ui, s: &mut S, p: usize, y0: f32, w: f32) -> f32 {
    let l = vec![It::new(id("other", p), 252.0, move |ui, s, c| { let m = ui.m.clone(); let q = ui.rs(24.0); ui.cv.rect(c.x, c.y, c.w, 252.0, q, m.card); let sh = ui.p.shape.clone(); let sy = s.tab.sym(p); let bx = c.x + mid(c.w, 72.0); ui.blob(&sh, bx, c.y + 28.0, 72.0, 0.0, m.primary_c); ui.icon(&sy, "", 32.0, bx, c.y + 28.0, 72.0, 72.0, m.ink_primary_c);
        let t = ui.t("This page is not in Rust yet"); let t = ui.cut(&t, Kind::Title, 19.0, 600, c.w - 60.0); ui.cv.text(&t, c.x + mid(c.w, t.w), c.y + 116.0, m.ink); let d = ui.t("It opens in the Quickshell version, and this window stays your default."); let d = ui.tx.wrap(&d, Kind::Reading, 13.0, 400, (c.w - 60.0).min(460.0), 2); ui.cv.text_in(&d, c.x + 30.0, c.y + 144.0, c.w - 60.0, 1, m.dim);
        let t = ui.t("Open it there"); let bw = (ui.get(&t, Kind::Main, 13.0, 500).w + 8.0 + ui.icon_l("open_in_new", "", 16.0).w + 36.0).max(120.0); if ui.btn(id("go", p), c.x + mid(c.w, bw), c.y + 188.0, &t, "open_in_new", "", 1).1 { run(&["rice-engine", "once", &p.to_string()]); s.quit = true } })];
    column(ui, s, p, l, 14.0, y0, w - 28.0, 10.0) + 24.0
}
