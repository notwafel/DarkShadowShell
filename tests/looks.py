#!/usr/bin/env python3
"""V10: the looks and widgets of Looks.js are the same everywhere: drawn, known to desktop-set and to the lock screen, translated"""
import ast
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
Q = ROOT + "/quickshell/rice-desktop/"
sys.dont_write_bytecode = True
read = lambda p: open(p).read()
bad = 0


def ok(c, what, *more):
    global bad
    print(("ok  " if c else "BAD ") + what, *([] if c else more))
    bad += not c


src = read(Q + "Looks.js")
more = {m.group(1): re.findall(r'\["(\w+)", "([^"]+)"\]', m.group(2)) for m in re.finditer(r"^    (\w+): (\[\[.*\]\]),?$", src, re.M)}
new = {m.group(1): (m.group(2), m.group(3), re.findall(r'\["(\w+)", "([^"]+)"\]', m.group(4))) for m in re.finditer(r'\{ id: "(\w+)", name: "([^"]+)", kind: "(\w+)", icon: "[^"]*", looks: (\[\[.*?\]\]) \}', src)}
pack = dict(re.findall(r'(\w+): "(Time|Music|Sys|Info|Fun|Pets|Desk)"', src))
ok(len(more) >= 15 and len(new) == 14, "Looks.js is read", len(more), len(new))
ok(set(pack) == set(more) | set(new), "each of them is in one file", set(pack) ^ (set(more) | set(new)))
missing = []
for wid, looks in list(more.items()) + [(k, v[2]) for k, v in new.items()]:
    parts = read(Q + "Looks%s.qml" % pack[wid]) + (read(Q + "LooksPixel.qml") if wid == "clock" else "")
    missing += [wid + "-" + l for l, _ in looks if '"%s-%s"' % (wid, l) not in parts]
ok(not missing, "every look is drawn", missing)
tree = ast.parse(read(ROOT + "/bin/desktop-set"))
ds = {}
for n in tree.body:                                     # (its lists, without running it)
    if isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name) and n.targets[0].id in ("WIDGETS", "STYLES"):
        ds[n.targets[0].id] = ast.literal_eval(n.value)
wrong = []
for wid, looks in list(more.items()) + [(k, v[2]) for k, v in new.items()]:
    if wid not in ds["WIDGETS"] and wid != "clock":
        wrong.append(wid)
    wrong += [wid + "-" + l for l, _ in looks if l not in ds["STYLES"].get(wid, [])]
ok(not wrong, "desktop-set takes every one", wrong)
lock = read(ROOT + "/bin/rice-lock")
ok(all('"%s"' % w in lock for w in new if w not in ("dials", "switches", "apps", "timer", "todo", "note")), "the lock screen knows the new widgets that can stand there")
page = read(ROOT + "/quickshell/rice-settings/DesktopPage.qml")
ok(all('{ key: "%s",' % w in page for w in new), "Settings > Widgets has the new widgets")
for lang in ("pl", "ru"):
    t = json.loads(read(Q + "lang/%s.json" % lang))
    names = {n for _, l in more.items() for _, n in l} | {n for v in new.values() for _, n in v[2]} | {v[0] for v in new.values()}
    ok(names <= set(t), "their names in " + lang, sorted(names - set(t)))
for f in ("shell.qml", "WidgetShelf.qml", "ClockWidget.qml", "WidgetBody.qml"):
    ok("Looks." in read(Q + f), f + " uses them")
# V10: a widget of your own: the page that makes it and the one that checks it know the same pieces
own, dset = read(Q + "Own.js"), read(ROOT + "/bin/desktop-set")
ok(json.loads(re.search(r"KINDS = (\[.*?\])", own).group(1)) == list(ast.literal_eval(re.search(r"OWN_KINDS = (\(.*?\))", dset).group(1))), "the pieces of a widget of your own")
ok(json.loads(re.search(r"BACKS = (\[.*?\])", own).group(1)) == list(ast.literal_eval(re.search(r"OWN_BG = (\(.*?\))", dset).group(1))), "the backgrounds of a widget of your own")
ns = {"json": json, "re": re}
exec(dset[dset.index("OWN_KINDS = "):dset.index("def clean_geom")], ns)
made = ns["clean_make"]({"w": 300, "h": 9, "bg": "photo", "r": 30, "bp": "/a b/c.jpg", "bd": 200, "bc": "#6ea8ff", "bc2": "javascript:", "bo": "acc2", "bl": 4, "ba": 0.5, "x": 1, "el": []})
ok(made == {"w": 300, "h": 40, "bg": "photo", "r": 30, "el": [], "bc": "#6ea8ff", "bo": "acc2", "bp": "/a b/c.jpg", "bd": 90, "bl": 4, "ba": 0.5}, "what belongs to its background is kept and checked")
pets = set(re.findall(r'"pet-(\w+)"', read(Q + "LooksPets.qml")))
ok(all(os.path.isfile(Q + "pets/%s-body.svg" % p) for p in pets), "every companion has its pictures")
sys.exit(1 if bad else 0)
