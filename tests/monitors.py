#!/usr/bin/env python3
"""Settings > Monitors on sway and DriftWM (bin/hypr-set), and no waiting for its own lock when it writes a config."""
import os
import re
import sys
import types

sys.dont_write_bytecode = True
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
read = lambda p: open(os.path.join(root, p), encoding="utf-8").read()
n = [0]


def ok(c, what):
    if not c:
        sys.exit("not ok: " + what)
    n[0] += 1
    print("ok %d - %s" % (n[0], what))


def load(wm):
    for k in ("HYPRLAND_INSTANCE_SIGNATURE", "NIRI_SOCKET", "MANGO_INSTANCE_SIGNATURE", "SWAYSOCK"):
        os.environ.pop(k, None)
    os.environ["XDG_CURRENT_DESKTOP"] = {"sway": "sway", "drift": "driftwm"}[wm]
    if wm == "sway":
        os.environ["SWAYSOCK"] = "/nowhere"
    m = types.ModuleType("hypr_set_" + wm)
    exec(compile(read("bin/hypr-set").rsplit("\nmain(sys.argv)", 1)[0], "hypr-set", "exec"), m.__dict__)          # (without its last line, which runs it)
    return m


class Sway:
    GET_OUT = 3
    said = []
    outs = [{"name": "eDP-1", "active": True, "make": "BOE", "model": "Unknown", "scale": 1.25, "transform": "90", "rect": {"x": 0, "y": 0, "width": 1536, "height": 864},
             "current_mode": {"width": 1920, "height": 1080, "refresh": 144003}, "modes": [{"width": 1920, "height": 1080, "refresh": 144003}, {"width": 1920, "height": 1080, "refresh": 60001}]},
            {"name": "DP-1", "active": False, "make": "Dell", "model": "U2415", "modes": [{"width": 1920, "height": 1200, "refresh": 59950}]}]

    def ask(self, kind, text=""):
        return self.outs

    def do(self, c):
        self.said.append(c)
        return True


h = load("sway")
ok(h.OTHER == "sway", "it knows sway")
h.other_tool = Sway
l = h.monitors_json()
ok([(m["name"], m["disabled"], m["transform"], m["description"]) for m in l] == [("eDP-1", False, 1, "BOE"), ("DP-1", True, 0, "Dell U2415")], "sway's screens, also the one that is off")
ok(l[0]["availableModes"] == ["1920x1080@144.003Hz", "1920x1080@60.001Hz"], "with their modes")
ok(h.mon_set_full({"name": "eDP-1", "mode": "1920x1080@60", "position": "1920x0", "scale": 1.5, "transform": 2}), "a screen is set")
ok(Sway.said == ['output "eDP-1" enable', 'output "eDP-1" mode 1920x1080@60.001Hz', 'output "eDP-1" position 1920 0', 'output "eDP-1" scale 1.5', 'output "eDP-1" transform 180'], "with the refresh rate the screen really has")
Sway.said.clear()
h.mon_set_full({"name": "DP-1", "disabled": True})
ok(Sway.said == ['output "DP-1" disable'], "off")

h = load("drift")
ok(h.OTHER == "drift", "it knows DriftWM")


class Drift:
    def screens_now(self):
        return [{"name": "eDP-1", "width": 1536, "height": 864, "x": 0, "y": 0, "pw": 1920, "ph": 1080, "scale": 1.25, "rate": 144.0, "focused": True}]


h.other_tool = Drift
h.sh = lambda c, *a, **k: ""
m = h.monitors_json()
ok(m[0]["width"] == 1920 and m[0]["scale"] == 1.25 and m[0]["availableModes"], "without wlr-randr DriftWM says it itself")
calls = []
h.cur_monitor = lambda nm: {"name": nm, "width": 1920, "height": 1080, "refreshRate": 144.0, "availableModes": ["1920x1080@144.000Hz"]}
h.sh = lambda c, *a, **k: calls.append(c) or ""
h.mon_set_full({"name": "eDP-1", "mode": "1920x1080@144", "position": "0x0", "scale": 1.5, "transform": 0})
ok("--mode" not in calls[0] and "1.5" in calls[0], "a mode it has already is not set again")

s = read("bin/hypr-set")
ok('RICE_HYPR_SET="1"' in s, "hypr-set says that it is the one who asks")
for w in ("niri", "mango", "sway", "drift"):
    t = read("bin/rice-" + w)
    i = t.index('"kbd-remember"')
    ok('os.environ.get("RICE_HYPR_SET")' in t[t.rindex("def apply", 0, i):i], "rice-%s does not wait for the lock hypr-set holds" % w)

b, c = read("quickshell/rice-desktop/Bar.qml"), read("quickshell/rice-desktop/ControlCenter.qml")
ok("bell.hx + bell.hw / 2" in b and not re.search(r"bell\.bx", b), "the bell's place is a number: the card comes out of the bar")
ok("if (!(x >= 0)) x = 0" in c and "height - 70" not in c, "and the tall panel at the side is gone")
print("%d checks passed" % n[0])
