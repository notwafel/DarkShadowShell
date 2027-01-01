#!/usr/bin/env python3
"""V9.9.0: the bar keeps the style you picked: rice-bar no longer turns every style into Flow on load
(an update used to reset it), and the bar's own reader falls back to Flow only when bar.json has none."""
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n = 0


def ok(good, what, more=""):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        print(more)
        sys.exit(1)


with tempfile.TemporaryDirectory() as h:
    cfg = h + "/.config/rice/bar.json"
    os.makedirs(os.path.dirname(cfg))
    env = dict(os.environ, HOME=h)

    def bar(*a):
        return subprocess.run([sys.executable, ROOT + "/bin/rice-bar", *a], env=env, capture_output=True, text=True).stdout

    def style():
        return json.loads(bar("state"))["style"]

    for raw, want in (("dynamic", "dynamic"), ("pills", "pills"), ("notch", "notch"), ("islands", "islands"),
                      ("floating", "floating"), ("flow", "flow"), ("google", "dynamic"), ("flat", "flow")):
        json.dump({"style": raw, "v": 2}, open(cfg, "w"))
        a = style()
        bar("set", "opacity", "0.8")
        b = style()
        bar("migrate")
        c = style()
        ok(a == b == c == want, "%s stays %s after set and migrate" % (raw, want), "%s %s %s" % (a, b, c))
    json.dump({"v": 2}, open(cfg, "w"))
    ok(style() == "flow", "no style in bar.json: Flow")
    ok('bc.style === undefined || bc.style === "" ? "flow"' in open(ROOT + "/quickshell/rice-desktop/Bar.qml").read(),
       "the bar itself opens in Flow only when bar.json has no style")
    ok(json.loads(bar("state"))["island_panel"] == "narrow", "old configs keep the narrow island panel")
    bar("set", "island_panel", "wide")
    bar("migrate")
    ok(json.loads(bar("state"))["island_panel"] == "wide", "wide island panel survives migration")
    bar("set", "island_panel", "narrow")
    ok(json.loads(bar("state"))["island_panel"] == "narrow", "switching back restores the narrow layout")
    ok(json.loads(bar("state"))["tray_layout"] == "icons", "old configs keep icons in the bar")
    bar("set", "tray_layout", "menu")
    bar("migrate")
    ok(json.loads(bar("state"))["tray_layout"] == "menu", "the tray menu survives migration")
    bar("set", "tray_layout", "icons")
    ok(json.loads(bar("state"))["tray_layout"] == "icons", "switching back restores tray icons")
print("1..%d" % n)
