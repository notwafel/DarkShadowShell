//! Reads QML files: a tree of objects, each with its properties, bindings, functions and children. The JavaScript in it is kept as text
//! and handed to QuickJS when it is needed for the first time.
use std::{cell::Cell, rc::Rc};

pub struct Js { pub src: String, pub stmt: bool, pub func: bool, pub line: u32, pub file: Rc<str>, pub made: Cell<Option<rquickjs_sys::JSValue>> }
pub enum Lit { Num(f64), Str(String), Bool(bool) }
pub enum Val { Js(Rc<Js>), Lit(Lit), Obj(Rc<Def>), List(Vec<Rc<Def>>) }
pub struct Decl { pub name: String, pub ty: String, pub readonly: bool, pub default: bool, pub required: bool, pub list: bool, pub init: Option<Val> }
#[derive(Default)]
pub struct Def { pub ty: String, pub id: String, pub decls: Vec<Decl>, pub binds: Vec<(String, Val)>, pub sigs: Vec<(String, Vec<String>)>, pub funcs: Vec<(String, Rc<Js>)>, pub on: Vec<(String, Rc<Def>)>, pub kids: Vec<Rc<Def>>, pub line: u32 }
pub struct File { pub path: Rc<str>, pub dir: String, pub root: Rc<Def>, pub parts: Vec<(String, Rc<Def>)>, pub js: Vec<(String, String)> }

struct P<'a> { s: &'a [u8], i: usize, line: u32, file: Rc<str>, parts: Vec<(String, Rc<Def>)> }
type R<T> = Result<T, String>;
fn word(c: u8) -> bool { c.is_ascii_alphanumeric() || c == b'_' || c == b'$' || c >= 128 }

pub fn parse(path: &str, text: &str) -> R<File> {
    let file: Rc<str> = path.into(); let mut p = P { s: text.as_bytes(), i: 0, line: 1, file: file.clone(), parts: vec![] }; let mut js = vec![];
    loop {
        p.ws(); let at = p.i;
        if p.eat("pragma") { p.rest_of_line(); continue }
        if p.eat("import") { let l = p.rest_of_line(); let l = l.trim().trim_end_matches(';'); if let Some(r) = l.strip_prefix('"') { let (f, r) = r.split_once('"').unwrap_or((r, "")); if let Some(n) = r.trim().strip_prefix("as ") { js.push((n.trim().to_string(), f.to_string())) } } continue }
        p.i = at; break
    }
    let ty = p.path()?; p.ws(); let root = p.object(ty)?; let dir = path.rsplit_once('/').map(|x| x.0.to_string()).unwrap_or_default();
    Ok(File { path: file, dir, root: Rc::new(root), parts: p.parts, js })
}
/// the names a .js library gives out
pub fn js_names(t: &str) -> Vec<String> { let mut v = vec![]; let mut depth = 0i32; for l in t.lines() { if depth == 0 || !l.starts_with([' ', '\t']) { let l = l.trim_start(); for k in ["function ", "var ", "const ", "let "] { if let Some(r) = l.strip_prefix(k) { let n: String = r.chars().take_while(|c| c.is_alphanumeric() || *c == '_' || *c == '$').collect(); if !n.is_empty() && !v.contains(&n) { v.push(n) } } } } let code = l.split("//").next().unwrap_or(""); depth += code.matches(['{', '(', '[']).count() as i32 - code.matches(['}', ')', ']']).count() as i32; } v }

