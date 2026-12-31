#!/usr/bin/env python3
"""rust/settings/data.py: the names, signs and groups of the pages come from the QML version, so both always show the same."""
import json, os, re, sys
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
S = open(R + "/quickshell/rice-settings/shell.qml", encoding="utf-8").read()
Y = open(R + "/quickshell/rice-settings/Symbols.qml", encoding="utf-8").read()
q = lambda s: json.loads('"' + s + '"')
def block(start, end):
    a = S.index(start) + len(start)
    return S[a:S.index(end, a)]
out = {}
b = block("readonly property var pages: [", "\n    ]")
out["pages"] = [[q(n) if n != "WM" else "WM", q(i)] for n, i in re.findall(r'name: "((?:[^"\\]|\\.)*)", icon: "((?:[^"\\]|\\.)*)"', re.sub(r"name: wmLabel", 'name: "WM"', b))]
out["subs"] = {k: q(v) for k, v in re.findall(r'(\d+): "((?:[^"\\]|\\.)*)"', block("readonly property var pageSubs: ({", "})"))}
out["syms"] = dict(re.findall(r'(\d+): "(\w+)"', block("readonly property var pageSyms: ({", "})")))
out["rail"] = [["", "Home", q("\\uf015"), "home", [0], "Your desktop at a glance"]] + [
    [g, n, q(i), s, json.loads("[" + p + "]"), q(c)]
    for g, n, i, s, p, c in re.findall(r'\{ group: "(\w+)", name: "([^"]*)", icon: "([^"]*)", sym: "(\w+)", pages: \[([^\]]*)\], caption: I18n\.t\("((?:[^"\\]|\\.)*)"', S)]
out["signs"] = [[p.replace("\\/", "/"), v] for p, v in re.findall(r'\[/((?:[^/\\]|\\.)*)/, "(\w+)"\]', Y)]
out["words"] = {k: v.split(",") for k, v in ((k, re.sub(r'["\s]', "", v)) for k, v in re.findall(r"(\w+): \[([^\]]*)\]", block("readonly property var synonyms: ({", "\n    })")))}
out["distro"] = {k: q(v) for k, v in re.findall(r'(\w+): "(\\u\w+)"', block("readonly property var osGlyphs: ({", "})"))}
# the Material Symbols this program uses, by their code points (`--codepoints FILE` reads new ones from Google's list)
f = R + "/rust/settings/src/data.json"
src = "".join(open(R + "/rust/settings/src/" + n, encoding="utf-8").read() for n in ("ui.rs", "pages.rs", "view.rs", "state.rs"))
used = set(out["syms"].values()) | {g[3] for g in out["rail"]} | {v for _, v in out["signs"]}
old = json.load(open(f)).get("codes", {}) if os.path.exists(f) else {}
if "--codepoints" in sys.argv:
    old = dict(l.split() for l in open(sys.argv[sys.argv.index("--codepoints") + 1]))
used |= {w for w in re.findall(r'"([a-z][a-z0-9_]+)"', src) if w in old}
out["codes"] = {k: old[k] for k in sorted(used) if k in old}
gone = sorted(used - set(old))
if gone: print("no code point for: " + ", ".join(gone)); sys.exit(1)
t = json.dumps(out, ensure_ascii=True, indent=0, sort_keys=True) + "\n"
if "--write" in sys.argv:
    open(f, "w").write(t); print("%d pages, %d groups, %d signs" % (len(out["pages"]), len(out["rail"]), len(out["signs"])))
else:
    same = os.path.exists(f) and open(f).read() == t
    print("ok - the Rust Settings know the same pages" if same else "not the same: run rust/settings/data.py --write"); sys.exit(0 if same else 1)
