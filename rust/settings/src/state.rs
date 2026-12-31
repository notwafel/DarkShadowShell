//! What Settings knows: the open page, what the shell's programs said, what is being typed.
use crate::{gfx::Img, sys::{self, ask, run, stream, Queue, Stream}, theme::home, ui::Ui};
use serde_json::{json, Map, Value};
use std::{collections::HashMap, sync::Arc};

#[derive(Default, Clone)]
pub struct Scroll { pub y: f32, pub goal: f32, pub speed: f32, pub gliding: bool, pub spring: f32, pub max: f32, pub last: f64, pub throwv: f32, pub tick: f64, pub finger: bool }
impl Scroll {
    /// WheelScroll.qml: an exactly damped spring; notches in a row only move the goal
    pub fn step(&mut self, now: f64) -> bool {
        if self.finger && now - self.last > 0.045 { self.finger = false; if self.throwv.abs() > 260.0 { self.speed = self.throwv; self.goal = (self.y + self.throwv * 0.2).clamp(0.0, self.max); self.spring = 0.34; self.gliding = true; self.tick = now - 0.008 } self.throwv = 0.0 }
        if self.y > self.max { self.y = self.max }
        if !self.gliding { return self.finger }
        let dt = (now - self.tick).clamp(0.001, 0.04) as f32; self.tick = now; let aim = self.goal.clamp(0.0, self.max); let w = 2.0 / self.spring; let x = w * dt; let k = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x);
        let off = self.y - aim; let tmp = (self.speed + w * off) * dt; self.speed = (self.speed - w * tmp) * k; let next = aim + (off + tmp) * k;
        if (aim - next).abs() < 0.35 && self.speed.abs() < 12.0 { self.y = aim; self.gliding = false; self.speed = 0.0 } else { self.y = next } true
    }
    pub fn run(&mut self, to: f32, spring: f32, now: f64) { self.goal = to.clamp(0.0, self.max); self.spring = spring; if !self.gliding { self.gliding = true; self.tick = now - 0.008 } }
    pub fn wheel(&mut self, v120: f32, px: f32, speed: f32, now: f64) {
        if v120 != 0.0 { let from = if self.gliding { self.goal } else { self.y }; self.run(from + v120 * speed, 0.13, now) }
        else if px != 0.0 { let p = px * 1.3 * speed.max(0.4); let dt = ((now - self.last) * 1000.0).clamp(4.0, 60.0) as f32 / 1000.0; self.gliding = false; self.speed = 0.0; self.throwv = self.throwv * 0.6 + p / dt * 0.4; self.y = (self.y + p).clamp(0.0, self.max); self.last = now; self.finger = true }
    }
}
#[derive(Default)]
pub struct Toast { pub text: String, pub icon: String, pub on: bool, pub t0: f64, pub ms: f32 }
#[derive(Default, Clone)]
pub struct Play { pub on: bool, pub going: bool, pub len: f64, pub pos: f64, pub at: f64, pub art: String, pub title: String, pub artist: String }
#[derive(Clone)]
pub struct Hit { pub page: usize, pub label: String, pub section: String, pub kind: String, pub score: f32, pub key: String }
struct Found { page: usize, label: String, section: String, kind: String, l: String, s: String, p: String, d: String, e: String }
#[derive(Default)]
pub struct Search { pub text: String, pub on: bool, pub sel: usize, pub hits: Vec<Hit>, index: Vec<Found>, pub scroll: Scroll }

