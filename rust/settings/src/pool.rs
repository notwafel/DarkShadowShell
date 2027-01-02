//! Hands for work that is shared out: they stand ready all the time (making a thread for every picture took longer than many of the pictures).
use std::{cell::Cell, sync::{atomic::{AtomicUsize, Ordering::*}, Arc, Condvar, Mutex, OnceLock}};

struct Job { f: *const (dyn Fn() + Sync), left: AtomicUsize, hurt: AtomicUsize }
unsafe impl Send for Job {} unsafe impl Sync for Job {}
struct Shop { todo: Mutex<Vec<Arc<Job>>>, come: Condvar, over: Condvar, gate: Mutex<()>, hands: usize }
static SHOP: OnceLock<Shop> = OnceLock::new();
thread_local! { static HAND: Cell<bool> = const { Cell::new(false) }; }
fn shop() -> &'static Shop {
    SHOP.get_or_init(|| { let n = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(1).min(12) - 1; for k in 0..n { let _ = std::thread::Builder::new().name(format!("hand {k}")).stack_size(1 << 20).spawn(hand); } Shop { todo: Mutex::new(vec![]), come: Condvar::new(), over: Condvar::new(), gate: Mutex::new(()), hands: n } })
}
fn hand() {
    HAND.with(|h| h.set(true)); let s = loop { if let Some(s) = SHOP.get() { break s } std::thread::yield_now() };
    loop { let j = { let mut t = s.todo.lock().unwrap(); loop { if let Some(j) = t.pop() { break j } t = s.come.wait(t).unwrap() } };
        // (what it points to stays where it is until `left` is 0: see `run`)
        if std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| unsafe { (*j.f)() })).is_err() { j.hurt.fetch_add(1, SeqCst); } done(s, &j) }
}
fn done(s: &Shop, j: &Job) { if j.left.fetch_sub(1, AcqRel) == 1 { drop(s.gate.lock().unwrap()); s.over.notify_all() } }
/// `f` on up to n threads at once (this one is the first of them); it comes back when all of them are through. Each call of `f` takes work until there is none left
pub fn run(n: usize, f: impl Fn() + Sync) {
    let more = n.saturating_sub(1); if more == 0 || HAND.with(|h| h.get()) { return f() } let s = shop(); let more = more.min(s.hands); if more == 0 { return f() }
    let p: *const (dyn Fn() + Sync) = { let r: &(dyn Fn() + Sync) = &f; unsafe { std::mem::transmute::<&(dyn Fn() + Sync), &'static (dyn Fn() + Sync)>(r) } };
    let j = Arc::new(Job { f: p, left: AtomicUsize::new(more), hurt: AtomicUsize::new(0) });
    { let mut t = s.todo.lock().unwrap(); for _ in 0..more { t.push(j.clone()) } } if more == 1 { s.come.notify_one() } else { s.come.notify_all() }
    struct Wait<'a>(&'a Shop, &'a Arc<Job>);
    impl Drop for Wait<'_> { fn drop(&mut self) {
        // those that nobody has begun are taken back: the work is done already
        let back = { let mut t = self.0.todo.lock().unwrap(); let n = t.len(); t.retain(|j| !Arc::ptr_eq(j, self.1)); n - t.len() }; if back > 0 { self.1.left.fetch_sub(back, AcqRel); }
        let mut g = self.0.gate.lock().unwrap(); while self.1.left.load(Acquire) > 0 { g = self.0.over.wait(g).unwrap() } } }
    { let _w = Wait(s, &j); f() } if j.hurt.load(SeqCst) > 0 { panic!("a hand got hurt") }
}

#[cfg(test)] mod tests {
    #[test] fn all_of_it() { for n in [1usize, 2, 5, 40] { for _ in 0..300 { let at = std::sync::atomic::AtomicUsize::new(0); let sum = std::sync::atomic::AtomicUsize::new(0); super::run(n, || loop { let k = at.fetch_add(1, std::sync::atomic::Ordering::Relaxed); if k >= 100 { break } sum.fetch_add(k, std::sync::atomic::Ordering::Relaxed); }); assert_eq!(sum.load(std::sync::atomic::Ordering::Relaxed), 4950); } } }
}
