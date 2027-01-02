//! Where things are and how large: anchors, rows, columns, grids, and what an item is as large as when nobody says it.
use crate::{eng::{self, cell, explicit, get, num, ob, peek, read, yes}, js::{Id, V}, text::{Font, Laid, Want}, types::{self, is, Nat, A, T}};
use std::rc::Rc;

#[derive(Default)]
pub struct Pos { pub at: Vec<(Id, f64, f64)>, pub w: f64, pub h: f64, n: f64 }
pub fn native(n: &str) -> fn(Id) -> V {
    match n {
        "x" => |i| V::F(place(i, true)), "y" => |i| V::F(place(i, false)), "w" => |i| V::F(size(i, true)), "h" => |i| V::F(size(i, false)), "iw" => |i| V::F(implicit(i, true)), "ih" => |i| V::F(implicit(i, false)),
        "vis" => |i| V::B(yes(i, A().shown) && (is(ob(i).ty, T::Window) || { let p = ob(i).up; p == 0 || !types::visual(ob(p).ty) || is(ob(p).ty, T::Window) || yes(p, A().visible) })), "en" => |i| V::B(yes(i, A().able) && (is(ob(i).ty, T::Window) || { let p = ob(i).up; p == 0 || !types::visual(ob(p).ty) || is(ob(p).ty, T::Window) || yes(p, A().enabled) })),
        "parent" => |i| { if let Some(V::O(p)) = explicit(i, cell(i, A().parent).unwrap()) { return V::O(p) } let mut p = ob(i).up; while p != 0 && !types::visual(ob(p).ty) { p = ob(p).up } if p == 0 { V::N } else { V::O(p) } }, "self" => V::O, "content" => |i| V::O(crate::view::content(i)),
        "children" => |i| { let c = types::content(i); num(c, A().kids); V::J(crate::js::Jv(crate::js::array(ob(c).kids.iter().map(|k| eng::wrap(*k)).collect()))) },
        "own" => |i| V::J(crate::js::Jv(crate::js::array(ob(i).own.iter().filter(|k| eng::alive(**k) && ob(**k).ty != T::Data).map(|k| eng::wrap(*k)).collect()))),
        "vkids" => |i| { let c = types::content(i); num(c, A().kids); V::J(crate::js::Jv(crate::js::array(ob(c).kids.clone().iter().filter(|k| get(**k, A().visible).b()).map(|k| eng::wrap(*k)).collect()))) },
        "base" => |i| if is(ob(i).ty, T::Text) { let l = laid(i); let (_, t, _, _) = pads(i); V::F(t + valign(i, &l) + l.asc as f64) } else { V::F(explicit(i, cell(i, A().base).unwrap()).map(|v| v.num()).unwrap_or(0.0)) },
        "crw" => |i| { num(i, A().kids); V::F(ob(i).kids.clone().iter().filter(|k| yes(**k, A().visible)).map(|k| num(*k, A().x) + num(*k, A().width)).fold(0.0, f64::max)) }, "crh" => |i| { num(i, A().kids); V::F(ob(i).kids.clone().iter().filter(|k| yes(**k, A().visible)).map(|k| num(*k, A().y) + num(*k, A().height)).fold(0.0, f64::max)) },
        "len" => |i| V::F(peek(i, A().text).s().encode_utf16().count() as f64),
        "acc" => |i| { let v = peek(i, crate::js::at("validator")).o(); let s = peek(i, A().text).s(); V::B(if !eng::alive(v) { true } else if ob(v).ty == T::IntValidator { s.trim().parse::<f64>().is_ok_and(|n| n >= num(v, crate::js::at("bottom")) && n <= num(v, crate::js::at("top"))) } else if let V::J(r) = peek(v, crate::js::at("regularExpression")) { let t = crate::js::Jv(crate::js::text(&s)); crate::js::eval("(function(r, t) { const m = new RegExp('^(?:' + r.source + ')$', r.flags.replace('g', '')); return m.test(t) })", "").and_then(|f| crate::js::call(f.0, crate::js::UNDEF, &[r.0, t.0])).map(|v| crate::js::from(v.0).b()).unwrap_or(true) } else { true }) },
        "bold" => |i| V::B(explicit(i, cell(i, A().bold).unwrap()).map(|v| v.b()).unwrap_or(false)),
        "laid" => |i| { let l = work_out(i); let old = if let Nat::Laid(o) = &ob(i).n { o.key } else { 0 }; let k = l.key; if old != k { ob(i).n = Nat::Laid(l) } V::F(k as f64) },
        "cw" => |i| V::F(laid(i).w as f64), "ch" => |i| V::F(laid(i).h as f64), "lines" => |i| V::F(laid(i).lines.len() as f64), "cut" => |i| V::B(laid(i).cut), "icw" => |i| V::F(crate::input::edit_size(i).0), "ich" => |i| V::F(crate::input::edit_size(i).1),
        "layout" => arrange, "view" => crate::view::see, "img" => crate::img::state, "istat" => |i| { num(i, A().img); V::F(crate::img::status(i)) }, "pw" => |i| V::F(crate::img::painted(i).0), "ph" => |i| V::F(crate::img::painted(i).1),
        "axb" => |i| V::B(num(i, A().cx) <= crate::view::lim(i, false).0), "ayb" => |i| V::B(num(i, A().cy) <= crate::view::lim(i, true).0), "axe" => |i| V::B(num(i, A().cx) >= crate::view::lim(i, false).1), "aye" => |i| V::B(num(i, A().cy) >= crate::view::lim(i, true).1),
        "vrect" => |i| crate::media::rect(i), "tmw" => |i| V::F(metric(i, &peek(i, A().text).s())), "tbx" => |i| V::F(ink(i)[0]), "tby" => |i| V::F(ink(i)[1]), "tbw" => |i| V::F(ink(i)[2]), "tbh" => |i| V::F(ink(i)[3]), "tmh" => |i| V::F(with(|t| t.metrics(&font(i))).2 as f64), "fmh" => |i| V::F(with(|t| { let m = t.metrics(&font(i)); (m.0 + m.1) as f64 })), "fma" => |i| V::F(with(|t| t.metrics(&font(i))).0 as f64), "fmd" => |i| V::F(with(|t| t.metrics(&font(i))).1 as f64),
        _ => panic!("native {n}"),
    }
}
thread_local! { static TEXT: std::cell::RefCell<crate::text::Text> = std::cell::RefCell::new(crate::text::Text::new()); }
pub fn with<R>(f: impl FnOnce(&mut crate::text::Text) -> R) -> R { TEXT.with(|t| f(&mut t.borrow_mut())) }
pub fn metric(i: Id, s: &str) -> f64 { let f = font(i); with(|t| t.lay(s, &f, &Want { wide: f32::MAX, wrap: 0, elide: 3, max: 1, format: 0, lh: 1.0, tall: f32::MAX })).nat as f64 }

