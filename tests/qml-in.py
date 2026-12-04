#!/usr/bin/env python3
"""A QML file that uses `a in b` inside a block does not load: the QML compiler reads `in` as the start of a property
binding (`Text { ... }`), not as JavaScript, and qmllint does not catch it without the Quickshell module. The Calculator
had three (`x in funcs`) and that is why it would not start (V7.24). `for (const k in x)` is fine: a statement.

Strings and comments are skipped, then every token is read. Usage: qml-in.py <root>  (exit 1 with the lines found)"""
import os
import re
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "quickshell"
WORD = re.compile(r"^[A-Za-z_$][A-Za-z0-9_$]*$")
bad = 0


def check(path, src):
    global bad
    code, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if c == "/" and src[i + 1:i + 2] == "/":
            while i < n and src[i] != "\n":
                i += 1
            continue
        if c in "\"'`":
            q, j = c, i + 1
            while j < n and src[j] != q:
                j += 2 if src[j] == "\\" else 1
            i = j + 1
            code.append(" _ ")  # one token, so it cannot join its neighbours
            continue
        code.append(c)
        i += 1
    toks = [(m.start(), m.group()) for m in re.finditer(r"[A-Za-z_$][A-Za-z0-9_$]*|[0-9.]+|\S", "".join(code))]
    for t, (k, w) in enumerate(toks):
        if w != "in":
            continue
        # "for (const k in x)", "for (k in x)": a declaration, not an expression
        if any(x == "for" for _, x in toks[max(0, t - 4):t]):
            continue
        prev = toks[t - 1][1] if t > 0 else ""
        nxt = toks[t + 1][1] if t + 1 < len(toks) else ""
        # an expression starts after these, and its object is a name
        if (prev in ("(", ",", "{", "?", ":", "&&", "||", "!", "=", "return") or prev[0].isalpha()) and WORD.match(nxt):
            line = src.count("\n", 0, k) + 1
            print("%s:%d: a in b outside a for (does not load): %s" % (path, line, src.splitlines()[line - 1].strip()[:120]))
            bad += 1


for base, dirs, files in os.walk(ROOT):
    for f in files:
        if f.endswith(".qml") and f != "I18nData.qml":
            p = os.path.join(base, f)
            check(p, open(p, encoding="utf-8").read())
sys.exit(1 if bad else 0)
