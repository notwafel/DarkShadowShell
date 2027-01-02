//! From the tree of items to the list of things to paint.
use crate::{anim, eng::{self, alive, e, num, ob, peek, yes}, fx, gfx::{self, hh, Canvas, Img, Paint, Stops, C}, img, ink, input, js::{Id, V}, layout, memo, types::{is, visual, Nat, A, T}};
use std::{cell::RefCell, collections::HashMap, sync::Arc};
use tiny_skia::{FillRule, LineCap, LineJoin, PathBuilder, Stroke, Transform};

fn origin(i: Id) -> (f64, f64) { let (w, h) = (num(i, A().width), num(i, A().height)); let o = num(i, A().origin) as i32; (match o % 3 { 0 => 0.0, 1 => w / 2.0, _ => w }, match o / 3 { 0 => 0.0, 1 => h / 2.0, _ => h }) }
/// from an item to its parent
pub fn matrix(i: Id) -> Transform {
    let a = A(); let (sx, sy) = anim::slide(i); let mut m = Transform::from_translate((num(i, a.x) + sx) as f32, (num(i, a.y) + sy) as f32);
    if ob(i).find(a.transform).is_some() { for t in eng::list(&peek(i, a.transform)).into_iter().rev() { if !alive(t) { continue } match ob(t).ty { T::Translate => m = m.pre_translate(num(t, a.x) as f32, num(t, a.y) as f32), T::Scale => { let (ox, oy) = (num(t, a.ox) as f32, num(t, a.oy) as f32); m = m.pre_translate(ox, oy).pre_scale(num(t, a.sx) as f32, num(t, a.sy) as f32).pre_translate(-ox, -oy) } T::Rotation => { let (ox, oy) = (num(t, a.ox) as f32, num(t, a.oy) as f32); let ang = num(t, a.angle); let (x, y) = axis(t); m = m.pre_translate(ox, oy); m = if x != 0.0 { m.pre_scale(1.0, ang.to_radians().cos() as f32) } else if y != 0.0 { m.pre_scale(ang.to_radians().cos() as f32, 1.0) } else { m.pre_concat(Transform::from_rotate(ang as f32)) }; m = m.pre_translate(-ox, -oy) } _ => {} } } }
    let (s, r) = (num(i, a.scale), num(i, a.rotation)); if s != 1.0 || r != 0.0 { let (ox, oy) = origin(i); m = m.pre_translate(ox as f32, oy as f32); if s != 1.0 { m = m.pre_scale(s as f32, s as f32) } if r != 0.0 { m = m.pre_concat(Transform::from_rotate(r as f32)) } m = m.pre_translate(-ox as f32, -oy as f32) } m
}
/// turned out of the plane (Coverflow): from the item to its parent in nine numbers, like Qt does it: the eye is 1024 pixels away
pub type Far = [f32; 9];
fn mul(a: &Far, b: &Far) -> Far { std::array::from_fn(|k| (0..3).map(|q| a[k / 3 * 3 + q] * b[q * 3 + k % 3]).sum()) }
fn flat(m: &Transform) -> Far { [m.sx, m.kx, m.tx, m.ky, m.sy, m.ty, 0.0, 0.0, 1.0] }
pub fn far_at(m: &Far, x: f32, y: f32) -> (f32, f32) { let w = m[6] * x + m[7] * y + m[8]; let w = if w.abs() < 1e-6 { 1e-6 } else { w }; ((m[0] * x + m[1] * y + m[2]) / w, (m[3] * x + m[4] * y + m[5]) / w) }
fn back(m: &Far) -> Option<Far> { let c = |a: usize, b: usize, c: usize, d: usize| m[a] * m[d] - m[b] * m[c]; let r = [c(4, 5, 7, 8), c(2, 1, 8, 7), c(1, 2, 4, 5), c(5, 3, 8, 6), c(0, 2, 6, 8), c(2, 0, 5, 3), c(3, 4, 6, 7), c(1, 0, 7, 6), c(0, 1, 3, 4)]; let d = m[0] * r[0] + m[1] * r[3] + m[2] * r[6]; if d.abs() < 1e-9 { return None } Some(r.map(|v| v / d)) }
pub fn tilt(i: Id) -> Option<Far> {
    let a = A(); ob(i).find(a.transform)?; let l = eng::list(&peek(i, a.transform)); if !l.iter().any(|t| alive(*t) && ob(*t).ty == T::Rotation && num(*t, a.angle) != 0.0 && axis(*t) != (0.0, 0.0)) { return None } let (sx, sy) = anim::slide(i); let mut m = flat(&Transform::from_translate((num(i, a.x) + sx) as f32, (num(i, a.y) + sy) as f32));
    for t in l.into_iter().rev() { if !alive(t) { continue } let (ox, oy) = (num(t, a.ox) as f32, num(t, a.oy) as f32); let mid = |q: Far| mul(&mul(&flat(&Transform::from_translate(ox, oy)), &q), &flat(&Transform::from_translate(-ox, -oy)));
        let q = match ob(t).ty { T::Translate => flat(&Transform::from_translate(num(t, a.x) as f32, num(t, a.y) as f32)), T::Scale => mid(flat(&Transform::from_scale(num(t, a.sx) as f32, num(t, a.sy) as f32))), T::Rotation => { let (x, y) = axis(t); let (s, c) = (num(t, a.angle) as f32).to_radians().sin_cos(); let e = 1.0 / 1024.0; if y != 0.0 { let s = if y < 0.0 { -s } else { s }; mid([c, 0.0, 0.0, 0.0, 1.0, 0.0, s * e, 0.0, 1.0]) } else if x != 0.0 { let s = if x < 0.0 { -s } else { s }; mid([1.0, 0.0, 0.0, 0.0, c, 0.0, 0.0, -s * e, 1.0]) } else { mid(flat(&Transform::from_rotate(num(t, a.angle) as f32))) } } _ => continue }; m = mul(&m, &q) }
    let (s, r) = (num(i, a.scale), num(i, a.rotation)); if s != 1.0 || r != 0.0 { let (ox, oy) = origin(i); let q = Transform::from_translate(ox as f32, oy as f32).pre_scale(s as f32, s as f32).pre_concat(Transform::from_rotate(r as f32)).pre_translate(-ox as f32, -oy as f32); m = mul(&m, &flat(&q)) } Some(m)
}
/// a point of the parent, in the item
pub fn into(i: Id, x: f32, y: f32) -> Option<(f32, f32)> { if let Some(m) = tilt(i) { return Some(far_at(&back(&m)?, x, y)) } Some(gfx::map(&matrix(i).invert()?, x, y)) }
/// such an item is drawn flat, as a picture, and the picture is laid into the room
fn tilted(i: Id, m: Far, cv: &mut Canvas, sc: f32) {
    let (w, h) = (num(i, A().width) as f32, num(i, A().height) as f32); if !(w > 0.0 && h > 0.0) { return } let m = mul(&flat(&cv.st.m), &m); let pad = 14.0; let c: [(f32, f32); 4] = [(-pad, -pad), (w + pad, -pad), (-pad, h + pad), (w + pad, h + pad)].map(|p| far_at(&m, p.0, p.1)); if [-pad, w + pad].iter().any(|x| m[6] * x + m[8] < 0.05) { return }
    let f = |g: fn(f32, f32) -> f32, s: f32, k: usize| c.iter().map(|p| if k == 0 { p.0 } else { p.1 }).fold(s, g); let bb = [f(f32::min, f32::MAX, 0), f(f32::min, f32::MAX, 1), f(f32::max, f32::MIN, 0), f(f32::max, f32::MIN, 1)]; let cl = cv.st.clip; if bb[2] <= cl[0] || bb[0] >= cl[2] || bb[3] <= cl[1] || bb[1] >= cl[3] { return }
    let k = strength(i, cv, sc); let mut p = sub(w + 2.0 * pad, h + 2.0 * pad, k); p.st.m = p.st.m.pre_translate(pad, pad); body(i, &mut p, k); if p.items.is_empty() { return } let (im, key) = made(i, 0, &p); let to = Transform::from_translate(-pad, -pad).pre_scale((w + 2.0 * pad) / im.w as f32, (h + 2.0 * pad) / im.h as f32); let Some(inv) = back(&mul(&m, &flat(&to))) else { return }; cv.far(&im, key, inv, bb)
}
fn axis(t: Id) -> (f64, f64) { let v = peek(t, crate::js::at("axis")); if let V::J(j) = v { let g = |k| crate::js::from(crate::js::gets(j.0, k).0).num(); (g("x"), g("y")) } else { (num(t, crate::js::at("axis.x")), num(t, crate::js::at("axis.y"))) } }
pub fn scene(i: Id) -> Transform { let mut m = Transform::identity(); let mut i = i; while i != 0 && alive(i) && visual(ob(i).ty) && !is(ob(i).ty, T::Window) { m = m.post_concat(matrix(i)); i = ob(i).up } m }
fn col(v: V) -> C { if let V::C(c) = v { c } else { [0.0; 4] } }