/// what the letters really cover, seen from the start of their line (x, y, width, height)
fn ink(i: Id) -> [f64; 4] { let f = font(i); let s = peek(i, A().text).s(); with(|t| { let l = t.lay(&s, &f, &Want { wide: f32::MAX, wrap: 0, elide: 3, max: 1, format: 0, lh: 1.0, tall: f32::MAX }); match t.path(&l, l.w, 1) { Some(p) => { let b = p.bounds(); let (x, y) = (b.left().floor(), (b.top() - l.asc).floor()); [x as f64, y as f64, (b.right().ceil() - x) as f64, ((b.bottom() - l.asc).ceil() - y) as f64] } None => [0.0; 4] } }) }
/// Qt's middle of an item: whole pixels
fn mid(v: f64) -> f64 { let i = v as i64; ((i + (i & 1)) / 2) as f64 }
fn margin(i: Id, a: crate::js::Atom) -> f64 { match peek(i, a) { V::U => num(i, A().margins), v => v.num() } }
fn anchored(i: Id) -> bool { ob(i).anch }
/// an edge of another item, seen from the parent of `i`
fn edge(i: Id, t: Id, e: u8) -> f64 {
    if !eng::alive(t) { return 0.0 } let up = ob(i).up; let own = t == up; let v = e > 3; let o = if own { 0.0 } else { num(t, if v { A().y } else { A().x }) };
    match e { 1 | 4 => o, 3 => o + num(t, A().width), 6 => o + num(t, A().height), 2 => o + mid(num(t, A().width)), 5 => o + mid(num(t, A().height)), _ => o + num(t, A().base) }
}
fn line(i: Id, a: crate::js::Atom) -> Option<f64> { if let V::A(t, e) = peek(i, a) { Some(edge(i, t, e)) } else { None } }
fn place(i: Id, x: bool) -> f64 {
    let a = A(); let up = ob(i).up;
    if anchored(i) {
        if let V::O(t) = peek(i, a.fill) { if eng::alive(t) { return edge(i, t, if x { 1 } else { 4 }) + margin(i, if x { a.mleft } else { a.mtop }) } }
        if let V::O(t) = peek(i, a.centerIn) { if eng::alive(t) { return edge(i, t, if x { 2 } else { 5 }) - mid(num(i, if x { a.width } else { a.height })) + num(i, if x { a.ohc } else { a.ovc }) } }
        if x { if let Some(v) = line(i, a.aleft) { return v + margin(i, a.mleft) } if let Some(v) = line(i, a.aright) { return v - num(i, a.width) - margin(i, a.mright) } if let Some(v) = line(i, a.ahc) { return v - mid(num(i, a.width)) + num(i, a.ohc) } }
        else { if let Some(v) = line(i, a.atop) { return v + margin(i, a.mtop) } if let Some(v) = line(i, a.abottom) { return v - num(i, a.height) - margin(i, a.mbottom) } if let Some(v) = line(i, a.avc) { return v - mid(num(i, a.height)) + num(i, a.ovc) } if let Some(v) = line(i, a.abase) { return v - num(i, a.base) + num(i, a.obase) } }
    }
    if up != 0 { let t = ob(up).ty; if is(t, T::Row) && (t == T::Flow || t == T::Grid || x == (t != T::Column)) { num(up, a.layout); if let Nat::Pos(p) = &ob(up).n { if let Some(p) = p.at.iter().find(|p| p.0 == i) { return if x { p.1 } else { p.2 } } } }
        else if t == T::Flickable && ob(up).kids.first() == Some(&i) || is(t, T::ListView) && ob(up).kids.first() == Some(&i) { return -num(up, if x { a.cx } else { a.cy }) } }
    let v = explicit(i, cell(i, if x { a.x } else { a.y }).unwrap()).map(|v| v.num()).unwrap_or(0.0);
    // (across its direction a row only adds its padding)
    if up != 0 && matches!(ob(up).ty, T::Row | T::Column) { v + match peek(up, if x { a.pl } else { a.pt }) { V::U => num(up, a.padding), p => p.num() } } else { v }
}
fn size(i: Id, w: bool) -> f64 {
    let a = A(); let up = ob(i).up;
    if anchored(i) {
        if let V::O(t) = peek(i, a.fill) { if eng::alive(t) { return num(t, if w { a.width } else { a.height }) - margin(i, if w { a.mleft } else { a.mtop }) - margin(i, if w { a.mright } else { a.mbottom }) } }
        if w { if let (Some(l), Some(r)) = (line(i, a.aleft), line(i, a.aright)) { return r - l - margin(i, a.mleft) - margin(i, a.mright) } } else if let (Some(l), Some(r)) = (line(i, a.atop), line(i, a.abottom)) { return r - l - margin(i, a.mtop) - margin(i, a.mbottom) }
    }
    let c = cell(i, if w { a.width } else { a.height }).unwrap();
    if up != 0 { let t = ob(up).ty; if t == T::Loader && peek(up, a.item).o() == i && sized(up, w) { return num(up, if w { a.width } else { a.height }) }
        if is(t, T::Flickable) && ob(up).kids.first() == Some(&i) { let v = num(up, if w { a.cw } else { a.ch }); return if v < 0.0 { num(up, if w { a.width } else { a.height }) } else { v } } }
    if let Some(v) = explicit(i, c) { return v.num() } num(i, if w { a.implicitWidth } else { a.implicitHeight })
}
/// has somebody said how wide it is
pub fn sized(i: Id, w: bool) -> bool { let a = A(); if anchored(i) { if matches!(peek(i, a.fill), V::O(_)) { return true } if w && line(i, a.aleft).is_some() && line(i, a.aright).is_some() || !w && line(i, a.atop).is_some() && line(i, a.abottom).is_some() { return true } } let c = cell(i, if w { a.width } else { a.height }).unwrap(); let up = ob(i).up; if up != 0 && ob(up).ty == T::Loader && peek(up, a.item).o() == i && sized(up, w) { return true } eng::pr(i, c).x.as_ref().is_some_and(|x| x.bind.is_some() || x.base.is_some()) }
fn implicit(i: Id, w: bool) -> f64 {
    let a = A(); if let Some(v) = explicit(i, cell(i, if w { a.implicitWidth } else { a.implicitHeight }).unwrap()) { return v.num() } let t = ob(i).ty;
    if is(t, T::Text) { let (l, tp, r, b) = pads(i); return if w { let s = peek(i, a.text).s(); if s.is_empty() { l + r } else { natural(i) + l + r } } else { laid(i).h as f64 + tp + b } }
    if is(t, T::Row) { num(i, a.layout); if let Nat::Pos(p) = &ob(i).n { return if w { p.w } else { p.h } } return 0.0 }
    if t == T::Loader { let o = peek(i, a.item).o(); return if eng::alive(o) { if sized(i, w) { num(o, if w { a.implicitWidth } else { a.implicitHeight }) } else { num(o, if w { a.width } else { a.height }) } } else { 0.0 } }
    if t == T::IconImage { return num(i, crate::js::at("implicitSize")) } if is(t, T::Image) { num(i, a.img); let s = crate::img::size(i); return if w { s.0 } else { s.1 } }
    if t == T::VideoOutput { let s = crate::media::natural(i); return if w { s.0 } else { s.1 } } if t == T::TextInput { let s = crate::input::edit_size(i); return if w { s.0 + num(i, a.pl) + num(i, a.pr) } else { s.1 + num(i, a.pt) + num(i, a.pb) } } 0.0
}
fn arrange(i: Id) -> V {
    let a = A(); num(i, a.kids); let t = ob(i).ty; let pad = |x| match peek(i, x) { V::U => num(i, a.padding), v => v.num() }; let (l, r, tp, b) = (pad(a.pl), pad(a.pr), pad(a.pt), pad(a.pb)); let sp = num(i, a.spacing); let mut at: Vec<(Id, f64, f64)> = vec![]; let (mut w, mut h) = (0.0f64, 0.0f64);
    let mut kids: Vec<(Id, f64, f64)> = vec![]; for k in ob(i).kids.clone() { if ob(k).ty == T::Repeater { continue } if !get(k, a.shown).b() { continue } let (kw, kh) = (num(k, a.width), num(k, a.height)); if kw == 0.0 || kh == 0.0 || kw.is_nan() || kh.is_nan() { continue } kids.push((k, kw, kh)) }
    match t {
        T::Row => { let mut x = l; for (k, kw, kh) in &kids { at.push((*k, x, tp)); x += kw + sp; h = h.max(*kh) } w = if kids.is_empty() { l } else { x - sp } + r; h += tp + b }
        T::Column => { let mut y = tp; for (k, kw, kh) in &kids { at.push((*k, l, y)); y += kh + sp; w = w.max(*kw) } h = if kids.is_empty() { tp } else { y - sp } + b; w += l + r }
        T::Flow => { let room = if sized(i, true) { num(i, a.width) - r } else { f64::MAX }; let (mut x, mut y, mut row) = (l, tp, 0.0f64); for (k, kw, kh) in &kids { if x > l && x + kw > room + 1e-6 { x = l; y += row + sp; row = 0.0 } at.push((*k, x, y)); w = w.max(x + kw); x += kw + sp; row = row.max(*kh); h = y + row } if kids.is_empty() { w = l; h = tp } w += r; h += b }
        _ => { let cols = num(i, a.columns); let rowsp = match peek(i, a.rspace) { V::U => sp, v => v.num() }; let colsp = match peek(i, a.cspace) { V::U => sp, v => v.num() }; let n = if cols > 0.0 { cols as usize } else { let rows = peek(i, crate::js::at("rows")).num(); if rows > 0.0 { kids.len().div_ceil(rows as usize) } else { 4 } }.max(1);
            let (va, ha) = (num(i, a.vitem) as i32, num(i, a.hitem) as i32); let nr = kids.len().div_ceil(n); let mut cw = vec![0.0f64; n]; let mut rh = vec![0.0f64; nr]; for (q, (_, kw, kh)) in kids.iter().enumerate() { cw[q % n] = cw[q % n].max(*kw); rh[q / n] = rh[q / n].max(*kh) }
            let mut y = tp; for (ri, q) in kids.chunks(n).enumerate() { let mut x = l; for (ci, (k, kw, kh)) in q.iter().enumerate() { at.push((*k, x + match ha { 4 => (cw[ci] - kw) / 2.0, 2 => cw[ci] - kw, _ => 0.0 }, y + match va { 128 => (rh[ri] - kh) / 2.0, 64 => rh[ri] - kh, _ => 0.0 })); x += cw[ci] + colsp } y += rh[ri] + rowsp }
            /* (like Qt: a row that is not full counts one more column, and the room before it) */ let used = if kids.is_empty() { 0 } else { (kids.len() + 1).min(n) }; w = l + r + cw[..used].iter().sum::<f64>() + colsp * used.saturating_sub(1) as f64; h = tp + b + rh.iter().sum::<f64>() + rowsp * nr.saturating_sub(1) as f64 }
    }
    // Qt.RightToLeft: the first one is at the right end
    if t != T::Column && num(i, crate::js::at("layoutDirection")) as i32 == 1 { let all = if sized(i, true) { num(i, a.width) } else { w }; for p in &mut at { if let Some((_, kw, _)) = kids.iter().find(|k| k.0 == p.0) { p.1 = all - p.1 - kw } } }
    crate::anim::glide(i, &at); let Nat::Pos(p) = &mut ob(i).n else { return V::F(0.0) }; if p.at != at || p.w != w || p.h != h { p.at = at; p.w = w; p.h = h; p.n += 1.0 } V::F(p.n)
}