pub struct Tables { pub pages: Vec<(String, String)>, pub subs: HashMap<usize, String>, pub syms: HashMap<usize, String>, pub rail: Vec<Group>, signs: Vec<(regex_lite::Regex, String)>, words: HashMap<String, Vec<String>>, distro: HashMap<String, String> }
pub struct Group { pub name: String, pub icon: String, pub sym: String, pub pages: Vec<usize>, pub caption: String }
impl Tables {
    pub fn new(wm: &str) -> Self {
        let j: Value = serde_json::from_str(include_str!("data.json")).unwrap(); let s = |v: &Value| v.as_str().unwrap_or("").to_string(); let num = |k: &str| j[k].as_object().unwrap().iter().filter_map(|(a, b)| Some((a.parse().ok()?, s(b)))).collect();
        Tables { pages: j["pages"].as_array().unwrap().iter().map(|p| (if p[0] == "WM" { wm.to_string() } else { s(&p[0]) }, s(&p[1]))).collect(), subs: num("subs"), syms: num("syms"),
            rail: j["rail"].as_array().unwrap().iter().map(|g| Group { name: s(&g[1]), icon: s(&g[2]), sym: s(&g[3]), pages: g[4].as_array().unwrap().iter().map(|x| x.as_u64().unwrap() as usize).collect(), caption: s(&g[5]).replace("%1", wm) }).collect(),
            signs: j["signs"].as_array().unwrap().iter().filter_map(|p| Some((regex_lite::Regex::new(p[0].as_str()?).ok()?, s(&p[1])))).collect(),
            words: j["words"].as_object().unwrap().iter().map(|(k, v)| (k.clone(), v.as_array().unwrap().iter().map(s).collect())).collect(), distro: j["distro"].as_object().unwrap().iter().map(|(k, v)| (k.clone(), s(v))).collect() }
    }
    pub fn rail_of(&self, p: usize) -> usize { self.rail.iter().position(|g| g.pages.contains(&p)).unwrap_or(0) }
    pub fn sign(&self, en: &str) -> String { let e = en.to_lowercase(); self.signs.iter().find(|x| x.0.is_match(&e)).map(|x| x.1.clone()).unwrap_or_default() }
    pub fn sym(&self, p: usize) -> String { self.syms.get(&p).cloned().unwrap_or_else(|| self.rail[self.rail_of(p)].sym.clone()) }
    pub fn os(&self, ids: &[String]) -> String { ids.iter().find_map(|i| self.distro.get(i)).cloned().unwrap_or_else(|| "\u{f17c}".into()) }
}

pub struct S {
    pub tab: Tables, pub page: usize, pub was: Option<(usize, f64)>, pub came: f64, pub nav: (f32, f32), pub hist: Vec<usize>, pub last_in: HashMap<usize, usize>, pub shut: bool, pub scroll: HashMap<usize, Scroll>, pub side: Scroll, pub turn: f64,
    pub hero: usize, pub hero_t: f64, pub kick: f64, pub drift: f32, pub drift_at: f64, pub atom: f32, pub atom_at: f64, pub sky: f32, pub sky_at: f64, pub wave: f64, pub burst: f64, pub awake: f64, pub opened: f64, pub folding: f64,
    pub toast: Toast, pub find: Search, pub drag: Option<(u64, f32)>, pub quit: bool, pub tone: Option<bool>, pub resize: bool, pub wide: f32, pub tall: f32,
    pub stats: Value, pub wx: Value, pub wx_asked: bool, pub sv: Value, pub gaming: bool, pub profile: String, pub profiles: Vec<String>, pub pp_have: bool, pub pp_why: String, pub pp_busy: bool, pub hv: Map<String, Value>, pub ha: Value, pub shadow: f32, pub noblur: bool, pub schemes: Value, pub mode: String,
    pub bar: Map<String, Value>, pub sh: Map<String, Value>, pub glass: Value, pub os: String, pub os_ids: Vec<String>, pub up: String, pub user: String, pub play: Play, pub pics: HashMap<String, Arc<Img>>, pub asked: HashMap<String, f64>,
    pub wm: &'static str, pub queue: Queue, pub live: Vec<Stream>, pub moment: usize, pub moment_t: f64, pub stamp: HashMap<&'static str, f64>, pub fixed: bool,
}
pub fn plain(s: &str) -> String { s.to_lowercase().chars().map(|c| match c { 'à'..='å' | 'ą' | 'ă' => 'a', 'ç' | 'ć' | 'č' => 'c', 'ď' => 'd', 'è'..='ë' | 'ę' | 'ě' => 'e', 'ì'..='ï' | 'ı' => 'i', 'ł' => 'l', 'ñ' | 'ń' | 'ň' => 'n', 'ò'..='ö' | 'ő' => 'o', 'ř' => 'r', 'ś' | 'š' | 'ș' | 'ş' => 's', 'ť' | 'ț' => 't', 'ù'..='ü' | 'ů' | 'ű' => 'u', 'ý' | 'ÿ' => 'y', 'ź' | 'ż' | 'ž' => 'z', 'ğ' => 'g', _ => c }).collect() }

