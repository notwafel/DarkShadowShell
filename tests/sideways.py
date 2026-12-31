#!/usr/bin/env python3
"""V9.8.2: a screen on its side, two screens, a wallpaper that stays, and a server that does not answer."""
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n = bad = 0


def ok(what, good):
    global n, bad
    n += 1
    bad += not good
    print(("ok" if good else "not ok"), n, "-", what)


def tool(d, name, body):
    p = d + "/" + name
    with open(p, "w") as f:
        f.write("#!/bin/sh\n" + body)
    os.chmod(p, 0o755)


t = tempfile.mkdtemp()
fake, home = t + "/bin", t + "/home"
os.makedirs(fake)
os.makedirs(home + "/.local/bin")
env = dict(os.environ, HOME=home, PATH=fake + ":/usr/bin:/bin", HYPRLAND_INSTANCE_SIGNATURE="x", XDG_RUNTIME_DIR=t + "/run")
os.makedirs(t + "/run/hypr/x")
for k in ("NIRI_SOCKET", "MANGO_INSTANCE_SIGNATURE"):
    env.pop(k, None)

# Hyprland says the size of the panel as it is built, and beside it how it is turned
mons = [{"id": 0, "name": "DP-1", "width": 1920, "height": 1080, "x": 0, "y": 0, "scale": 1, "transform": 0, "refreshRate": 60, "focused": False, "reserved": [0, 0, 0, 0]},
        {"id": 1, "name": "HDMI-A-1", "width": 1366, "height": 768, "x": 1920, "y": 0, "scale": 1, "transform": 1, "refreshRate": 60, "focused": True, "reserved": [0, 0, 0, 0]}]
wins = [{"title": "Rice Settings", "at": [1954, 283], "size": [700, 800], "monitor": 1}]
json.dump(mons, open(t + "/mons", "w"))
json.dump(wins, open(t + "/wins", "w"))
tool(fake, "hyprctl", 'case "$*" in *monitors*) cat %s/mons;; *clients*) cat %s/wins;; *dispatch*) echo "$*" >>%s/did;; esac\n' % (t, t, t))

r = subprocess.run([sys.executable, ROOT + "/bin/rice-wm", "monitors"], env=env, capture_output=True, text=True)
m = {x["name"]: x for x in json.loads(r.stdout or "[]")}
ok("a screen on its side is 768 wide and 1366 high", (m["HDMI-A-1"]["width"], m["HDMI-A-1"]["height"], m["HDMI-A-1"]["ph"]) == (768, 1366, 1366))
ok("one that is not stays as it is", (m["DP-1"]["width"], m["DP-1"]["height"]) == (1920, 1080))

mons[1].update(width=2560, height=1440, transform=3, scale=1.25)
json.dump(mons, open(t + "/mons", "w"))
r = subprocess.run([sys.executable, ROOT + "/bin/rice-wm", "monitors"], env=env, capture_output=True, text=True)
m = {x["name"]: x for x in json.loads(r.stdout or "[]")}
ok("a 270-degree output reports rotated logical and pixel dimensions",
   (m["HDMI-A-1"]["width"], m["HDMI-A-1"]["height"], m["HDMI-A-1"]["pw"], m["HDMI-A-1"]["ph"])
   == (1152, 2048, 1440, 2560))
mons[1].update(width=1366, height=768, transform=1, scale=1)
json.dump(mons, open(t + "/mons", "w"))

subprocess.run(["bash", ROOT + "/bin/rice-settings-size", "700", "800"], env=env, capture_output=True, timeout=60)
ok("Settings in the middle of a screen on its side is left where it is", not os.path.exists(t + "/did"))
wins[0]["at"] = [2200, 20]
json.dump(wins, open(t + "/wins", "w"))
subprocess.run(["bash", ROOT + "/bin/rice-settings-size", "700", "800"], env=env, capture_output=True, timeout=60)
ok("... and goes to its middle (1954, 283) from anywhere else", "x = 1954, y = 283" in open(t + "/did").read())

# the recorder: with two screens it is told which one
os.symlink(ROOT + "/bin/rice-wm", home + "/.local/bin/rice-wm")
code = "import importlib.machinery, importlib.util as u; l = importlib.machinery.SourceFileLoader('h', %r); s = u.spec_from_loader('h', l); h = u.module_from_spec(s); l.exec_module(h); print(h.focused_screen())"
out = subprocess.run([sys.executable, "-B", "-c", code % (ROOT + "/bin/rice-hotcorner")], env=env, capture_output=True, text=True)
ok("the recorder takes the screen you are on", out.stdout.strip() == "HDMI-A-1")
json.dump(mons[:1], open(t + "/mons", "w"))
out = subprocess.run([sys.executable, "-B", "-c", code % (ROOT + "/bin/rice-hotcorner")], env=env, capture_output=True, text=True)
ok("with one screen nothing is said", out.stdout.strip() == "")

# the wallpaper stays after a restart, also for who had the old switch (it was on by itself)
w = lambda *a: subprocess.run([sys.executable, "-B", ROOT + "/bin/rice-walls", *a], env=env, capture_output=True, text=True, timeout=30)
st = lambda: json.loads(w("state").stdout)["login_random"]
ok("your wallpaper stays when you log in", st() is False)
os.makedirs(home + "/.config/rice", exist_ok=True)
json.dump({"login_random": True}, open(home + "/.config/rice/wallpapers.json", "w"))
ok("also with settings from an older version", st() is False)
w("login-random", "on")
ok("a new one at every login, when you turn it on", st() is True)
w("login-random", "off")
ok("... and off again", st() is False)

# Infinite Desktop: codeberg.org does not answer
s = open(ROOT + "/bin/rice-canvas").read()
ok("the download is tried three times", "for n in range(3):" in s and "time.sleep(WAIT" in s)
line = "fatal: unable to access 'https://codeberg.org/x.git/': The requested URL returned error: 504"
ok("a 5xx is told in plain words", re.search(r"error: 5\d\d", line) is not None and "Nothing is wrong with your computer" in s)

ed = open(ROOT + "/quickshell/rice-desktop/EditorWindow.qml").read()
ok("Edit mode has a layout for a narrow screen", "readonly property bool tall:" in ed)
ln = open(ROOT + "/quickshell/rice-desktop/Launcher.qml").read()
ok("the launcher opens on the screen you are on", "at = Mon.here()" in ln)

print("1..%d" % n)
sys.exit(bad)
