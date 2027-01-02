#!/usr/bin/env python3
"""Desktop mode (bin/rice-deskmode): where windows go, what each window manager is told, and a talk with a Hyprland made of two sockets"""
import importlib.machinery
import importlib.util
import json
import os
import socket
import subprocess
import sys
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
n = bad = 0


def ok(x, name):
    global n, bad
    n += 1
    bad += not x
    print("%s %d - %s" % ("ok" if x else "not ok", n, name))


def load(name):
    ld = importlib.machinery.SourceFileLoader(name.replace("-", "_"), ROOT + "/bin/" + name)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader(ld.name, ld))
    ld.exec_module(m)
    return m


H = tempfile.mkdtemp()
os.makedirs(H + "/.config/rice")
os.makedirs(H + "/.config/hypr")
env = {k: v for k, v in os.environ.items() if k not in ("NIRI_SOCKET", "SWAYSOCK", "MANGO_INSTANCE_SIGNATURE", "HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY", "XDG_CURRENT_DESKTOP")}
env.update(HOME=H, XDG_RUNTIME_DIR=H, PYTHONDONTWRITEBYTECODE="1")
os.environ.clear()
os.environ.update(env)


def run(*a):
    return subprocess.run([ROOT + "/bin/" + a[0]] + list(a[1:]), env=env, capture_output=True, text=True, timeout=60)


def conf():
    return json.load(open(H + "/.config/rice/desktop.json"))


# ---------- the settings
run("desktop-set", "deskbar", "iconSize", "44")
run("desktop-set", "deskbar", "behavior", "near")
run("desktop-set", "deskbar", "mods", "launcher,apps,spaces,quick,desk")
c = conf()
ok(c["deskbar"]["iconSize"] == 44 and c["dock"]["iconSize"] == 34 and c["deskbar"]["smartHide"] is True and c["dock"]["smartHide"] is False, "the taskbar has settings of its own, the dock keeps its")
ok(c["deskbar"]["mods"] == ["launcher", "apps", "spaces", "quick", "desk"], "what stands on it, in order")
ok(run("desktop-set", "deskbar", "style", "nonsense").returncode != 0 and run("desktop-set", "deskmode", "what", "1").returncode != 0, "what is not known is refused")
run("desktop-set", "deskmode", "height", "900")
run("desktop-set", "deskmode", "skip", '["mpv", ""]')
ok(conf()["deskmode"]["height"] == 48 and conf()["deskmode"]["skip"] == ["mpv"], "a height within reason, and apps without a title bar")

# ---------- what the window managers are told
rr, rn, rs, rm = load("rice-rules"), load("rice-niri"), load("rice-sway"), load("rice-mango")


class F:
    ver = (26, 4)

    def __getattr__(self, k):
        return True


def told():
    return [rr.lua_text(rr.load()), "\n".join(rn.window_rules(F(), {}, False)), "\n".join(rn.input_section({})), "\n".join(rs.rules()), "\n".join(rm.windows(False))]


off = told()
run("desktop-set", "deskmode", "enabled", "on")
on = told()
ok('match = { class = ".*" }, float = true' in on[0] and "follow_mouse = 2" in on[0] and "rice-deskmode" not in off[0], "Hyprland: every window floats, a click picks it")
ok(on[1].count("open-floating true") == off[1].count("open-floating true") + 1 and "focus-follows-mouse" in off[2] and "focus-follows-mouse" not in on[2], "niri: the same")
ok('for_window [app_id=".*"] floating enable' in on[3] and 'app_id=".*"' not in off[3], "sway: the same")
ok("window_rule=is_floating:1,app_id:.*" in on[4].splitlines() and "window_rule=is_floating:1,app_id:.*" not in off[4].splitlines(), "MangoWM: the same")
ok(on[3].splitlines()[0].startswith("for_window [app_id="), "and before your own rules, so yours count")

# ---------- where a window goes
dm = load("rice-deskmode")
room = [8, 86, 1912, 990, 40]
mx, lf, br = dm.place("max", room), dm.place("left", room), dm.place("br", room)
ok(mx == (8, 86, 1904, 904) and lf[0] == 8 and lf[2] < 950 and br[0] + br[2] == 1912 and br[1] + br[3] == 990, "the whole room, a half, a quarter")
tl, bl = dm.place("tl", room), dm.place("bl", room)
ok(bl[1] - (tl[1] + tl[3]) >= 40 + 8 - 0.01, "the lower quarter leaves room for its title bar")
w = {"x": 300, "y": 200, "w": 700, "h": 500}
a = dm.cascade(w, [{"x": 300, "y": 200}], room)
ok(a[0] == 336 and a[1] == 236, "a new window stands a little beside the one under it")
ok(dm.cascade({"x": 300, "y": 20, "w": 700, "h": 500}, [], room)[1] == 86, "its title bar is never under the bar")
b = dm.cascade({"x": 0, "y": 0, "w": 4000, "h": 3000}, [], room)
ok(b[2] == 1904 and b[3] == 904, "and it is never bigger than the room")
many = [{"x": 300 + 36 * k, "y": 200 + 36 * k} for k in range(8)]
z = dm.cascade(w, many, room)
ok(8 <= z[0] and z[0] + 700 <= 1912 and z[1] + 500 <= 990, "many windows stay on the screen")