impl S {
    pub fn new() -> Self {
        let env = |k: &str| std::env::var_os(k).is_some_and(|v| !v.is_empty()); let wm = if env("NIRI_SOCKET") { "niri" } else if !env("HYPRLAND_INSTANCE_SIGNATURE") && env("MANGO_INSTANCE_SIGNATURE") { "MangoWM" } else { "Hyprland" };
        let rel = std::fs::read_to_string("/etc/os-release").unwrap_or_default(); let get = |k: &str| rel.lines().find_map(|l| l.strip_prefix(&format!("{k}="))).map(|v| v.trim_matches('"').to_string()).unwrap_or_default();
        S { tab: Tables::new(wm), page: 0, was: None, came: -9.0, nav: (0.0, 1.0), hist: vec![], last_in: HashMap::new(), shut: false, scroll: HashMap::new(), side: Scroll::default(), turn: -9.0, hero: 0, hero_t: -9.0, kick: -9.0, drift: 20.0 + 3.0 * 3.7, drift_at: 0.0, atom: 0.0, atom_at: 0.0, sky: 40.0 + (std::process::id() % 300) as f32, sky_at: 0.0, wave: -9.0, burst: -9.0, awake: -9.0, opened: 0.0, folding: -9.0,
            toast: Toast::default(), find: Search::default(), drag: None, quit: false, tone: None, resize: false, wide: 1152.0, tall: 799.0, stats: Value::Null, wx: Value::Null, wx_asked: false, sv: json!({}), gaming: false, profile: String::new(), profiles: vec![], pp_have: false, pp_why: String::new(), pp_busy: false, hv: Map::new(), ha: json!({}), shadow: 60.0, noblur: false, schemes: Value::Null, mode: "auto".into(),
            bar: Map::new(), sh: Map::new(), glass: json!({}), os: { let n = get("NAME"); if n.is_empty() { "Linux".into() } else { n } }, os_ids: format!("{} {}", get("ID"), get("ID_LIKE")).to_lowercase().split_whitespace().map(String::from).collect(), up: String::new(), user: std::env::var("USER").unwrap_or_default(), play: Play::default(), pics: HashMap::new(), asked: HashMap::new(),
            wm, queue: Queue::new(), live: vec![], moment: 0, moment_t: 0.0, stamp: HashMap::new(), fixed: std::env::var_os("RICE_RS_STILL").is_some() }
    }
    /// what is read once at the start
    pub fn start(&mut self) {
        ask("hypr", &["hypr-set", "state"]); ask("schemes", &["rice-colors", "list"]); ask("mode", &["rice-colors", "get"]); ask("blur", &["bash", "-c", "[ -n \"$HYPRLAND_INSTANCE_SIGNATURE\" ] && hyprctl -j getoption decoration:blur:enabled 2>/dev/null"]);
        self.uptime(); self.enter(self.page);
    }
    pub fn uptime(&mut self) { let t = std::fs::read_to_string("/proc/uptime").ok().and_then(|s| s.split('.').next().and_then(|v| v.parse::<u64>().ok())).unwrap_or(0); let (d, h, m) = (t / 86400, t % 86400 / 3600, t % 3600 / 60); self.up = format!("{}{}{m}m", if d > 0 { format!("{d}d ") } else { String::new() }, if h > 0 { format!("{h}h ") } else { String::new() }) }
    /// a page comes on the screen: ask for what it shows
    fn enter(&mut self, p: usize) {
        match p {
            0 => { if self.live.is_empty() { self.live.extend(stream("stats", &["rice-stats", "2"])); self.live.extend(stream("music", &["playerctl", "metadata", "--follow", "--format", "{{status}}\t{{mpris:length}}\t{{mpris:artUrl}}\t{{title}}\t{{artist}}\t{{playerName}}"])) } self.services(); ask("pp", &["rice-services", "pp", "state"]); ask("wx", &["rice-weather", "json"]) }
            6 => ask("bar", &["rice-bar", "state"]), 25 => ask("shadows", &["rice-shadows", "state"]), 60 => ask("glass", &["rice-glass", "state"]), _ => {}
        }
        if p != 0 { self.live.clear() }
    }
    pub fn services(&self) { ask("sv", &["bash", "-c", "\"$HOME/.local/bin/rice-services\" state 2>/dev/null; echo; \"$HOME/.local/bin/rice-effects\" state 2>/dev/null"]) }
    pub fn head_of(&self, p: usize) -> f32 { let bare = p == 17 || p == 35; (if p == 0 { 184.0 } else if bare { 78.0 } else { 104.0 }) + if self.slim() && self.tab.rail[self.tab.rail_of(p)].pages.len() > 1 { 60.0 } else { 14.0 } + 4.0 }
    pub fn slim(&self) -> bool { self.wide < 900.0 }
    pub fn rail_w(&self) -> f32 { if self.slim() { 82.0 } else { 252.0 } }
    pub fn sub_count(&self) -> usize { let g = &self.tab.rail[self.tab.rail_of(self.page)]; if self.slim() || self.shut || g.pages.len() < 2 { 0 } else { g.pages.len() } }
    pub fn go(&mut self, p: usize, now: f64, back: bool) {
        let p = if p == 3 { 2 } else { p }; if p == self.page || p >= self.tab.pages.len() || self.tab.pages[p].0.is_empty() { return }
        let (a, b) = (self.tab.rail_of(self.page), self.tab.rail_of(p)); if !back { self.hist.push(self.page); if self.hist.len() > 30 { self.hist.remove(0); } }
        self.nav = if a == b { let l = &self.tab.rail[a].pages; let at = |x: usize| l.iter().position(|q| *q == x).unwrap_or(0); (if at(p) >= at(self.page) { 1.0 } else { -1.0 }, 0.0) } else { self.shut = false; (0.0, if b >= a { 1.0 } else { -1.0 }) };
        self.was = Some((self.page, now)); self.came = now; self.turn = now; self.hero_t = now; self.awake = now; self.page = p; self.last_in.insert(b, p); self.enter(p); self.keep_side(now);
    }
    pub fn go_rail(&mut self, i: usize, now: f64) { let p = self.last_in.get(&i).copied().unwrap_or(self.tab.rail[i].pages[0]); self.go(p, now, false) }
    pub fn back(&mut self, now: f64) { let p = self.hist.pop().unwrap_or(0); self.go(p, now, true) }
    fn keep_side(&mut self, now: f64) { let n = self.sub_count() as f32; let sub = if n > 0.0 { n * 34.0 + 8.0 } else { 0.0 }; let full = self.tab.rail.len() as f32 * 46.0 + 8.0 + sub; let h = self.tall - if self.slim() { 86.0 } else { 144.0 } - 14.0; let top = self.tab.rail_of(self.page) as f32 * 46.0; let bottom = top + 44.0 + sub;
        let mut y = self.side.y; if bottom > y + h { y = bottom - h } if top < y { y = top } self.side.max = (full - h).max(0.0); self.side.run(y, 0.16, now) }
    pub fn say(&mut self, ui: &Ui, en: &str) { let t = ui.t(en); self.say_raw(&t, en, ui.an.now) }
    pub fn say_raw(&mut self, t: &str, en: &str, now: f64) {
        let e = en.to_lowercase(); let has = |l: &[&str]| l.iter().any(|x| e.contains(x));
        let icon = if has(&["up to date", "updated"]) { "verified".into() } else if has(&["could not", "did not", "failed", "error", "not found", "cannot"]) { "error".into() } else if has(&["reload", "reset"]) { "restart_alt".into() } else if e.starts_with("applied") || has(&["saved"]) { "check".into() } else { let s = self.tab.sign(en); if s.is_empty() { "check".into() } else { s } };
        self.toast = Toast { text: t.into(), icon, on: true, t0: now, ms: (1800.0 + t.chars().count() as f32 * 55.0).clamp(2600.0, 6500.0) };
    }
    // ---------- the window manager's settings ----------
    pub fn hvn(&self, k: &str, d: f32) -> f32 { self.hv.get(k).and_then(Value::as_f64).map(|v| v as f32).unwrap_or(d) }
    pub fn hvb(&self, k: &str, d: bool) -> bool { self.hv.get(k).and_then(Value::as_bool).unwrap_or(d) }
    pub fn hset(&mut self, ui: &Ui, k: &str, v: Value) {
        let s = v.to_string(); if k == "decoration.blur.enabled" { let on = v == json!(true); self.noblur = !on; run(&["rice-glass", "note", if on { "on" } else { "off" }]) }
        self.hv.insert(k.into(), v); self.queue.add(&["set", k, &s]); self.say(ui, "Applied")
    }
    pub fn barv(&self, k: &str, d: bool) -> bool { self.bar.get(k).and_then(Value::as_bool).unwrap_or(d) }
    pub fn bar_set(&mut self, ui: &Ui, k: &str, v: Value) { let s = match &v { Value::Bool(b) => if *b { "on" } else { "off" }.to_string(), Value::String(s) => s.clone(), o => o.to_string() }; self.bar.insert(k.into(), v); run(&["rice-bar", "set", k, &s]); self.say(ui, "Applied") }
    pub fn sh_set(&mut self, ui: &Ui, k: &str, v: Value) { let s = match &v { Value::Bool(b) => if *b { "on" } else { "off" }.to_string(), o => o.to_string() }; self.sh.insert(k.into(), v); run(&["rice-shadows", "set", k, &s]); self.say(ui, "Shell shadows saved") }