#[derive(Default)]
struct Kept { pics: HashMap<u64, (Arc<Img>, u32)>, fx: HashMap<Id, Id>, frame: u32, bytes: usize, /// the number of the last picture of an item (see `made`)
    before: HashMap<(Id, u8), u64>, /// how an item was turned and scaled the last time, and when it moved like that
    lie: HashMap<Id, ([f32; 6], u32, u32)>, /// how large an item with a picture of its own was shown, and when that changed
    large: HashMap<Id, (f32, u32, u32)> }
thread_local! { static KEPT: RefCell<Kept> = RefCell::new(Default::default()); }
pub fn gone(i: Id) { let f = KEPT.with(|k| k.try_borrow_mut().ok().and_then(|mut k| { k.lie.remove(&i); k.large.remove(&i); for q in 0..6 { k.before.remove(&(i, q)); } k.fx.remove(&i) })); if let Some(f) = f { eng::kill(f) } }
/// pictures nobody drew lately
pub fn tidy() { KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; k.pics.retain(|_, v| f - v.1 < 3); k.bytes = k.pics.values().map(|v| v.0.d.len() * 4).sum() }); layout::with(|t| t.tidy()) }
/// the number of this picture of a window
pub fn turn() -> u32 { KEPT.with(|k| k.borrow().frame) }
pub fn has(key: u64) -> bool { KEPT.with(|k| k.borrow().pics.contains_key(&key)) }
fn tells() -> bool { static T: std::sync::OnceLock<bool> = std::sync::OnceLock::new(); *T.get_or_init(|| std::env::var_os("RICE_RS_PICS").is_some()) }
/// it is still looked at, though nobody had to ask for it
pub fn touch(key: u64) { KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; if let Some(p) = k.pics.get_mut(&key) { p.1 = f } }) }
/// a picture that was worked out before, or a new one
pub fn kept(key: u64, make: impl FnOnce() -> Img) -> Arc<Img> { memo::pic(key); if let Some(i) = KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; k.pics.get_mut(&key).map(|p| { p.1 = f; p.0.clone() }) }) { return i } let i = Arc::new(make()); KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; k.bytes += i.d.len() * 4; k.pics.insert(key, (i.clone(), f)); }); i }
/// the picture of a part of the window. Where only a piece of it is another one than the last time, only that piece is painted
pub fn made(who: Id, what: u8, c: &Canvas) -> (Arc<Img>, u64) {
    let key = c.key(); memo::pic(key); if let Some(i) = KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; let i = k.pics.get_mut(&key).map(|p| { p.1 = f; p.0.clone() }); if i.is_some() { k.before.insert((who, what), key); } i }) { return (i, key) }
    (repaint(who, what, key, c), key)
}
fn repaint(who: Id, what: u8, key: u64, c: &Canvas) -> Arc<Img> {
    let t0 = std::time::Instant::now(); let big = c.pw * c.ph >= 96 * 96; let tiles = if big { c.tiles() } else { vec![] };
    let old = if big { KEPT.with(|k| { let mut k = k.borrow_mut(); let was = k.before.remove(&(who, what))?; let t = gfx::fine(was)?; let i = k.pics.remove(&was)?.0; k.bytes = k.bytes.saturating_sub(i.d.len() * 4); Some((i, t)) }) } else { None };
    let img = match old { Some((i, t)) if i.w == c.pw && i.h == c.ph && t.len() == tiles.len() => { let r = gfx::changed(&tiles, &t, c.pw, c.ph); let size: i64 = r.iter().map(|a| ((a[2] - a[0]) * (a[3] - a[1])) as i64).sum(); if size * 10 < (c.pw as i64 * c.ph as i64) * 8 { let mut m = Arc::try_unwrap(i).unwrap_or_else(|i| Img { w: i.w, h: i.h, d: i.d.clone() }); layout::with(|t| c.paint(&mut m.d, &r, t)); m } else { layout::with(|t| c.picture(t)) } } _ => layout::with(|t| c.picture(t)) };
    if tells() { eprintln!("pic {}x{}:{} {:.2} ms", c.pw, c.ph, what, t0.elapsed().as_secs_f64() * 1000.0) } let i = Arc::new(img); if big { gfx::fine_is(key, Arc::new(tiles)) } KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; k.bytes += i.d.len() * 4; k.pics.insert(key, (i.clone(), f)); if big { k.before.insert((who, what), key); } }); i
}
/// an effect that works on every pixel alone: done anew only where the picture under it is another one. `same`: everything but the picture
pub fn over(who: Id, key: u64, src: u64, same: u64, im: &Img, go: impl Fn(&mut Img, [i32; 4])) -> Arc<Img> {
    memo::pic(key);
    if let Some(i) = KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; let i = k.pics.get_mut(&key).map(|p| { p.1 = f; p.0.clone() }); if i.is_some() { k.before.insert((who, 5), key); } i }) { return i }
    let t0 = std::time::Instant::now(); let fine = gfx::fine(src).map(|f| f.iter().map(|v| { let mut h = same; hh(&mut h, *v); h }).collect::<Vec<u64>>()); let whole = || { let mut o = Img { w: im.w, h: im.h, d: im.d.clone() }; go(&mut o, [0, 0, im.w, im.h]); o };
    let img = match &fine { None => whole(), Some(t) => { let old = KEPT.with(|k| { let mut k = k.borrow_mut(); let was = k.before.remove(&(who, 5))?; let t = gfx::fine(was)?; let i = k.pics.remove(&was)?.0; k.bytes = k.bytes.saturating_sub(i.d.len() * 4); Some((i, t)) });
        match old { Some((i, q)) if i.w == im.w && i.h == im.h && q.len() == t.len() => { let mut o = Arc::try_unwrap(i).unwrap_or_else(|i| Img { w: i.w, h: i.h, d: i.d.clone() }); for r in gfx::changed(t, &q, im.w, im.h) { for y in r[1]..r[3] { let (a, b) = ((y * im.w + r[0]) as usize, (y * im.w + r[2]) as usize); o.d[a..b].copy_from_slice(&im.d[a..b]) } go(&mut o, r) } o } _ => whole() } } };
    if tells() { eprintln!("pic fx{}x{} {:.2} ms", im.w, im.h, t0.elapsed().as_secs_f64() * 1000.0) } let i = Arc::new(img); if let Some(t) = fine { gfx::fine_is(key, Arc::new(t)) } KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; k.bytes += i.d.len() * 4; k.pics.insert(key, (i.clone(), f)); k.before.insert((who, 5), key); }); i
}
/// before the windows are drawn: one turn for all of them (not one each: with many windows a picture would be old before its window comes again)
pub fn turn_begins() { gfx::frame_begins(); KEPT.with(|k| { let mut k = k.borrow_mut(); k.frame = k.frame.wrapping_add(1); let f = k.frame; if f % 30 == 0 || k.bytes > 64 << 20 { let old = if k.bytes > 64 << 20 { 4 } else { 30 }; k.pics.retain(|_, v| f - v.1 < old); k.bytes = k.pics.values().map(|v| v.0.d.len() * 4).sum() } }) }
thread_local! { static SOON: std::cell::Cell<bool> = const { std::cell::Cell::new(false) }; }
/// something was drawn in a hurry (another size, a picture of a picture): it wants a few more turns, until it stands and is drawn as sharp as it should be
pub fn hurried() -> bool { SOON.with(|s| s.replace(false)) }
pub fn hurry() { SOON.with(|s| s.set(true)) }
/// a picture outside of the loop of windows (--check, --shot, --bench): a turn of its own
pub fn alone(win: Id, cv: &mut Canvas, w: f64, h: f64, scale: f32) { turn_begins(); frame(win, cv, w, h, scale) }
pub fn frame(win: Id, cv: &mut Canvas, w: f64, h: f64, scale: f32) {
    cv.begin((w * scale as f64).round() as i32, (h * scale as f64).round() as i32, Transform::from_scale(scale, scale)); let c = col(peek(win, A().color)); if c[3] > 0.0 { cv.rect(0.0, 0.0, w as f32, h as f32, [0.0; 4], c, None, 0.0, [0.0; 4]) } kids(win, cv, scale, 2)
}
/// which: 0 those behind the item (z below 0), 1 those before it, 2 all
fn kids(i: Id, cv: &mut Canvas, sc: f32, which: u8) { memo::looked(i); let k = ob(i).kids.clone(); let zs: Vec<f64> = k.iter().map(|c| if ob(*c).find(A().z).is_some() { num(*c, A().z) } else { 0.0 }).collect(); if zs.iter().all(|z| *z == 0.0) { if which != 0 { for c in k { item(c, cv, sc) } } return } let mut o: Vec<usize> = (0..k.len()).collect(); o.sort_by(|a, b| zs[*a].total_cmp(&zs[*b])); for q in o { if (which == 0 && zs[q] >= 0.0) || (which == 1 && zs[q] < 0.0) { continue } if alive(k[q]) { item(k[q], cv, sc) } } }
fn item(i: Id, cv: &mut Canvas, sc: f32) {
    let a = A(); let t = ob(i).ty; if t == T::Repeater { return } memo::looked(i); if !yes(i, a.shown) { return } let op = num(i, a.opacity); if op < 0.002 { return } cv.save(); cv.st.op *= if op >= 1.0 || op < 0.04 { op.min(1.0) as f32 } else { /* (finer steps than these nobody sees, and each one means painting it again) */ (op as f32 * 160.0).round() / 160.0 }; if let Some(m) = tilt(i) { memo::cut(None); if !cv.hidden() { tilted(i, m, cv, sc) } cv.restore(); return } cv.st.m = cv.st.m.pre_concat(matrix(i));
    if cv.st.m.sx.abs() + cv.st.m.kx.abs() < 1e-4 || cv.st.m.sy.abs() + cv.st.m.ky.abs() < 1e-4 { cv.restore(); return }
    // what scrolls goes by whole pixels: its letters stay as sharp as they were, and it only has to be laid somewhere else
    { let u = ob(i).up; if u != 0 && is(ob(u).ty, T::Flickable) && ob(u).kids.first() == Some(&i) && cv.upright() { let m = &mut cv.st.m; m.tx = m.tx.round(); m.ty = m.ty.round() } }
    let go = |cv: &mut Canvas| { if cv.hidden() { memo::cut(None) } if yes(i, a.layer) && !cv.hidden() { layer(i, cv, sc) } else if !(moves(i, &cv.st.m) && !cv.hidden() && whirl(i, cv, sc)) { body(i, cv, sc) } };
    if !ob(i).kids.is_empty() || matches!(t, T::Shape | T::MultiEffect | T::ShaderEffect | T::ShaderEffectSource | T::Canvas) { memo::item(i, cv, sc, go) } else if memo::says_why() { let t = std::time::Instant::now(); go(cv); let d = t.elapsed().as_secs_f64() * 1000.0; if d > 2.0 { eprintln!("leaf: {d:.1} ms {} {} {} {}", ob(i).what, num(i, a.width), peek(i, a.source).s(), peek(i, a.text).s()) } } else { go(cv) } cv.restore()
}
/// it was scaled or turned another way a moment ago, or it is turned and was somewhere else (and there is something in it)
fn moves(i: Id, to: &Transform) -> bool {
    let a = A(); let o = ob(i); if num(i, a.scale) == 1.0 && num(i, a.rotation) == 0.0 && o.find(a.transform).is_none() && !KEPT.with(|k| k.borrow().lie.contains_key(&i)) { return false } if o.kids.is_empty() && !is(o.ty, T::Text) { return false }
    let m = matrix(i); let m = [m.sx, m.kx, m.ky, m.sy, if m.kx.abs() > 1e-3 { to.tx } else { 0.0 }, if m.kx.abs() > 1e-3 { to.ty } else { 0.0 }]; KEPT.with(|k| { let mut k = k.borrow_mut(); let f = k.frame; let (was, at, seen) = k.lie.get(&i).copied().unwrap_or((m, u32::MAX, f)); let other = was.iter().zip(&m).any(|(a, b)| (a - b).abs() > 1e-5); let at = if other && f - seen < 12 { f } else { at }; k.lie.insert(i, (m, at, f)); if at != u32::MAX && f - at < 10 { memo::loose(); hurry() } at != u32::MAX && f - at < 8 })
}
/// while it moves it is a picture that is laid down larger, smaller or turned (the letters are not cut out anew in every size); as soon as it stands it is drawn again
fn whirl(i: Id, cv: &mut Canvas, sc: f32) -> bool {
    let (w, h) = (num(i, A().width) as f32, num(i, A().height) as f32); if !(w >= 4.0 && h >= 4.0 && w * sc < 3000.0 && h * sc < 3000.0) { return false } let c = gfx::corners(&cv.st.m, 0.0, 0.0, w, h); let l = cv.st.clip; if c[2] <= l[0] || c[0] >= l[2] || c[3] <= l[1] || c[1] >= l[3] { return false }
    let m = &cv.st.m; let now = (m.sx * m.sx + m.ky * m.ky).sqrt().max((m.sy * m.sy + m.kx * m.kx).sqrt()); let mut k = sc; while k < now * 0.9 && k < sc * 4.0 { k *= 2.0 } while k > now * 2.1 && k > sc / 8.0 { k /= 2.0 }
    let pad = (w.max(h) * 0.12).clamp(16.0, 90.0).ceil(); let (pw, ph) = (((w + 2.0 * pad) * k).ceil().min(6000.0), ((h + 2.0 * pad) * k).ceil().min(6000.0)); let mut p = Canvas::default(); p.begin(pw as i32, ph as i32, Transform::from_scale(k, k).pre_translate(pad, pad)); body(i, &mut p, k); if p.items.is_empty() { return true } /* (pictures alone: laid down as they are, not by way of another one) */ if p.items.len() < 4 && p.only_pictures() { return false } if p.over_the_edge() { return false }
    let (im, key) = made(i, 4, &p); let (iw, ih) = (im.w as f32, im.h as f32); cv.bare = true; cv.img(&im, key, -pad, -pad, iw / k, ih / k, [0.0, 0.0, iw, ih], None, false); true
}
fn body(i: Id, cv: &mut Canvas, sc: f32) {
    let a = A(); let t = ob(i).ty;
    if yes(i, a.clip) { let (w, h) = (num(i, a.width) as f32, num(i, a.height) as f32); if t == T::ClippingRectangle { } else if cv.upright() { cv.clip(0.0, 0.0, w, h); if cv.hidden() { return } } else { return turned_clip(i, cv, sc, w, h, 0.0) } }
    if t == T::ClippingRectangle { let (w, h) = (num(i, a.width) as f32, num(i, a.height) as f32); let r = num(i, a.radius) as f32; paint(i, cv, sc); if r <= 0.0 && cv.upright() { cv.save(); cv.clip(0.0, 0.0, w, h); if !cv.hidden() { kids(i, cv, sc, 2) } cv.restore() } else { cv.save(); turned_kids(i, cv, sc, w, h, r); cv.restore() } let bw = num(i, a.bw) as f32; if bw > 0.0 { cv.rect(0.0, 0.0, w, h, [r; 4], [0.0; 4], None, bw, col(peek(i, a.bc))) } return }
    if !ob(i).kids.is_empty() { kids(i, cv, sc, 0) } paint(i, cv, sc); if alive(i) && !ob(i).kids.is_empty() { kids(i, cv, sc, 1) }
}
fn turned_clip(i: Id, cv: &mut Canvas, sc: f32, w: f32, h: f32, r: f32) { let k = strength(i, cv, sc); let mut c = sub(w, h, k); kids(i, &mut c, k, 0); paint(i, &mut c, k); kids(i, &mut c, k, 1); lay(i, cv, &c, w, h, r) }
fn turned_kids(i: Id, cv: &mut Canvas, sc: f32, w: f32, h: f32, r: f32) { if let Some(q) = cv.round(0.0, 0.0, w, h, r) { if !cv.hidden() { kids(i, cv, sc, 2) } cv.end_round(q); return } let k = strength(i, cv, sc); let mut c = sub(w, h, k); kids(i, &mut c, k, 2); lay(i, cv, &c, w, h, r) }
fn lay(who: Id, cv: &mut Canvas, c: &Canvas, w: f32, h: f32, r: f32) { if c.items.is_empty() { return } let (i, key) = made(who, 1, c); let (iw, ih) = (i.w as f32, i.h as f32); cv.img(&i, key, 0.0, 0.0, w, h, [0.0, 0.0, iw, ih], if r > 0.0 { Some(([0.0, 0.0, w, h], r)) } else { /* (a clip has hard edges in Qt: two halves that meet show no line between them) */ None }, false) }
/// a picture of its own is drawn as large as it is shown. While that changes from frame to frame it goes in steps: the picture serves for
/// many frames and is only laid down a little smaller, and is drawn for its real size as soon as it stands
fn strength(i: Id, cv: &Canvas, sc: f32) -> f32 {
    let m = &cv.st.m; let k = (m.sx * m.sx + m.ky * m.ky).sqrt().max((m.sy * m.sy + m.kx * m.kx).sqrt()); let k = if (k - sc).abs() < sc * 0.02 { sc } else { k.clamp(0.05, sc * 3.0) };
    let moving = KEPT.with(|q| { let mut q = q.borrow_mut(); let f = q.frame; let (was, at, seen) = q.large.get(&i).copied().unwrap_or((k, u32::MAX, f)); let other = (was / k - 1.0).abs() > 1e-4; if !other && at == u32::MAX { if q.large.contains_key(&i) { q.large.insert(i, (k, at, f)); } else if k != sc { q.large.insert(i, (k, at, f)); } return false } let at = if other && f - seen < 12 { f } else if f - at.min(f) > 20 { u32::MAX } else { at }; q.large.insert(i, (k, at, f)); at != u32::MAX && f - at < 8 });
    if moving { memo::loose(); hurry(); (sc * 2f32.powf(((k / sc).log2() * 4.0 - 0.02).ceil() / 4.0)).clamp(0.05, sc * 3.0) } else { k }
}
fn sub(w: f32, h: f32, k: f32) -> Canvas { let mut c = Canvas::default(); let (pw, ph) = (((w * k).round().max(1.0)).min(6000.0), ((h * k).round().max(1.0)).min(6000.0)); c.begin(pw as i32, ph as i32, Transform::from_scale(pw / w.max(0.01), ph / h.max(0.01))); c }
/// what an item looks like, alone: for effects that need it as a picture
pub fn picture(i: Id, k: f32) -> Option<(Arc<Img>, u64)> {
    if !alive(i) { return None } let (w, h) = (num(i, A().width) as f32, num(i, A().height) as f32); if !(w > 0.0 && h > 0.0) { return None }
    if ob(i).ty == T::ShaderEffectSource { let s = peek(i, A().sitem).o(); let (im, key) = picture(s, k)?; if let V::J(j) = peek(i, crate::js::at("textureSize")) { let g = |n| crate::js::from(crate::js::gets(j.0, n).0).num(); let (tw, th) = (g("width").ceil() as i32, g("height").ceil() as i32); if tw > 0 && th > 0 { let r = if let V::J(j) = peek(i, A().srect) { let g = |n| crate::js::from(crate::js::gets(j.0, n).0).num() as f32 * k; [g("x"), g("y"), g("width"), g("height")] } else { [0.0; 4] }; let r = if r[2] > 0.0 && r[3] > 0.0 { r } else { [0.0, 0.0, im.w as f32, im.h as f32] }; let mut q = key; for v in [tw, th, r[0] as i32, r[1] as i32, r[2] as i32, r[3] as i32] { hh(&mut q, v as u64) } return Some((kept(q, || fx::small(&im, r, tw, th)), q)) } } if let V::J(j) = peek(i, A().srect) { let g = |n| crate::js::from(crate::js::gets(j.0, n).0).num() as f32 * k; let (x, y, rw, rh) = (g("x").round() as i32, g("y").round() as i32, g("width").round() as i32, g("height").round() as i32); if rw > 0 && rh > 0 { let mut q = key; for v in [x, y, rw, rh] { hh(&mut q, v as u64) } return Some((kept(q, || fx::part(&im, x, y, rw, rh)), q)) } } return Some((im, key)) }
    if yes(i, A().layer) { if let Some(ef) = effect(i) { let mut c = sub(w, h, k); shown(i, &mut c, k); return fx::apply(ef, Some(made(i, 2, &c)), w, h, k) } }
    let mut c = sub(w, h, k); shown(i, &mut c, k); Some(made(i, 2, &c))
}
fn shown(i: Id, c: &mut Canvas, k: f32) { kids(i, c, k, 0); if ob(i).ty == T::ClippingRectangle { body(i, c, k) } else { paint(i, c, k); kids(i, c, k, 1) } }
thread_local! { static GRAB: RefCell<(u32, Option<Arc<Img>>)> = const { RefCell::new((0, None)) }; }
/// item.grabToImage: the last picture that was taken has an address
pub fn grab(i: Id, sz: Option<(f64, f64)>) -> String { let (w, h) = (num(i, A().width) as f32, num(i, A().height) as f32); let (tw, th) = sz.map(|s| (s.0 as f32, s.1 as f32)).unwrap_or((w, h)); if !(w > 0.0 && h > 0.0 && tw >= 1.0 && th >= 1.0) { return String::new() } gfx::frame_begins(); let mut c = Canvas::default(); c.begin(tw as i32, th as i32, Transform::from_scale(tw / w, th / h)); shown(i, &mut c, tw / w); let p = Arc::new(layout::with(|t| c.picture(t))); GRAB.with(|g| { let mut g = g.borrow_mut(); g.0 += 1; g.1 = Some(p); format!("itemgrabber:#{}", g.0) }) }
pub fn grabbed(u: &str) -> Option<Arc<Img>> { GRAB.with(|g| { let g = g.borrow(); if u == format!("itemgrabber:#{}", g.0) { g.1.clone() } else { None } }) }
/// what grabToImage hands over: the picture's address, and saveToFile
pub fn grab_says(u: &str) -> crate::js::JSValue {
    use crate::js::{self, JSValue}; unsafe extern "C" fn save(_: *mut js::JSContext, t: JSValue, n: std::ffi::c_int, a: *mut JSValue) -> JSValue { let (u, p) = (js::from(js::gets(t, "url").0).s(), js::arg(js::args(n, a), 0).s()); js::to(&V::B(grabbed(&u).is_some_and(|m| crate::img::write(&m, &p)))) }
    let o = js::obj(); js::set(o, "url", js::text(u)); js::def(o, "saveToFile", 1, save); o
}
/// the effect of a layer: made once for its item
fn effect(i: Id) -> Option<Id> { let c = peek(i, A().effect).o(); if c == 0 { return None } if let Some(f) = KEPT.with(|k| k.borrow().fx.get(&i).copied()) { return Some(f) } let f = eng::spawn(c, 0, 0, |_| {})?; KEPT.with(|k| k.borrow_mut().fx.insert(i, f)); for (a, s) in [(A().width, A().width), (A().height, A().height)] { eng::follow(f, a, i, s) } Some(f) }
/// an effect that does nothing but round the corners: how much
fn only_round(f: Id, w: f32, h: f32) -> Option<f32> {
    let a = A(); let size = |i: Id| (num(i, a.width) as f32 - w).abs() < 0.6 && (num(i, a.height) as f32 - h).abs() < 0.6; if ob(f).ty == T::ShaderEffect { return peek(f, a.frag).s().contains("round.frag").then(|| num(f, crate::js::at("r")) as f32) }
    if ob(f).ty != T::MultiEffect || !yes(f, a.mon) || yes(f, a.minv) || yes(f, a.blurOn) || yes(f, crate::js::at("shadowEnabled")) || [a.sat, a.bright, a.contrast, crate::js::at("colorization")].iter().any(|p| num(f, *p) != 0.0) { return None }
    let s = peek(f, a.msrc).o(); if !alive(s) || !size(s) { return None } memo::looked(s); let k = if ob(s).ty == T::Rectangle { if !ob(s).kids.is_empty() { return None } s } else if ob(s).ty == T::Item && ob(s).kids.len() == 1 { ob(s).kids[0] } else { return None }; if !alive(k) { return None } memo::looked(k);
    if ob(k).ty != T::Rectangle || !ob(k).kids.is_empty() || !size(k) || num(k, a.x) != 0.0 || num(k, a.y) != 0.0 || num(k, a.opacity) < 0.999 || num(k, a.scale) != 1.0 || col(peek(k, a.color))[3] < 0.999 || [a.rtl, a.rtr, a.rbl, a.rbr].iter().any(|p| ob(k).find(*p).is_some()) || peek(k, a.gradient).o() != 0 { return None } Some(num(k, a.radius) as f32)
}
/// an effect that does nothing but give a shadow
fn only_shadow(f: Id) -> bool { let a = A(); ob(f).ty == T::MultiEffect && yes(f, crate::js::at("shadowEnabled")) && !yes(f, a.mon) && !(yes(f, a.blurOn) && num(f, a.blur) > 0.0) && [a.sat, a.bright, a.contrast, crate::js::at("colorization")].iter().all(|p| num(f, *p) == 0.0) }
fn layer(i: Id, cv: &mut Canvas, sc: f32) {
    let (w, h) = (num(i, A().width) as f32, num(i, A().height) as f32); if !(w > 0.0 && h > 0.0) { return } let lim = gfx::corners(&cv.st.m, 0.0, 0.0, w, h); let c = cv.st.clip; if lim[2] <= c[0] || lim[0] >= c[2] || lim[3] <= c[1] || lim[1] >= c[3] { memo::cut(Some(lim)); return }
    let ef = effect(i); if ef.is_none() && cv.st.op > 0.995 && num(i, crate::js::at("layer.samples")) == 0.0 && matches!(peek(i, crate::js::at("layer.textureSize")), V::U) { return body(i, cv, sc) } if let Some(r) = ef.and_then(|f| only_round(f, w, h)) { if let Some(q) = cv.round(0.0, 0.0, w, h, r) { if !cv.hidden() { shown(i, cv, sc) } cv.end_round(q); return } }
    // a shadow: it lies under the things themselves, and they are drawn as they are
    if let Some(f) = ef.filter(|f| only_shadow(*f)) { let n = |s: &str| num(f, crate::js::at(s)) as f32; let r = (n("shadowBlur") * num(f, A().blurMax) as f32).max(0.0); let c = match peek(f, crate::js::at("shadowColor")) { V::C(c) => c, _ => [0.0, 0.0, 0.0, 1.0] }; let c = [c[0], c[1], c[2], c[3] * n("shadowOpacity")]; let k = fx::low(sc, r.max(1.0) * 2.0); let e = (r * 1.5 + 2.0).ceil(); let (dx, dy) = (n("shadowHorizontalOffset"), n("shadowVerticalOffset"));
        if c[3] > 0.003 { let mut p = Canvas::default(); let (pw, ph) = (((w + 2.0 * e) * k).ceil().clamp(1.0, 6000.0), ((h + 2.0 * e) * k).ceil().clamp(1.0, 6000.0)); p.begin(pw as i32, ph as i32, Transform::from_scale(k, k).pre_translate(e, e)); shown(i, &mut p, k); if !p.items.is_empty() { let (im, key) = made(i, 3, &p); let mut q = key; hh(&mut q, 0x5ade); for v in [r, k, c[0], c[1], c[2], c[3]] { hh(&mut q, v.to_bits() as u64) } let s = kept(q, || fx::shade(&im, r * k, c)); let (iw, ih) = (s.w as f32, s.h as f32); cv.img(&s, q, dx - e, dy - e, pw / k, ph / k, [0.0, 0.0, iw, ih], None, false) } } return body(i, cv, sc) }
    let blurs = ef.is_some_and(|f| ob(f).ty == T::MultiEffect && yes(f, A().blurOn) && !yes(f, A().mon)); let mut k = strength(i, cv, sc); if blurs { let f = ef.unwrap(); k = fx::low(k, (num(f, A().blur) * num(f, A().blurMax)) as f32) } if let V::J(j) = peek(i, crate::js::at("layer.textureSize")) { let tw = crate::js::from(crate::js::gets(j.0, "width").0).num() as f32; if tw > 0.0 { k = tw / w } }
    let mut c = sub(w, h, k); shown(i, &mut c, k); if c.items.is_empty() { return } let p = made(i, 3, &c); let Some((im, key)) = (match ef { Some(f) => fx::apply_(f, Some(p), w, h, k, true), None => Some(p) }) else { return }; let (iw, ih) = (im.w as f32, im.h as f32); cv.img(&im, key, 0.0, 0.0, w, h, [0.0, 0.0, iw, ih], None, false)
}

