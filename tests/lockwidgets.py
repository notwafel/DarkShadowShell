#!/usr/bin/env python3
"""The widgets on the lock screen: rice-lock keeps only what belongs there, and copies every file they are made of."""
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DESK = ROOT + "/quickshell/rice-desktop/"
n = bad = 0


def ok(what, good):
    global n, bad
    n += 1
    bad += not good
    print(("ok" if good else "not ok"), n, "-", what)


t = tempfile.mkdtemp()
env = dict(os.environ, HOME=t, PATH="/usr/bin:/bin")


def lock(*a):
    return subprocess.run([sys.executable, ROOT + "/bin/rice-lock", *a], env=env, capture_output=True, text=True, timeout=30)


def state():
    return json.loads(lock("state").stdout)


ok("none at first", state()["widgets"] == {})
lock("widgets", json.dumps({"base": [1920, 1080], "widgets": {
    "sky": {"enabled": True, "x": 40, "y": 60.5, "scale": 1.2, "evil": "x", "flip": "yes"},
    "photo": {"enabled": True, "x": 1e99, "photo": "/home/a/b.png"},
    "count": {"enabled": True, "scale": float("nan")}, "clock": {"enabled": True}, "../x": {"enabled": True}}}))
s = state()
ok("place, size and the screen are kept", s["widgets"]["sky"] == {"enabled": True, "x": 40, "y": 60.5, "scale": 1.2} and s["wbase"] == [1920, 1080])
ok("a number that is too big is cut, one that is none is dropped", s["widgets"]["photo"]["x"] == 16000 and "scale" not in s["widgets"]["count"])
ok("only widgets that exist", sorted(s["widgets"]) == ["count", "photo", "sky"])
lock("set", "d_size", "0.4")
ok("another setting leaves them alone", state()["widgets"]["sky"]["x"] == 40)
json.dump({"widgets": {"count": {"day": "2027-06-25", "title": "Trip", "x": 5}}, "widgetOpacity": 0.5}, open(t + "/.config/rice/desktop.json", "w"))
s = state()
ok("what they show comes from the desktop, not where they are", s["widgets"]["count"]["day"] == "2027-06-25" and "x" not in s["widgets"]["count"] and s["wlook"]["alpha"] == 0.5)
json.dump({"widgets": {"own2": {"make": {"w": 300, "el": []}}}}, open(t + "/.config/rice/desktop.json", "w"))
lock("widgets", json.dumps({"base": [1920, 1080], "widgets": {"sky": {"enabled": True, "x": 40, "turn": 400, "mirror": True}, "own2": {"enabled": True, "x": 5, "make": "x"}, "count": {"enabled": True}}}))
s = state()
ok("a widget of your own stands there as the desktop has it made", s["widgets"]["own2"] == {"enabled": True, "x": 5, "make": {"w": 300, "el": []}})
ok("turned and mirrored", s["widgets"]["sky"]["turn"] == 180 and s["widgets"]["sky"]["mirror"] is True)
r = lock("widgets", "no json")
ok("broken text changes nothing", r.returncode != 0 and "sky" in state()["widgets"])

# every file the widgets are made of is copied beside the lock screen
src = open(ROOT + "/bin/rice-lock").read()
names = [set(re.findall(r'"(\w+)"', re.search(k + r" = \[(.*?)\]", src, re.S).group(1))) for k in ("SHARED", "SHARED_WIDGETS")]
files = {f[:-4]: open(DESK + f).read() for f in os.listdir(DESK) if f.endswith(".qml")}
# (WidgetLook.qml reads its Looks files by name)
seen, todo = set(), ["LockWidgets"] + [f for f in files if f.startswith("Looks") and f != "LooksDesk"]      # (your tasks and notes are nobody else's business)
while todo:
    f = todo.pop()
    if f in seen:
        continue
    seen.add(f)
    todo += [w for w in set(re.findall(r"\b([A-Z]\w+)\b", re.sub(r"//[^\n]*", "", files[f]))) if w in files]
js = {j for f in seen for j in re.findall(r'import "(\w+\.js)"', files[f])}
ok("... and what they import: " + " ".join(sorted(js)), js <= set(re.findall(r'"(\w+\.js)"', re.search(r"SHARED_JS = \[(.*?)\]", src).group(1))) | {"Skins.js"})
ok("the lock screen gets every file: " + " ".join(sorted(seen - names[0] - names[1])), seen <= names[0] | names[1])
ok("and none that is not there: " + " ".join(sorted((names[0] | names[1]) - set(files))), names[0] | names[1] <= set(files))
own = {f[:-4] for f in os.listdir(ROOT + "/quickshell/rice-lockscreen")}
ok("none has the name of a file of its own: " + " ".join(names[1] & own), not names[1] & own)

# every widget of the desktop, as big as there
ids = re.search(r"WIDGETS = \[(.*?)\]", open(ROOT + "/bin/desktop-set").read(), re.S).group(1)
ids = {i for i in re.findall(r'"(\w+)"', ids) if not i.startswith("term")} - {"dials", "switches", "apps", "todo", "note"}      # (what runs or changes something never stands on a locked screen)
fresh = set(re.findall(r'\{ id: "(\w+)", name:', open(DESK + "Looks.js").read()))
body, shell = files["WidgetBody"], files["shell"]
sizes = {k: (int(a), int(b)) for k, a, b in re.findall(r"(\w+): \[(\d+), (\d+)\]", body)}
ok("every widget of the desktop can stand there", {i for i in ids if not i.startswith("own")} - fresh == set(sizes) and ids == set(re.findall(r'"(\w+)"', re.search(r"readonly property var ids: \[(.*?)\]", files["LockWidgets"], re.S).group(1))))
ok("rice-lock knows the same", ids == set(re.findall(r'"(\w+)"', re.search(r"LOCK_WIDGETS = \((.*?)\)", src, re.S).group(1))))
wrong = [w for w, a, b in re.findall(r'wid: "(\w+)"; wc:[^\n]*\n(?:[^\n]*//[^\n]*\n)?[^\n]*cw: (\d+); ch: (\d+)', shell) if sizes[w] != (int(a), int(b))]
ok("as big as on the desktop: " + " ".join(wrong), not wrong)
print("#", n, "checks,", bad, "failed")
sys.exit(1 if bad else 0)