    pub fn got(&mut self, ui: &mut Ui, tag: &str, text: String) {
        let last = || text.trim().lines().last().unwrap_or("").to_string(); let j = || serde_json::from_str::<Value>(text.trim()).unwrap_or(Value::Null);
        match tag {
            "stats" => { let v = j(); if v.is_object() { self.stats = v } }
            "hypr" => { let v = j(); if let Some(o) = v["opts"].as_object() { self.hv = o.clone() } if v["anim"].is_object() { self.ha = v["anim"].clone() } if let Some(n) = v["shadow_int"].as_f64() { self.shadow = n as f32 } }
            "hypr-set" => ask("hypr", &["hypr-set", "state"]),
            "hypr-no" => { let t = ui.t1("This could not be applied: %1", &text); self.say_raw(&t, "could not", ui.an.now) }
            "blur" => { let v = j(); if v.is_object() { self.noblur = v["int"] == json!(0) || v["bool"] == json!(false) } }
            "schemes" => self.schemes = j(), "mode" => if !text.trim().is_empty() { self.mode = text.trim().into() },
            "wx" => { self.wx_asked = true; self.wx = serde_json::from_str(&last()).ok().filter(|v: &Value| !v["temp"].is_null()).unwrap_or(Value::Null) }
            "sv" => { let mut l = text.lines().filter(|x| !x.trim().is_empty()); if let Some(v) = l.next().and_then(|x| serde_json::from_str(x).ok()) { self.sv = v } if let Some(v) = l.next().and_then(|x| serde_json::from_str::<Value>(x).ok()) { self.gaming = v["gaming"] == json!(true) } }
            "pp" => { let v = j(); if v.is_object() { self.pp_have = v["installed"] == json!(true); self.pp_why = v["why"].as_str().unwrap_or("").into(); self.profile = v["active"].as_str().unwrap_or("").into(); self.profiles = v["profiles"].as_array().map(|a| a.iter().filter_map(|x| x.as_str().map(String::from)).collect()).unwrap_or_default() } }
            "pp-set" => { let now = last(); if now == self.profile { let t = format!("{}{}", ui.t("Profile: "), ui.t(crate::pages::pname(&now))); self.say_raw(&t, "Applied", ui.an.now) } else { self.say(ui, "The power mode did not change (power-profiles-daemon said no)") } ask("pp", &["rice-services", "pp", "state"]) }
            "pp-on" => { self.pp_busy = false; let r = last(); if r == "ok" { self.say(ui, "Power modes are on") } else if let Some(x) = r.strip_prefix("conflict:") { let t = format!("{}{x}", ui.t("Power modes are off because this app controls power: ")); self.say_raw(&t, "error", ui.an.now) } else { self.say(ui, "Could not start power-profiles-daemon") } ask("pp", &["rice-services", "pp", "state"]) }
            "bar" => if let Some(o) = j().as_object() { self.bar = o.clone() }, "shadows" => if let Some(o) = j().as_object() { self.sh = o.clone() }, "glass" => { let v = j(); if v.is_object() { self.glass = v } }
            "music" => { let f: Vec<&str> = text.split('\t').collect(); if f.len() >= 5 && !f[0].is_empty() { self.play = Play { on: true, going: f[0] == "Playing", len: f[1].parse::<f64>().unwrap_or(0.0) / 1e6, pos: self.play.pos, at: ui.an.now, art: f[2].into(), title: f[3].into(), artist: if f[4].is_empty() { f.get(5).unwrap_or(&"").to_string() } else { f[4].into() } }; ask("music-at", &["playerctl", "position"]) } else { self.play = Play::default() } }
            "music-at" => if let Ok(v) = text.trim().parse() { self.play.pos = v; self.play.at = ui.an.now },
            _ => {}
        }
    }
    /// a picture in the size it is shown; it comes a moment later
    pub fn pic(&mut self, path: &str, px: i32, now: f64) -> Option<Arc<Img>> {
        let key = format!("{px}:{path}"); if let Some(i) = self.pics.get(&key) { return Some(i.clone()) }
        if self.asked.get(&key).is_none() { self.asked.insert(key.clone(), now); let path = path.to_string();
            let _ = std::thread::Builder::new().spawn(move || { let f = if let Some(p) = path.strip_prefix("file://") { unpercent(p) } else if path.starts_with("http") { let h = path.bytes().fold(5381u64, |h, b| h.wrapping_mul(33) ^ b as u64); let f = home().join(format!(".cache/rice/art-{h:x}")); if !f.exists() { let _ = std::process::Command::new("curl").args(["-sfL", "-m", "10", "-o"]).arg(&f).arg(&path).status(); } f.to_string_lossy().into_owned() } else { path };
                let Ok(r) = image::ImageReader::open(&f).and_then(|r| r.with_guessed_format()) else { return }; let Ok(im) = r.decode() else { return }; let im = im.resize_to_fill(px as u32, px as u32, image::imageops::FilterType::Triangle).to_rgba8();
                let mut s = String::with_capacity((px * px * 8) as usize + 16); use std::fmt::Write; for p in im.pixels() { let k = p[3] as u32; let q = |v: u8| (v as u32 * k + 127) / 255; let _ = write!(s, "{:08x}", k << 24 | q(p[0]) << 16 | q(p[1]) << 8 | q(p[2])); } sys::tell(sys::Ev::Got("pic", format!("{key}\n{s}"))) }); }
        None
    }
    pub fn got_pic(&mut self, t: &str) { if let Some((k, d)) = t.split_once('\n') { let px: i32 = k.split(':').next().and_then(|x| x.parse().ok()).unwrap_or(0); let v: Vec<u32> = d.as_bytes().chunks(8).filter_map(|c| u32::from_str_radix(std::str::from_utf8(c).ok()?, 16).ok()).collect(); if v.len() == (px * px) as usize { if self.pics.len() > 6 { self.pics.clear() } self.pics.insert(k.into(), Arc::new(Img { w: px, h: px, d: v })); } } }