pub fn stops(g: Id) -> Stops { let a = A(); let mut v: Vec<(f32, C)> = ob(g).own.iter().filter(|s| alive(**s) && ob(**s).ty == T::GradientStop).map(|s| (num(*s, a.position) as f32, col(peek(*s, a.color)))).collect(); v.extend(eng::list(&peek(g, a.stops)).into_iter().filter(|s| alive(*s)).map(|s| (num(s, a.position) as f32, col(peek(s, a.color))))); v.sort_by(|a, b| a.0.total_cmp(&b.0)); Arc::new(v) }
fn paint(i: Id, cv: &mut Canvas, sc: f32) {
    let a = A(); let t = ob(i).ty; if t == T::Item || matches!(t, T::MouseArea | T::Row | T::Column | T::Flow | T::Grid | T::Loader | T::FocusScope | T::DropArea) || is(t, T::Flickable) || cv.hidden() { return }
    let (w, h) = (num(i, a.width) as f32, num(i, a.height) as f32);
    match t {
        T::Rectangle | T::ClippingRectangle => {
            if !(w > 0.0 && h > 0.0) { return } let c = col(peek(i, a.color)); let g = peek(i, a.gradient).o(); let bw = if ob(i).find(a.bw).is_some() || ob(i).find(a.bc).is_some() { (match ob(i).find(a.bw) { Some(_) => num(i, a.bw), None => 1.0 }) as f32 } else { 0.0 }; let bc = if bw > 0.0 { col(peek(i, a.bc)) } else { [0.0; 4] }; if c[3] < 0.002 && g == 0 && (bw <= 0.0 || bc[3] < 0.002) { return }
            let r = num(i, a.radius) as f32; let q = |x| match ob(i).find(x) { Some(p) => match eng::read(i, p) { V::U => r, v => v.num() as f32 }, None => r }; let rad = [q(a.rtl), q(a.rtr), q(a.rbr), q(a.rbl)]; let to = if alive(g) { Some((stops(g), num(g, a.orient) as i32 == 1)) } else { None };
            let sharp = rad.iter().all(|r| *r <= 0.0) && cv.upright() && !(ob(i).find(crate::js::at("antialiasing")).is_some() && yes(i, crate::js::at("antialiasing")));
            if sharp { let m = cv.st.m; let s = |v: f32| (v - 0.5).ceil(); let c4 = gfx::corners(&m, 0.0, 0.0, w, h); let (l, tp, rr, b) = (s(c4[0]), s(c4[1]), s(c4[2]), s(c4[3])); if rr <= l || b <= tp { return } cv.st.m = Transform::identity(); let bw = if bw > 0.0 { (bw * m.sx).round().max(1.0) } else { 0.0 }; cv.rect(l, tp, rr - l, b - tp, [0.0; 4], c, to, bw, bc); cv.st.m = m } else { cv.rect(0.0, 0.0, w, h, rad, c, to, bw, bc) }
        }
        _ if is(t, T::Text) => { let c = col(peek(i, a.color)); if c[3] < 0.004 { return } let l = layout::laid(i); if t == T::TextEdit { memo::loose() } if l.empty && t != T::TextEdit { return } let (pl, pt, pr, _) = layout::pads(i); let y = pt + layout::valign(i, &l); let wide = (w as f64 - pl - pr) as f32; if t == T::TextEdit { for r in input::chosen(i, &l) { cv.rect(pl as f32 + r[0], y as f32 + r[1], r[2], r[3], [0.0; 4], col(peek(i, crate::js::at("selectionColor"))), None, 0.0, [0.0; 4]) } } layout::with(|tx| cv.text(&l, pl as f32, y as f32, wide, num(i, a.halign) as u8, c, tx)); if t == T::TextEdit && input::writes(i) && crate::blink_on() { let r = input::caret(i); cv.rect(r[0].round(), r[1], 1.5, r[3], [0.0; 4], c, None, 0.0, [0.0; 4]) } }
        T::TextInput => field(i, cv, w, h),
        T::Image | T::IconImage => { num(i, a.img); let Nat::Image(s) = &ob(i).n else { return }; let s = s.clone(); cv.sharp = !yes(i, crate::js::at("smooth")); picture_of(cv, &s, w, h, if ob(i).ty == T::IconImage { 1 } else { num(i, a.fillMode) as i32 }, num(i, a.halign) as i32, num(i, a.valign) as i32) }
        T::VideoOutput => { memo::loose(); let Some((im, key)) = crate::media::picture(i) else { return }; let r = crate::media::place(i).map(|v| v as f32); let (iw, ih) = (im.w as f32, im.h as f32); let over = r[0] < -0.01 || r[1] < -0.01; cv.save(); if over { cv.clip(0.0, 0.0, w, h) } cv.img(&im, key, r[0], r[1], r[2], r[3], [0.0, 0.0, iw, ih], None, false); cv.restore() }
        T::ScreencopyView => if let Nat::Image(s) = &ob(i).n { memo::loose(); let s = s.clone(); let (im, _, key) = s.at(1.0); let (iw, ih) = (im.w as f32, im.h as f32); cv.img(&im, key, 0.0, 0.0, w, h, [0.0, 0.0, iw, ih], None, false) },
        T::Canvas => { let k = strength(i, cv, sc); let p = ink::shown(i, k); memo::inked(i); if let Some((im, key)) = p { let (iw, ih) = (w * k, h * k); cv.img(&im, key, 0.0, 0.0, w, h, [0.0, 0.0, iw, ih], None, false) } }
        T::Shape => shape(i, cv), T::MultiEffect | T::ShaderEffect | T::ShaderEffectSource => fx::item(i, cv, w, h, strength(i, cv, sc)), _ => {}
    }
}
pub fn picture_of(cv: &mut Canvas, s: &img::Shown, w: f32, h: f32, mode: i32, ha: i32, va: i32) {
    if !(w > 0.0 && h > 0.0) { return } let (iw, ih) = (s.w as f32, s.h as f32); let m = &cv.st.m; let dev = (m.sx * m.sx + m.ky * m.ky).sqrt(); let al = |room: f32, v: i32| match v { 1 | 32 => 0.0, 2 | 64 => room, _ => room / 2.0 };
    let (k, part, r) = match mode { 1 => { let k = (w / iw).min(h / ih); (k, [0.0, 0.0, iw, ih], [al(w - iw * k, ha), al(h - ih * k, va), iw * k, ih * k]) } 2 => { let k = (w / iw).max(h / ih); let (pw, ph) = (w / k, h / k); (k, [al(iw - pw, ha), al(ih - ph, va), pw, ph], [0.0, 0.0, w, h]) } 3 => (1.0, [0.0, 0.0, w, h], [0.0, 0.0, w, h]), 6 => { (1.0, [0.0, 0.0, iw, ih], [al(w - iw, ha), al(h - ih, va), iw, ih]) } _ => ((w / iw).max(h / ih), [0.0, 0.0, iw, ih], [0.0, 0.0, w, h]) };
    let (im, q, key) = s.at(k * dev); cv.solid = im.w * im.h > 20_000 && s.whole(); cv.img(&im, key ^ 0x5bd1_e995 << 20, r[0], r[1], r[2], r[3], part.map(|v| v * q), None, mode == 3)
}
fn field(i: Id, cv: &mut Canvas, w: f32, h: f32) {
    let a = A(); let l = input::edit_laid(i); memo::edited(i); let (pl, pr) = (num(i, a.pl) as f32, num(i, a.pr) as f32); let Nat::Edit(ed) = &ob(i).n else { return }; let (off, cur, mark) = (ed.off as f32, ed.cur, ed.mark); let room = w - pl - pr; let v = num(i, a.valign) as i32; let y = match v { 128 => (h - l.h) / 2.0, 64 => h - l.h, _ => 0.0 }; let al = num(i, a.halign) as i32; let free = (room - l.w).max(0.0); let x = pl - off + match al { 4 => free / 2.0, 2 => free, _ => 0.0 };
    let act = yes(i, a.activeFocus) && input::holder() == i; if act { memo::loose() } if cur != mark { let (p, q) = (input::x_of(&l, cur.min(mark)) as f32, input::x_of(&l, cur.max(mark)) as f32); cv.rect(x + p, y, q - p, l.h, [0.0; 4], col(peek(i, crate::js::at("selectionColor"))), None, 0.0, [0.0; 4]) }
    let c = col(peek(i, a.color)); if !l.empty { layout::with(|t| cv.text(&l, x, y, l.w, 1, c, t)) } if act && crate::blink_on() { let p = input::x_of(&l, cur) as f32; cv.rect((x + p).round(), y, 1.0, l.h, [0.0; 4], c, None, 0.0, [0.0; 4]) }
}
fn shape(i: Id, cv: &mut Canvas) { for p in ob(i).own.clone() { if !alive(p) || ob(p).ty != T::ShapePath { continue } let a = A(); let Some(path) = path(p) else { continue };
    let fc = col(peek(p, a.fcolor)); let g = peek(p, a.fgrad).o(); let rule = if num(p, a.frule) as i32 == 1 { FillRule::Winding } else { FillRule::EvenOdd }; if alive(g) { if let Some(pt) = gradient(g, &cv.st.m) { cv.path(&path, rule, pt) } } else if fc[3] > 0.002 { cv.path(&path, rule, Paint::Flat(fc)) }
    let (sw, sc) = (num(p, a.strokew) as f32, col(peek(p, a.stroke))); if sw > 0.0 && sc[3] > 0.002 { let c = num(p, a.cap) as i32; let j = num(p, a.join) as i32; let st = Stroke { width: sw, miter_limit: num(p, crate::js::at("miterLimit")).max(1.0) as f32, line_cap: match c { 0 => LineCap::Butt, 32 => LineCap::Round, _ => LineCap::Square }, line_join: match j { 0 => LineJoin::Miter, 128 => LineJoin::Round, _ => LineJoin::Bevel }, dash: None }; let m = &cv.st.m; let k = (m.sx * m.sx + m.ky * m.ky).sqrt().max(1.0); if let Some(o) = path.stroke(&st, k) { cv.path(&o, FillRule::Winding, Paint::Flat(sc)) } } } }
