#!/usr/bin/env python3
"""V10.02: the roundness, the power mode that is kept, the tasks and the notes"""
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
H = tempfile.mkdtemp(prefix="v1002-")
os.makedirs(H + "/.config/rice")
os.makedirs(H + "/fake")
E = {**os.environ, "HOME": H, "PYTHONDONTWRITEBYTECODE": "1", "PATH": H + "/fake:" + os.environ["PATH"]}
bad = 0


def ok(c, what, *more):
    global bad
    print(("ok  " if c else "BAD ") + what, *([] if c else more))
    bad += not c


def run(tool, *a):
    return subprocess.run([sys.executable, str(ROOT / "bin" / tool), *a], env=E, capture_output=True, text=True, timeout=30)


rd = lambda p: json.load(open(H + "/.config/rice/" + p))
# ---- roundness
for v, want in (("40", 40), ("0", 0), ("250", 100), ("-3", 0), ("99.6", 100)):
    r = run("rice-minimal", "round", v)
    ok(r.returncode == 0 and rd("minimal.json")["round"] == want, "round " + v, r.stderr)
ok(rd("minimal.json")["on"] is False, "Minimal mode stays off")
run("rice-minimal", "round", "55")
ok(run("rice-minimal", "round", "x").returncode != 0 and run("rice-minimal", "round", "nan").returncode != 0 and rd("minimal.json")["round"] == 55, "nonsense is refused")
ok(json.loads(run("rice-minimal", "state").stdout)["round"] == 55, "state says it")
json.dump({"on": True, "v": 2, "round": "a"}, open(H + "/.config/rice/minimal.json", "w"))
ok(json.loads(run("rice-minimal", "state").stdout)["round"] == 100, "a broken number is 100")
# every corner that knows Minimal mode knows the roundness too (what takes it from another one with .radius does not need it)
left = []
for f in (ROOT / "quickshell").rglob("*.qml"):
    if f.parts[-2] not in ("rice-desktop", "rice-settings", "rice-apps", "rice-lockscreen") or f.name.startswith("Scene") or f.name == "RofiPage.qml":
        continue
    for i, l in enumerate(open(f), 1):
        for m in re.finditer(r"\b(?:radius|\w+Radius): (\w+)\.sq \? 0 : ([^;}]*)", l):
            if ".rk" not in m.group(2) and not re.search(r"\.radius|Radius\b|\.rr\b", m.group(2)) and "cornerRadius" not in m.group(0) and m.group(1) not in ("sc", "s"):
                left.append("%s:%d %s" % (f.name, i, m.group(0)[:60]))
ok(not left, "every corner follows the slider", left[:10])
# ---- the power mode
bus = H + "/fake/busctl"
open(bus, "w").write('''#!/bin/sh
S="$HOME/pp"; [ -f "$S" ] || echo balanced > "$S"
case "$*" in
*get-property*ActiveProfileHolds) [ -f "$HOME/hold" ] && echo 'aa{sv} 1 3 "ApplicationId" s "game"' || echo 'aa{sv} 0';;
*get-property*ActiveProfile) echo "s \\"$(cat "$S")\\"";;
*get-property*Profiles) echo 'aa{sv} 3 1 "Profile" s "power-saver" 1 "Profile" s "balanced" 1 "Profile" s "performance"';;
*set-property*) for x in "$@"; do :; done; echo "$x" > "$S";;
esac
''')
os.chmod(bus, 0o755)
pp = lambda: open(H + "/pp").read().strip()
run("rice-services", "profile", "performance")
ok(pp() == "performance" and rd("power.json")["want"] == "performance" and rd("power.json")["at"] > 0, "what you pick is remembered")
ok(run("rice-services", "profile-back", "performance").stdout.strip() == "same", "nothing to put back")
open(H + "/pp", "w").write("balanced")
ok(run("rice-services", "profile-back", "performance").stdout.strip() == "set" and pp() == "performance", "put back")
at = rd("power.json")["at"]
open(H + "/pp", "w").write("balanced")
open(H + "/hold", "w").close()
ok(run("rice-services", "profile-back", "performance").stdout.strip() == "held" and pp() == "balanced", "not while an app holds one")
ok(rd("power.json")["at"] == at, "putting it back is not a choice of yours")
ok(run("rice-services", "profile-keep", "off").stdout.strip() == "off" and rd("power.json") == {"keep": False, "want": "performance", "at": at}, "the switch")
# ---- the widgets
json.dump({}, open(H + "/.config/rice/desktop.json", "w"))
for w, s in (("todo", "ring"), ("note", "stack")):
    run("desktop-set", "wset", w, "style", s)
    ok(rd("desktop.json")["widgets"][w].get("style") == s, w + " takes its look")
sys.exit(bad > 0)