    // ---------- the search (the same index and the same points as in shell.qml) ----------
    pub fn look(&mut self, ui: &Ui, dir: &std::path::Path) {
        self.find.sel = 0; self.find.hits.clear(); self.find.scroll = Scroll::default(); let q = plain(self.find.text.trim()); if q.is_empty() { return }
        if self.find.index.is_empty() {
            let mut v = vec![]; let known: Vec<usize> = self.tab.rail.iter().flat_map(|g| g.pages.clone()).collect(); let mut add = |page: usize, name: &str, sec: &str, desc: &str, kind: &str| { let pn = ui.t(&self.tab.pages[page].0); let (l, s, d) = (ui.t(name), if sec.is_empty() { String::new() } else { ui.t(sec) }, if desc.is_empty() { String::new() } else { ui.t(desc) }); v.push(Found { page, l: plain(&l), s: plain(&s), p: plain(&pn), d: plain(&d), e: plain(name), label: l, section: s, kind: kind.into() }) };
            for &p in &known { if !self.tab.pages[p].0.is_empty() { let n = self.tab.pages[p].0.clone(); add(p, &n, "", "Page", "page") } }
            if let Some(a) = std::fs::read_to_string(dir.join("search.json")).ok().and_then(|s| serde_json::from_str::<Value>(&s).ok()).and_then(|v| v.as_array().cloned()) { for r in a { let s = |i: usize| r[i].as_str().unwrap_or(""); let p = r[0].as_u64().unwrap_or(999) as usize; if known.contains(&p) { add(p, s(1), s(2), s(3), if s(4).is_empty() { "row" } else { s(4) }) } } }
            self.find.index = v;
        }
        let toks: Vec<&str> = q.split_whitespace().collect(); let mut out = vec![];
        'each: for e in &self.find.index { let mut score = 0.0f32;
            for t in &toks { let mut best = 0.0f32; let none = vec![]; for a in std::iter::once(&t.to_string()).chain(self.tab.words.get(*t).unwrap_or(&none)) { let w = if a == t { 1.0 } else { 0.8 }; let a = a.as_str();
                let b = if e.l.starts_with(a) || e.l.contains(&format!(" {a}")) { 7.0 } else if e.l.contains(a) { 5.0 } else if e.e.contains(a) { 4.0 } else { 0.0 }; best = best.max(b * w); if e.s.contains(a) || e.p.contains(a) { best = best.max(3.0 * w) } if e.d.contains(a) { best = best.max(1.5 * w) } } if best == 0.0 { continue 'each } score += best }
            if e.kind == "page" { score += 1.0 } if e.l == q { score += 6.0 } out.push(Hit { page: e.page, label: e.label.clone(), section: e.section.clone(), kind: e.kind.clone(), score, key: format!("{}|{}|{}|{}", e.page, e.kind, e.label, e.section) }) }
        out.sort_by(|a, b| b.score.total_cmp(&a.score).then(a.label.encode_utf16().count().cmp(&b.label.encode_utf16().count()))); out.truncate(40); self.find.hits = out;
    }
    pub fn forget_index(&mut self) { self.find.index.clear() }
}
fn unpercent(s: &str) -> String { let b = s.as_bytes(); let mut o = vec![]; let mut i = 0; while i < b.len() { if b[i] == b'%' && i + 2 < b.len() { if let Ok(v) = u8::from_str_radix(&s[i + 1..i + 3], 16) { o.push(v); i += 3; continue } } o.push(b[i]); i += 1 } String::from_utf8_lossy(&o).into_owned() }
