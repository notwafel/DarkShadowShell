#!/usr/bin/env python3
"""sway (rice-sway): its config is whole, every key is there once, an option this sway does not know is left out and nothing else, SwayFX
gets its effects and plain sway none, your user.conf comes last, and the windows are told the way the shell expects them."""
import importlib.machinery
import importlib.util
import json
import os
import re
import shutil
import sys
import tempfile

sys.dont_write_bytecode = True
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
home = tempfile.mkdtemp()
os.environ["HOME"] = home
for k in ("XDG_CONFIG_HOME", "HYPRLAND_INSTANCE_SIGNATURE", "NIRI_SOCKET", "MANGO_INSTANCE_SIGNATURE", "SWAYSOCK", "RICE_SWAY_VERSION"):
    os.environ.pop(k, None)
os.environ["XDG_CURRENT_DESKTOP"] = "test"
os.makedirs(home + "/.local/bin")
os.makedirs(home + "/.config/rice")
for b in os.listdir(root + "/bin"):
    if os.path.isfile(root + "/bin/" + b):
        os.symlink(root + "/bin/" + b, home + "/.local/bin/" + b)
fake = home + "/fake"
os.makedirs(fake)
os.environ["PATH"] = fake + ":" + os.environ["PATH"]
n = [0]


def ok(c, what):
    if not c:
        sys.exit("not ok: " + what)
    n[0] += 1
    print("ok %d - %s" % (n[0], what))


def sway(version, unknown="nothing_at_all"):
    """a sway of that version: --validate complains about the lines it does not know, like the real one"""
    with open(fake + "/sway", "w") as fh:
        fh.write('''#!/usr/bin/env python3
import re, sys
if "--version" in sys.argv: print(%r); sys.exit(0)
f = sys.argv[sys.argv.index("-c") + 1]; bad = 0
for i, l in enumerate(open(f), 1):
    if re.match(r"\\s*(%s)\\b", l):
        bad = 1; print("Error on line %%d (%%s): Unknown/invalid command" %% (i, l.strip()))
sys.exit(bad)
''' % (version, unknown))
    os.chmod(fake + "/sway", 0o755)


def load():
    loader = importlib.machinery.SourceFileLoader("rice_sway", root + "/bin/rice-sway")
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader("rice_sway", loader))
    loader.exec_module(m)
    return m


def keys(text):
    return ["+".join(sorted(x.lower().split("+"))) for x in re.findall(r"(?m)^\s*bindsym (?:--\S+ )*(\S+) ", text)]


try:
    json.dump({"opts": {"general.gaps_in": 7, "general.border_size": 3, "decoration.rounding": 14, "decoration.shadow.enabled": True}, "kbd": {"layouts": "pl,us"},
               "monitors": {"DP-1": {"mode": "2560x1440@143.97", "position": "0x0", "scale": 1.25}}, "binds": [{"keys": "SUPER + B", "cmd": "say \"hi\" 'there'; $HOME"}]}, open(home + "/.config/rice/hypr.json", "w"))
    sway("sway version 1.12")
    m = load()
    ok(m.version() == ((1, 12, 0), False), "sway tells its version")
    t = m.build()
    k = keys(t)
    ok(len(k) > 80 and len(k) == len(set(k)), "every key is there once (%d)" % len(k))
    ok("gaps inner 14" in t and re.search(r"border pixel 3", t) and "xkb_layout" in t, "gaps, borders and the keyboard are your settings")
    ok(re.search(r"output .?DP-1.? .*2560x1440", t) and "scale 1.25" in t, "and the screen")
    ok("corner_radius" not in t and "blur" not in t.replace("rice-blur", ""), "plain sway is not asked for effects it does not have")
    ok("say" not in "".join(x for x in t.split("\n") if x.strip().startswith("bind")), "a command of your own goes through a number: no quotes to lose")
    ok(all(os.path.exists(home + "/.local/bin/" + os.path.basename(x)) for x in re.findall(re.escape(home) + r"/\.local/bin/[\w-]+", t)), "every script it starts is there")
    ok(t.rstrip().split("\n")[-1].startswith("include") and "user.conf" in t.rstrip().split("\n")[-1], "your own file is read last")

    sway("swayfx version 0.6 (based on sway 1.12.0)")
    f = load()
    ok(f.version() == ((1, 12, 0), True) and f.fancy(), "SwayFX is told from sway")
    t = f.build()
    ok("corner_radius 14" in t and "shadows enable" in t and "blur enable" in t and 'layer_effects "rice-' in t, "SwayFX gets corners, shadows and blur")

    sway("swayfx version 0.5 (based on sway 1.11)", "blur_xray")
    f = load()
    f.apply(force=True)
    t = open(f.OUT).read()
    ok("# (not in this sway) blur_xray" in t and re.search(r"(?m)^corner_radius 14", t), "what an older one does not know is left out, and only that")
    open(f.OUT, "w").write("# mine\nset $mod Mod1\n")
    f.apply()
    ok("set $mod Mod1" in open(f.OUT + ".before-darkshadow").read() and os.path.exists(f.USER), "a config of your own is kept")

    leaf = lambda i, name, **kw: dict({"id": i, "type": "con", "name": name, "app_id": "a%d" % i, "pid": 9, "rect": {"x": 1, "y": 2, "width": 3, "height": 4}, "nodes": [], "floating_nodes": [], "marks": []}, **kw)
    tree = {"id": 1, "type": "root", "nodes": [
        {"id": 2, "type": "output", "name": "__i3", "nodes": [{"id": 3, "type": "workspace", "name": "__i3_scratch", "nodes": [], "floating_nodes": [leaf(20, "put away", type="floating_con", marks=["rice_min_20_0"]), leaf(21, "scratch", type="floating_con")]}]},
        {"id": 4, "type": "output", "name": "DP-1", "nodes": [{"id": 5, "type": "workspace", "name": "1", "nodes": [
            leaf(10, "left", focused=True), {"id": 6, "type": "con", "layout": "tabbed", "nodes": [leaf(11, "tab one"), leaf(12, "tab two", visible=False)], "floating_nodes": []}], "floating_nodes": [leaf(13, "loose", type="floating_con")]}]}]}
    w = {x["id"]: x for x in m.windows(tree)}
    ok(sorted(w) == [10, 11, 12, 13, 20, 21], "every window is found, no folder of windows")
    ok(w[20]["minimized"] and not w[21]["minimized"] and w[20]["workspace_id"] is None, "a minimized one is not one you put on the scratchpad yourself")
    ok(w[10]["is_focused"] and w[10]["workspace_id"] == 5 and w[10]["output"] == "DP-1" and not w[10]["is_floating"] and w[13]["is_floating"], "where each of them is")
    ok(not w[12]["visible"] and w[11]["stack"] and not w[10]["stack"], "behind a tab, and in a stack")
    ok(m.keys("SUPER + CTRL + Return") and m.keys("nonsense + Q") is None, "keys by their names there")
    print("\n%d checks passed" % n[0])
finally:
    shutil.rmtree(home, ignore_errors=True)
