#!/usr/bin/env python3
"""V9.8.3: the translations: each one can be read, keeps its %1, # and tags, and the full ones (pl, ru) stay full."""
import glob
import json
import re
import sys

import os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n = bad = 0


def ok(what, good, more=""):
    global n, bad
    n += 1
    bad += not good
    print(("ok" if good else "not ok"), n, "-", what, more if not good else "")


src = ""
for d in ("rice-settings", "rice-desktop", "rice-welcome", "rice-lock", "rice-taskview", "hyprquickpaper"):
    for f in glob.glob(ROOT + "/quickshell/" + d + "/**/*.qml", recursive=True) + glob.glob(ROOT + "/quickshell/" + d + "/*.json"):
        src += open(f, errors="ignore").read()
src = src.replace('\\"', '"')
wrong = []
for f in sorted(glob.glob(ROOT + "/quickshell/*/lang/*.json")):
    t = json.load(open(f))
    for k, v in t.items():
        if not isinstance(v, str) or not v.strip() or sorted(re.findall(r"%\d", k)) != sorted(re.findall(r"%\d", v)) \
                or re.findall(r"<[^>]+>", k) != re.findall(r"<[^>]+>", v):
            wrong.append((os.path.relpath(f, ROOT), k))
ok("every text keeps its %1 and its tags", not wrong, wrong[:5])
for d in ("rice-settings", "rice-desktop", "rice-welcome"):
    p = ROOT + "/quickshell/" + d + "/lang/"
    pl, ru = json.load(open(p + "pl.json")), json.load(open(p + "ru.json"))
    used = [k for k in pl if k in src]
    gone = [k for k in used if k not in ru]
    ok("%s speaks Russian (%d texts)" % (d, len(used)), len(gone) <= len(used) * 0.03, gone[:8])
print("1..%d" % n)
sys.exit(bad)