# ---------- Hyprland: two sockets that answer like it
SIG = "test"
os.makedirs(H + "/hypr/" + SIG)
WIN = [{"address": "0xa1", "mapped": True, "hidden": False, "at": [200, 200], "size": [600, 400], "workspace": {"id": 1, "name": "1"}, "floating": True, "monitor": 0, "class": "kitty", "title": "one", "fullscreen": 0, "focusHistoryID": 1},
       {"address": "0xb2", "mapped": True, "hidden": False, "at": [500, 300], "size": [600, 400], "workspace": {"id": 1, "name": "1"}, "floating": True, "monitor": 0, "class": "firefox", "title": "two", "fullscreen": 0, "focusHistoryID": 0},
       {"address": "0xc3", "mapped": True, "hidden": False, "at": [0, 0], "size": [600, 400], "workspace": {"id": -98, "name": "special:minimized"}, "floating": True, "monitor": 0, "class": "foot", "title": "away", "fullscreen": 0, "focusHistoryID": 2}]
MON = [{"id": 0, "name": "DP-1", "x": 0, "y": 0, "width": 1920, "height": 1080, "scale": 1.0, "activeWorkspace": {"id": 1, "name": "1"}, "specialWorkspace": {"id": 0, "name": ""}}]
SAID = []
NEW = [True]                                            # a Hyprland with Lua, or an older one


def answer(s):
    while True:
        try:
            x, _ = s.accept()
        except OSError:
            return
        q = x.recv(65536).decode()
        if q == "j/clients":
            r = json.dumps(WIN)
        elif q == "j/monitors":
            r = json.dumps(MON)
        elif q.startswith("j/getoption"):
            r = json.dumps({"int": 2})
        else:
            SAID.append(q)
            lua = q.startswith("/dispatch hl.")
            r = "ok" if lua == NEW[0] else "Invalid dispatcher"
            if r == "ok":
                import re
                m = re.search(r"window\.move\(\{ x = (-?\d+), y = (-?\d+).*?(0x\w+)", q) or re.search(r"movewindowpixel exact (-?\d+) (-?\d+),address:(0x\w+)", q)
                t = re.search(r"window\.resize\(\{ x = (-?\d+), y = (-?\d+).*?(0x\w+)", q) or re.search(r"resizewindowpixel exact (-?\d+) (-?\d+),address:(0x\w+)", q)
                for w in WIN:
                    if m and w["address"] == m[3]:
                        w["at"] = [int(m[1]), int(m[2])]
                    if t and w["address"] == t[3]:
                        w["size"] = [int(t[1]), int(t[2])]
        x.sendall(r.encode())
        x.close()


one, two = socket.socket(socket.AF_UNIX), socket.socket(socket.AF_UNIX)
one.bind(H + "/hypr/%s/.socket.sock" % SIG)
two.bind(H + "/hypr/%s/.socket2.sock" % SIG)
one.listen(20)
two.listen(5)
threading.Thread(target=answer, args=(one,), daemon=True).start()
env["HYPRLAND_INSTANCE_SIGNATURE"] = SIG


def talk(lines, wait=0.5):
    p = subprocess.Popen([ROOT + "/bin/rice-deskmode", "serve"], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    time.sleep(0.6)
    for x in lines:
        if callable(x):
            x()
        else:
            p.stdin.write(x + "\n")
            p.stdin.flush()
        time.sleep(wait)
    p.stdin.close()
    out, err = p.communicate(timeout=10)
    return [json.loads(x) for x in out.splitlines()], err


o, err = talk(["room DP-1 8 86 1912 990 40", "max 0xb2", "max 0xb2"])
ok(err == "" and [x[0] for x in o[0]["w"]] == ["0xa1", "0xb2"] and o[0]["w"][1][8] == 1, "it says the windows you see, the lowest first, and not the minimized ones")
ok(o[0]["w"][0][4:8] == [198, 198, 604, 404], "with their border")
full = [x for x in o if x["w"][1][9] == "max"]
ok(bool(full) and full[-1]["w"][1][4:8] == [8, 86, 1904, 904] and full[-1]["w"][1][10:] == [604, 404], "maximize fills the room and keeps the size from before")
ok(o[-1]["w"][1][4:8] == [498, 298, 604, 404], "and a second time it goes back")
SAID.clear()
o, err = talk(["room DP-1 8 86 1912 990 40", "grab 0xa1", "to 0xa1 300 300", "to 0xa1 320 310", "drop 0xa1 left"], 0.15)
ok(any('prop = "no_anim", value = "1"' in x for x in SAID) and any('value = "unset"' in x for x in SAID), "a window in your hand has no animation, and gets it back")
ok(any('alter_zorder({ mode = "top"' in x for x in SAID) and WIN[0]["at"] == [10, 88] and WIN[0]["size"][0] < 950, "it comes to the top, and let go at the left edge it fills the left half")
NEW[0] = False
SAID.clear()
WIN[0].update(at=[200, 200], size=[600, 400])
o, err = talk(["room DP-1 8 86 1912 990 40", "size 0xa1 100 120 700 500"])
ok(WIN[0]["at"] == [102, 122] and WIN[0]["size"] == [696, 496] and any("resizewindowpixel" in x for x in SAID), "an older Hyprland gets its own words")
NEW[0] = True
o, err = talk(["room DP-1 8 86 1912 990 40", lambda: WIN.append(dict(WIN[1], address="0xd4", at=[500, 30], focusHistoryID=0, title="new", size=[500, 300])), ""], 0.8)
ok(WIN[3]["at"][1] >= 86, "a new window that opened under the bar comes down")
for s in (one, two):
    s.close()
print("1..%d" % n)
sys.exit(bad > 0)
