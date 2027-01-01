#!/usr/bin/env python3
"""rice-season: Christmas goes on and off, gives back what you had, leaves alone what you picked in between, and ends by itself."""
import datetime
import json
import os
import re
import stat
import subprocess
import sys
import tempfile

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = tempfile.mkdtemp(prefix="season-")
B, R, C, W = tmp + "/.local/bin", tmp + "/.config/rice", tmp + "/.cache", tmp + "/Pictures/Wallpapers"
for d in (B, R, C + "/rice", W):
    os.makedirs(d)
env = dict(os.environ, HOME=tmp, PYTHONDONTWRITEBYTECODE="1")
env.pop("WALLPAPER_DIR", None)


def script(name, text):
    with open(B + "/" + name, "w") as f:
        f.write(text)
    os.chmod(B + "/" + name, 0o755)


# the helpers it calls, as small stand-ins that remember what they were asked
script("rice-walls", '#!/bin/sh\necho "walls $*" >> "$HOME/log"\n[ "$1" = set ] && printf %s "$2" > "$HOME/.cache/hyprquickpaper-current"\n')
script("rice-colors", '#!/bin/sh\necho "colors $*" >> "$HOME/log"\n[ "$1" = mode ] && echo "$2" > "$HOME/.config/rice/color-mode"\n')
script("rice-theme", '#!/bin/sh\n[ "$1" = picture ] && f="$HOME/Pictures/Wallpapers/$2" && [ -f "$f" ] && echo "$f"\n')
for n in ("mine", "other", "christmas-village", "christmas-snow"):
    open(W + "/" + n + ".jpg", "w").close()


def put(p, t):
    with open(p, "w") as f:
        f.write(t)


def run(*a, ok=True):
    r = subprocess.run([sys.executable, root + "/bin/rice-season"] + list(a), env=env, capture_output=True, text=True)
    assert (r.returncode == 0) == ok, (a, r.stderr)
    return r.stdout


def st():
    return json.loads(run("state"))


def now():
    return open(R + "/color-mode").read().strip(), os.path.basename(open(C + "/hyprquickpaper-current").read()), json.load(open(R + "/settings-app.json")).get("accentShape")


def fresh():
    put(R + "/color-mode", "ocean\n")
    put(C + "/hyprquickpaper-current", W + "/mine.jpg")
    put(R + "/settings-app.json", json.dumps({"accentShape": "flower", "bounce": 1.2}))
    if os.path.exists(R + "/season.json"):
        os.remove(R + "/season.json")


fresh()
assert st()["on"] is False
run("on")
assert now() == ("christmas", "christmas-village.jpg", "cookie6"), now()
assert json.load(open(R + "/settings-app.json"))["bounce"] == 1.2
u = datetime.date.fromisoformat(st()["until"])
assert (u.month, u.day) == (1, 6) and u >= datetime.date.today()
run("on")                                              # twice: what you had is not forgotten
run("set", "wall", "christmas-snow")
run("set", "colors", "gold")
assert now()[:2] == ("gold", "christmas-snow.jpg")
run("off")
assert now() == ("ocean", "mine.jpg", "flower"), now()

# a wallpaper and colors you picked yourself in between stay
run("on")
put(C + "/hyprquickpaper-current", W + "/other.jpg")
put(R + "/color-mode", "teal\n")
run("off")
assert now() == ("teal", "other.jpg", "flower"), now()

# only the decorations: nothing else changes
fresh()
run("set", "dress", "off")
run("on")
assert now() == ("ocean", "mine.jpg", "flower")
run("set", "dress", "on")
assert now()[0] == "christmas"
run("set", "dress", "off")
assert now() == ("ocean", "mine.jpg", "flower"), now()

# the end of the season
j = json.load(open(R + "/season.json"))
j["until"] = "2020-01-06"
put(R + "/season.json", json.dumps(dict(j, auto_off=False)))
run("check")
assert st()["on"] is True
put(R + "/season.json", json.dumps(dict(j, auto_off=True)))
run("check")
assert st()["on"] is False

# nonsense is refused, a broken file is the default
run("set", "snow", "purple", ok=False)
run("set", "wall", "../../etc/passwd", ok=False)
put(R + "/season.json", "{ broken")
assert st()["on"] is False

# The activation choice overrides the previous preference in a single operation.
fresh()
run("on", "effects")
assert st()["on"] and not st()["dress"]
assert now() == ("ocean", "mine.jpg", "flower")
run("off")
run("on", "full")
assert st()["on"] and st()["dress"]
assert now()[0] == "christmas"
run("off")
assert now() == ("ocean", "mine.jpg", "flower")
run("on", "unknown", ok=False)
assert not st()["on"]

# another theme while it is on: going off gives back that theme's look (rice-theme), and a theme brings its own picture when you want it
import importlib.machinery
import importlib.util
os.environ["HOME"] = tmp
sys.dont_write_bytecode = True
ld = importlib.machinery.SourceFileLoader("rt", root + "/bin/rice-theme")
rt = importlib.util.module_from_spec(importlib.util.spec_from_loader("rt", ld))
ld.exec_module(rt)
fresh()
run("on")
rt.season_note(rt.THEMES["luxe"])
put(R + "/color-mode", "gold\n")
run("off")
assert now() == ("gold", "mine.jpg", "gem"), now()
rt.season_note(rt.THEMES["nord"])                      # (off: nothing to note)
assert st()["was"] == {}
os.makedirs(tmp + "/.config/quickshell/rice-settings/themes")
put(tmp + "/.config/quickshell/rice-settings/themes/nord.jpg", "x")
assert open(rt.theme_picture("nord")).read() == "x" and rt.theme_picture("nope") == ""

# every picture it may ask for is there: the wallpapers, the lights, the snow, and one for every theme
src = open(root + "/bin/rice-season").read()
for w in re.search(r"WALLS = \((.*?)\)", src).group(1).replace('"', "").split(", "):
    assert os.path.getsize("%s/wallpapers/%s.jpg" % (root, w)) > 50000, w
art = root + "/quickshell/rice-desktop/xmas/"
for b in ("classic", "gold", "ice", "candy"):
    for p in ("", "-a", "-b"):
        assert os.path.isfile("%slights-%s%s.svg" % (art, b, p))
for d in ("rice-desktop", "rice-settings"):
    for f in os.listdir(root + "/quickshell/" + d):
        if f.endswith(".qml"):
            for n in re.findall(r'Fest\.art\("([\w-]+\.(?:svg|png))"\)', open(root + "/quickshell/" + d + "/" + f).read()):
                assert os.path.isfile(art + n), n
order = re.search(r"ORDER = \[(.*?)\]", open(root + "/bin/rice-theme").read(), re.S).group(1)
for k in re.findall(r'"(\w+)"', order) + ["christmas"]:
    p = "%s/quickshell/rice-settings/themes/%s.jpg" % (root, k)
    assert os.path.getsize(p) > 15000 and stat.S_ISREG(os.stat(p).st_mode), k
subprocess.run(["rm", "-rf", tmp])
print("season: ok")