// ---------- text ----------
pub fn font(i: Id) -> Font {
    let a = A(); let mut o = i; if matches!(ob(i).ty, T::FontMetrics | T::TextMetrics) || ob(i).find(a.font).is_some() { if let V::J(j) = peek(i, a.font) { let p = unsafe { crate::js::opaque(j.0, crate::js::GROUP) } as usize; let g = (p >> 32) as Id; if eng::alive(g) { o = g } else if ob(i).find(a.family).is_none() { let g = |k: &str| crate::js::from(crate::js::gets(j.0, k).0); let wt = g("weight"); return Font { fam: g("family").s(), px: { let p = g("pixelSize").num(); if p > 0.0 { p as f32 } else { 13.0 } }, wt: if matches!(wt, V::U) { if g("bold").b() { 700 } else { 400 } } else { wt.num() as u16 }, letter: g("letterSpacing").num() as f32, tnum: false, rond: 0.0, wdth: 0.0, caps: 0, italic: false } } } }
    let (rond, wdth) = match peek(o, a.axes) { V::J(j) => { let g = |k| { let v = crate::js::from(crate::js::gets(j.0, k).0); if matches!(v, V::U) { 0.0 } else { v.num() as f32 } }; (g("ROND"), g("wdth")) } _ => (0.0, 0.0) }; let tnum = match peek(o, a.features) { V::J(j) => crate::js::from(crate::js::gets(j.0, "tnum").0).num() > 0.0, _ => false };
    let wt = if yes(o, a.bold) { 700 } else { num(o, a.weight) as u16 }; Font { fam: peek(o, a.family).s(), px: num(o, a.px).max(1.0) as f32, wt, letter: num(o, a.letter) as f32, tnum, rond, wdth, caps: num(o, a.caps) as u8, italic: yes(o, a.italic) }
}
pub fn pads(i: Id) -> (f64, f64, f64, f64) { let a = A(); let o = ob(i); if o.find(a.pt).is_none() && o.find(a.pl).is_none() && o.find(a.pr).is_none() && o.find(a.pb).is_none() && o.find(a.padding).is_none() { return (0.0, 0.0, 0.0, 0.0) } let p = num(i, a.padding); let g = |x| if ob(i).find(x).is_some() { num(i, x) } else { p }; (g(a.pl), g(a.pt), g(a.pr), g(a.pb)) }
fn plain(i: Id) -> Want { Want { wide: f32::MAX, wrap: 0, elide: 3, max: usize::MAX, format: if ob(i).ty == T::TextEdit { 0 } else { num(i, A().format) as u8 }, lh: 1.0, tall: f32::MAX } }
/// as wide as it would be on lines of its own
fn natural(i: Id) -> f64 { let f = font(i); let s = peek(i, A().text).s(); with(|t| t.lay(&s, &f, &plain(i))).nat as f64 }
fn work_out(i: Id) -> Rc<Laid> {
    let a = A(); let f = font(i); let s = peek(i, a.text).s(); let mut w = plain(i); w.lh = num(i, a.lineh) as f32; w.max = num(i, a.maxlines).max(1.0) as usize; w.wrap = num(i, a.wrap) as u8; w.elide = num(i, a.elide) as u8;
    if (w.wrap != 0 || w.elide != 3) && sized(i, true) { let (l, _, r, _) = pads(i); w.wide = (num(i, a.width) - l - r).max(0.0) as f32; if w.wrap != 0 && w.elide != 3 && sized(i, false) { let (_, t, _, b) = pads(i); w.tall = (num(i, a.height) - t - b) as f32 } } else { w.wrap = 0; w.elide = 3 }
    with(|t| t.lay(&s, &f, &w))
}
pub fn laid(i: Id) -> Rc<Laid> { read(i, cell(i, A().laid).unwrap()); if let Nat::Laid(l) = &ob(i).n { l.clone() } else { with(|t| t.lay("", &font(i), &Want { wide: f32::MAX, wrap: 0, elide: 3, max: 1, format: 0, lh: 1.0, tall: f32::MAX })) } }
/// how far down the lines begin
pub fn valign(i: Id, l: &Laid) -> f64 { let v = num(i, A().valign) as i32; if v == 32 { return 0.0 } let (_, t, _, b) = pads(i); let room = num(i, A().height) - t - b - l.h as f64; if v == 128 { room / 2.0 } else { room } }
#[allow(unused)] fn _k(i: Id) -> V { get(i, 0) }