/// a gradient in the coordinates of an item, taken to those of the window
fn gradient(g: Id, m: &Transform) -> Option<Paint> { let a = A(); let n = |x| num(g, x) as f32; let st = stops(g); match ob(g).ty { T::RadialGradient => { let r = n(a.crad).max(0.001); let v = m.pre_translate(n(a.ccx), n(a.ccy)).pre_scale(r, r).invert()?; Some(Paint::Round(gfx::arr(&v), st)) } _ => { let (p, q) = (gfx::map(m, n(a.x1), n(a.y1)), gfx::map(m, n(a.x2), n(a.y2))); Some(Paint::Line([p.0, p.1, q.0, q.1], st)) } } }
fn path(p: Id) -> Option<tiny_skia::Path> {
    let a = A(); let n = |i: Id, x| num(i, x) as f32; let mut pb = PathBuilder::new(); let (mut x, mut y) = (n(p, a.startx), n(p, a.starty)); let els: Vec<Id> = ob(p).own.iter().copied().filter(|q| alive(*q) && is(ob(*q).ty, T::PathElement)).collect(); let mut begun = false; let first = |pb: &mut PathBuilder, begun: &mut bool, x: f32, y: f32| if !*begun { pb.move_to(x, y); *begun = true };
    for q in els { let to = |q: Id, x: f32, y: f32| (match peek(q, a.x) { V::U => match peek(q, crate::js::at("relativeX")) { V::U => x, v => x + v.num() as f32 }, v => v.num() as f32 }, match peek(q, a.y) { V::U => match peek(q, crate::js::at("relativeY")) { V::U => y, v => y + v.num() as f32 }, v => v.num() as f32 });
        match ob(q).ty {
            T::PathMove => { let e = to(q, x, y); pb.move_to(e.0, e.1); begun = true; (x, y) = e } T::PathLine => { first(&mut pb, &mut begun, x, y); let e = to(q, x, y); pb.line_to(e.0, e.1); (x, y) = e }
            T::PathQuad => { first(&mut pb, &mut begun, x, y); let e = to(q, x, y); pb.quad_to(n(q, a.qx), n(q, a.qy), e.0, e.1); (x, y) = e } T::PathCubic => { first(&mut pb, &mut begun, x, y); let e = to(q, x, y); pb.cubic_to(n(q, a.c1x), n(q, a.c1y), n(q, a.c2x), n(q, a.c2y), e.0, e.1); (x, y) = e }
            T::PathArc => { first(&mut pb, &mut begun, x, y); let e = to(q, x, y); ink::arc_to(&mut pb, x, y, n(q, a.radx), n(q, a.rady), n(q, crate::js::at("xAxisRotation")), yes(q, a.large), num(q, a.dir) as i32 == 0, e.0, e.1); (x, y) = e }
            T::PathAngleArc => { let (cx, cy, rx, ry, s, sw) = (n(q, a.ccx), n(q, a.ccy), n(q, a.radx), n(q, a.rady), n(q, a.sangle).to_radians(), n(q, a.swangle).clamp(-360.0, 360.0).to_radians()); let at = |t: f32| (cx + rx * t.cos(), cy + ry * t.sin()); let b = at(s); if yes(q, a.mts) || !begun { pb.move_to(b.0, b.1); begun = true } else { pb.line_to(b.0, b.1) } let c = (sw.abs() / std::f32::consts::FRAC_PI_2).ceil().max(1.0) as i32; let st = sw / c as f32; let k = 4.0 / 3.0 * (st / 4.0).tan(); let mut t = s; for _ in 0..c { let u = t + st; let (p0, p1) = (at(t), at(u)); pb.cubic_to(p0.0 - k * rx * t.sin(), p0.1 + k * ry * t.cos(), p1.0 + k * rx * u.sin(), p1.1 - k * ry * u.cos(), p1.0, p1.1); t = u } (x, y) = at(s + sw); if sw.abs() > std::f32::consts::TAU - 1e-4 { pb.close() } }
            T::PathPolyline => { if let V::J(j) = peek(q, a.path) { for k in 0..crate::js::len(j.0) { let o = crate::js::idx(j.0, k as u32); let g = |s| crate::js::from(crate::js::gets(o.0, s).0).num() as f32; let (u, v) = (g("x"), g("y")); if k == 0 { pb.move_to(u, v); begun = true } else { pb.line_to(u, v) } (x, y) = (u, v) } } }
            T::PathSvg => { if let Some(s) = ink::svg_path(&peek(q, a.path).s()) { pb.push_path(&s); begun = true } } _ => {}
        } } pb.finish()
}
#[allow(unused)] fn _e() { e(); }