impl P<'_> {
    fn peek(&self) -> u8 { *self.s.get(self.i).unwrap_or(&0) }
    fn err<T>(&self, m: &str) -> R<T> { Err(format!("{}:{}: {m} near {:?}", self.file, self.line, String::from_utf8_lossy(&self.s[self.i..(self.i + 40).min(self.s.len())]))) }
    fn rest_of_line(&mut self) -> String { let a = self.i; while self.i < self.s.len() && self.s[self.i] != b'\n' { self.i += 1 } String::from_utf8_lossy(&self.s[a..self.i]).into_owned() }
    /// spaces and comments; true when a line ended in them
    fn ws(&mut self) -> bool {
        let l = self.line;
        while self.i < self.s.len() { match self.s[self.i] { b'\n' => { self.line += 1; self.i += 1 } b' ' | b'\t' | b'\r' => self.i += 1, b'/' if self.s.get(self.i + 1) == Some(&b'/') => while self.i < self.s.len() && self.s[self.i] != b'\n' { self.i += 1 }, b'/' if self.s.get(self.i + 1) == Some(&b'*') => { self.i += 2; while self.i + 1 < self.s.len() && !(self.s[self.i] == b'*' && self.s[self.i + 1] == b'/') { if self.s[self.i] == b'\n' { self.line += 1 } self.i += 1 } self.i += 2 } _ => break } }
        self.line != l
    }
    fn eat(&mut self, w: &str) -> bool { if self.s[self.i.min(self.s.len())..].starts_with(w.as_bytes()) && !(word(w.as_bytes()[w.len() - 1]) && self.s.get(self.i + w.len()).is_some_and(|c| word(*c))) { self.i += w.len(); true } else { false } }
    fn name(&mut self) -> String { let a = self.i; while self.i < self.s.len() && word(self.s[self.i]) { self.i += 1 } String::from_utf8_lossy(&self.s[a..self.i]).into_owned() }
    fn path(&mut self) -> R<String> { let mut n = self.name(); if n.is_empty() { return self.err("a name is missing") } while self.peek() == b'.' { self.i += 1; n.push('.'); n += &self.name() } Ok(n) }

    fn object(&mut self, ty: String) -> R<Def> {
        let mut d = Def { ty, line: self.line, ..Default::default() }; if self.peek() != b'{' { return self.err("{ is missing") } self.i += 1;
        loop {
            self.ws(); match self.peek() { b'}' => { self.i += 1; return Ok(d) } b';' | b',' => { self.i += 1; continue } 0 => return self.err("the file ends in the middle of an object"), _ => {} }
            let start = self.i; let line = self.line;
            if self.eat("function") { self.ws(); let n = self.name(); let js = self.function(start, line)?; d.funcs.push((n, js)); continue }
            if self.eat("signal") { self.ws(); let n = self.name(); let mut ps = vec![]; self.space(); if self.peek() == b'(' { let a = self.i + 1; while self.peek() != b')' { self.i += 1 } for p in String::from_utf8_lossy(&self.s[a..self.i]).split(',') { let p = p.split(':').next().unwrap().trim(); if let Some(x) = p.split_whitespace().last() { ps.push(x.to_string()) } } self.i += 1 } d.sigs.push((n, ps)); continue }
            if self.eat("component") { self.ws(); if self.peek() != b':' && word(self.peek()) { let n = self.name(); self.ws(); if self.peek() == b':' { self.i += 1; self.ws(); let t = self.path()?; self.ws(); let o = self.object(t)?; self.parts.push((n, Rc::new(o))); continue } } self.i = start; self.line = line }
            // property declarations
            let (mut ro, mut df, mut rq) = (false, false, false); let mut any = true; while any { any = false; let a = self.i; if self.eat("readonly") { ro = true; any = true } else if self.eat("default") { df = true; any = true } else if self.eat("required") { rq = true; any = true } if any { self.ws(); if self.peek() == b':' { self.i = a; any = false; ro = false; df = false; rq = false } } }
            let back = self.i;
            if self.eat("property") { self.ws(); if self.peek() != b':' && self.peek() != b'.' {
                let mut ty = self.path()?; let mut list = false; if self.peek() == b'<' { self.i += 1; ty = self.path()?; self.i += 1; list = true } self.ws(); let name = self.name(); let at = (self.i, self.line); let nl = self.ws(); let init = if self.peek() == b':' { self.i += 1; Some(self.value(&name)?) } else { if nl { self.i = at.0; self.line = at.1 } None }; d.decls.push(Decl { name, ty, readonly: ro, default: df, required: rq, list, init }); continue } self.i = back }
            if rq { let n = self.name(); d.decls.push(Decl { name: n, ty: String::new(), readonly: false, default: false, required: true, list: false, init: None }); continue }
            if !word(self.peek()) { return self.err("not expected here") }
            let n = self.path()?; self.ws();
            match self.peek() {
                b'{' => { let o = Rc::new(self.object(n)?); d.kids.push(o) }
                b':' => { self.i += 1; if n == "id" { self.ws(); d.id = self.name() } else { let v = self.value(&n)?; d.binds.push((n, v)) } }
                _ if self.eat("on") => { self.ws(); let p = self.path()?; self.ws(); let o = Rc::new(self.object(n)?); d.on.push((p, o)) }
                _ => return self.err(&format!("after {n}")),
            }
        }
    }
    fn space(&mut self) { while matches!(self.peek(), b' ' | b'\t') { self.i += 1 } }
    fn function(&mut self, start: usize, line: u32) -> R<Rc<Js>> { while self.peek() != b'(' { self.i += 1 } self.bracket()?; self.ws(); if self.peek() == b':' { self.i += 1; self.ws(); let _ = self.path()?; self.ws(); } self.bracket()?; Ok(self.js(start, self.i, line, false, true)) }
    fn js(&self, a: usize, b: usize, line: u32, stmt: bool, func: bool) -> Rc<Js> { Rc::new(Js { src: String::from_utf8_lossy(&self.s[a..b]).trim().to_string(), stmt, func, line, file: self.file.clone(), made: Cell::new(None) }) }

    fn value(&mut self, prop: &str) -> R<Val> {
        self.ws(); let (a, line) = (self.i, self.line); let c = self.peek();
        if c.is_ascii_uppercase() { let t = self.path()?; self.ws(); if self.peek() == b'{' { return Ok(Val::Obj(Rc::new(self.object(t)?))) } self.i = a; self.line = line }
        if c == b'[' { self.i += 1; self.ws(); let mut l = vec![]; let mut ok = true; loop { self.ws(); if self.peek() == b']' { self.i += 1; break } if self.peek() == b',' { self.i += 1; continue } if !self.peek().is_ascii_uppercase() { ok = false; break } let t = self.path()?; self.ws(); if self.peek() != b'{' { ok = false; break } l.push(Rc::new(self.object(t)?)) } if ok && (!l.is_empty() || prop == "transform" || prop == "stops") { return Ok(Val::List(l)) } self.i = a; self.line = line }
        if c == b'{' { self.bracket()?; return Ok(Val::Js(self.js(a, self.i, line, true, false))) }
        let (end, stmt) = self.expression()?; let t = String::from_utf8_lossy(&self.s[a..end]).trim().to_string();
        if !stmt { match t.as_str() { "true" => return Ok(Val::Lit(Lit::Bool(true))), "false" => return Ok(Val::Lit(Lit::Bool(false))), _ => {} } if let Ok(n) = t.parse::<f64>() { if !t.starts_with('+') && !t.contains("inf") && !t.contains("nan") { return Ok(Val::Lit(Lit::Num(n))) } }
            let b = t.as_bytes(); if b.len() > 1 && b[0] == b'"' && b[b.len() - 1] == b'"' && !t[1..t.len() - 1].contains(['"', '\\', '\n']) { return Ok(Val::Lit(Lit::Str(t[1..t.len() - 1].to_string()))) } }
        let func = t.starts_with("function") && !t.trim_end().ends_with(')') || arrow(&t); let mut j = self.js(a, end, line, stmt, func); if func && t.starts_with("function") { Rc::get_mut(&mut j).unwrap().src = t } Ok(Val::Js(j))
    }
    /// where a JavaScript expression (or a statement without braces) ends
    fn expression(&mut self) -> R<(usize, bool)> {
        let w = { let i = self.i; let n = self.name(); self.i = i; n }; let stmt = matches!(w.as_str(), "if" | "for" | "while" | "do" | "switch" | "try" | "var" | "let" | "const" | "return" | "throw"); let mut end = self.i; let mut last: &[u8] = b"("; let mut head = false;
        loop {
            let nl = self.ws(); let c = self.peek();
            if nl && end > 0 { let op = last.len() == 1 && b"+-*/%&|^<>=,?:!~([{.".contains(&last[0]) || matches!(last, b"typeof" | b"new" | b"in" | b"of" | b"else" | b"case" | b"return" | b"instanceof") || (stmt && last == b")c"); let go = b".?:+-*/%&|^<>=,)]".contains(&c) || self.s[self.i..].starts_with(b"instanceof ") || (stmt && self.s[self.i..].starts_with(b"else")) || (last == b"}" && (self.s[self.i..].starts_with(b"catch") || self.s[self.i..].starts_with(b"finally"))); if !op && !go { return Ok((end, stmt)) } }
            // (something whole, and a name right behind it: that is the next property on the same line, "a: function() { } onB: ...")
            if !stmt && word(c) && matches!(last, b"}" | b")" | b"]" | b"\"") && ![&b"in"[..], b"instanceof", b"of"].iter().any(|k| self.s[self.i..].starts_with(k) && !word(*self.s.get(self.i + k.len()).unwrap_or(&b' '))) { return Ok((end, stmt)) }
            match c {
                0 | b'}' => return Ok((end, stmt)),
                b';' => { let e = self.i; self.i += 1; let (i, l) = (self.i, self.line); self.ws(); if stmt && self.s[self.i..].starts_with(b"else") { last = b"("; end = self.i; continue } self.i = i; self.line = l; return Ok((e, stmt)) }
                b'(' | b'[' | b'{' => { let head = head; self.bracket()?; last = match c { b'(' => if head { b")c" } else { b")" }, b'[' => b"]", _ => b"}" } }
                b'"' | b'\'' | b'`' => { self.string()?; last = b"\"" }
                b'/' if self.regex_here(last) => { self.regex()?; last = b"\"" }
                _ if word(c) => { let a = self.i; self.name(); last = &self.s[a..self.i]; head = matches!(last, b"if" | b"for" | b"while" | b"switch" | b"with" | b"catch"); if last.len() == 1 && !word(last[0]) { last = b"a" } }
                b')' | b']' => return self.err("a bracket too many"),
                _ => { if self.s[self.i..].starts_with(b"=>") { self.i += 2; last = b"=" } else if self.s[self.i..].starts_with(b"++") || self.s[self.i..].starts_with(b"--") { self.i += 2; last = b"x" } else { last = &self.s[self.i..self.i + 1]; self.i += 1 } }
            }
            end = self.i; if !word(c) { head = false }
        }
    }
    fn regex_here(&self, last: &[u8]) -> bool { last.len() == 1 && b"(,=:[!&|?{};+-*%<>~^".contains(&last[0]) || last == b"return" || last == b"typeof" || last == b")c" }
    fn regex(&mut self) -> R<()> { self.i += 1; let mut set = false; while self.i < self.s.len() { match self.s[self.i] { b'\\' => self.i += 1, b'[' => set = true, b']' => set = false, b'/' if !set => { self.i += 1; while word(self.peek()) { self.i += 1 } return Ok(()) } b'\n' => return self.err("a pattern without an end"), _ => {} } self.i += 1 } self.err("a pattern without an end") }
    fn string(&mut self) -> R<()> { let q = self.peek(); self.i += 1; while self.i < self.s.len() { let c = self.s[self.i]; if c == b'\\' { self.i += 2; continue } if c == b'\n' { self.line += 1 } if c == q { self.i += 1; return Ok(()) } if q == b'`' && c == b'$' && self.s.get(self.i + 1) == Some(&b'{') { self.i += 1; self.bracket()?; continue } self.i += 1 } self.err("text without an end") }
    /// from an opening bracket to behind the closing one
    fn bracket(&mut self) -> R<()> {
        let mut depth = 0i32; let mut last: Vec<u8> = b"(".to_vec();
        loop {
            self.ws(); let c = self.peek();
            match c { 0 => return self.err("a bracket is not closed"), b'(' | b'[' | b'{' => { depth += 1; self.i += 1; last = vec![c] } b')' | b']' | b'}' => { depth -= 1; self.i += 1; last = if c == b'}' { b"}".to_vec() } else { b")".to_vec() }; if depth == 0 { return Ok(()) } }
                b'"' | b'\'' | b'`' => { self.string()?; last = b"\"".to_vec() } b'/' if self.regex_here(&last) => { self.regex()?; last = b"\"".to_vec() } _ if word(c) => { let n = self.name(); last = if n.len() == 1 { b"aa".to_vec() } else { n.into_bytes() } } _ => { last = vec![c]; self.i += 1 } }
        }
    }
}
fn arrow(t: &str) -> bool { let b = t.as_bytes(); if b.is_empty() { return false } let rest = if b[0] == b'(' { match t.find(')') { Some(i) if !t[1..i].contains('(') => t[i + 1..].trim_start(), _ => return false } } else { let n = t.bytes().take_while(|c| word(*c)).count(); if n == 0 { return false } t[n..].trim_start() }; rest.starts_with("=>") }
