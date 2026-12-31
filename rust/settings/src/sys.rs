//! The shell's own programs (rice-stats, hypr-set, rice-bar ...) do the work here too; this file starts them and listens.
use crate::theme::home;
use std::{io::{BufRead, BufReader, Read}, process::{Child, Command, Stdio}, sync::{mpsc, Mutex, OnceLock}, thread};

pub enum Ev { Got(&'static str, String), Show(String) }
type Tell = Box<dyn Fn(Ev) + Send>;
static TX: OnceLock<Mutex<Tell>> = OnceLock::new();
pub fn listen(f: Tell) { let _ = TX.set(Mutex::new(f)); }
pub fn tell(e: Ev) { if let Some(t) = TX.get() { t.lock().unwrap()(e) } }
pub fn bin(n: &str) -> String { home().join(".local/bin").join(n).to_string_lossy().into_owned() }

fn cmd(a: &[&str]) -> Command { let mut c = if a[0].contains('/') { Command::new(a[0]) } else { let own = bin(a[0]); if std::path::Path::new(&own).exists() { Command::new(own) } else { Command::new(a[0]) } }; c.args(&a[1..]).stdin(Stdio::null()); c }
/// start it and forget it
pub fn run(a: &[&str]) { if let Ok(mut c) = cmd(a).stdout(Stdio::null()).stderr(Stdio::null()).spawn() { let _ = thread::Builder::new().stack_size(64 << 10).spawn(move || { let _ = c.wait(); }); } }
/// start it, and `tag` gets what it said
pub fn ask(tag: &'static str, a: &[&str]) {
    let mut c = cmd(a); c.stdout(Stdio::piped()).stderr(Stdio::null());
    let _ = thread::Builder::new().stack_size(128 << 10).spawn(move || { let mut s = String::new(); if let Ok(mut p) = c.spawn() { if let Some(o) = p.stdout.as_mut() { let _ = o.read_to_string(&mut s); } let _ = p.wait(); } tell(Ev::Got(tag, s)) });
}
/// a program that goes on and says something line by line; it ends with the returned one
pub struct Stream(Child);
impl Drop for Stream { fn drop(&mut self) { let _ = self.0.kill(); let _ = self.0.wait(); } }
pub fn stream(tag: &'static str, a: &[&str]) -> Option<Stream> {
    let mut p = cmd(a).stdout(Stdio::piped()).stderr(Stdio::null()).spawn().ok()?; let o = p.stdout.take()?;
    let _ = thread::Builder::new().stack_size(128 << 10).spawn(move || for l in BufReader::new(o).lines().map_while(Result::ok) { tell(Ev::Got(tag, l)) });
    Some(Stream(p))
}
/// the settings of the window manager: one after another, and only the last value of the same one
pub struct Queue(mpsc::Sender<Vec<String>>);
impl Queue {
    pub fn new() -> Self {
        let (tx, rx) = mpsc::channel::<Vec<String>>();
        let _ = thread::Builder::new().stack_size(128 << 10).spawn(move || while let Ok(first) = rx.recv() {
            let mut q = vec![first];
            loop {
                while let Ok(n) = rx.try_recv() { q.retain(|x| !(n[0] == "set" && x[0] == "set" && x.get(1) == n.get(1))); q.push(n) }
                if q.is_empty() { break }
                let a = q.remove(0); let mut v = vec!["hypr-set"]; v.extend(a.iter().map(|s| s.as_str()));
                match cmd(&v).stdout(Stdio::null()).stderr(Stdio::piped()).output() { Ok(o) if !o.status.success() => { let e = String::from_utf8_lossy(&o.stderr); tell(Ev::Got("hypr-no", e.trim().lines().last().unwrap_or("").chars().take(90).collect())) } _ => {} }
            }
            tell(Ev::Got("hypr-set", String::new()));
        });
        Queue(tx)
    }
    pub fn add(&self, a: &[&str]) { let _ = self.0.send(a.iter().map(|s| s.to_string()).collect()); }
}
