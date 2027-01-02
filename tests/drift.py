#!/usr/bin/env python3
"""DriftWM (rice-drift): its config is whole TOML, your user.toml wins and a broken one is left out, the nine places are the workspaces,
a place the view only flies past is not where you are, and the windows are where they are on the screen."""
import importlib.machinery
import importlib.util
import json
import os
import shutil
import sys
import tempfile
import tomllib

sys.dont_write_bytecode = True
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
home = tempfile.mkdtemp()
os.environ["HOME"] = home
for k in ("XDG_CONFIG_HOME", "DRIFTWM_SOCKET", "HYPRLAND_INSTANCE_SIGNATURE", "NIRI_SOCKET", "MANGO_INSTANCE_SIGNATURE", "SWAYSOCK"):
    os.environ.pop(k, None)
os.environ["XDG_CURRENT_DESKTOP"] = "test"
os.environ["XDG_RUNTIME_DIR"] = home + "/run"
os.makedirs(home + "/.local/bin")
os.makedirs(home + "/.config/rice")
for b in os.listdir(root + "/bin"):
    if os.path.isfile(root + "/bin/" + b):
        os.symlink(root + "/bin/" + b, home + "/.local/bin/" + b)
fake = home + "/fake"
os.makedirs(fake)
os.environ["PATH"] = fake + ":" + os.environ["PATH"]
# a stand-in: --check-config takes what is TOML and names only tables it knows
with open(fake + "/driftwm", "w") as fh:
    fh.write('''#!/usr/bin/env python3
import sys, tomllib
if "--version" in sys.argv: print("driftwm 0.25.0"); sys.exit(0)
d = tomllib.load(open(sys.argv[sys.argv.index("--config") + 1], "rb"))
known = {"mod_key", "focus_follows_mouse", "window_placement", "autostart", "env", "input", "cursor", "navigation", "snap", "decorations", "effects", "output", "background", "bindings",
         "keybindings", "gestures", "outputs", "window_rules", "layer_rules"}
bad = [k for k in d if k not in known]
if bad: print("unknown field", bad); sys.exit(1)
''')
os.chmod(fake + "/driftwm", 0o755)
n = [0]


def ok(c, what):
    if not c:
        sys.exit("not ok: " + what)
    n[0] += 1
    print("ok %d - %s" % (n[0], what))


loader = importlib.machinery.SourceFileLoader("rice_drift", root + "/bin/rice-drift")
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("rice_drift", loader))
loader.exec_module(m)
try:
    json.dump({"opts": {"general.gaps_in": 7, "general.border_size": 3, "decoration.rounding": 14}, "kbd": {"layouts": "pl,us", "options": "grp:alt_shift_toggle"},
               "monitors": {"DP-1": {"mode": "2560x1440@143.97", "position": "0x0", "scale": 1.25}}, "binds": [{"keys": "SUPER + B", "cmd": "say \"hi\" 'there'"}]}, open(home + "/.config/rice/hypr.json", "w"))
    d = tomllib.loads(m.build())
    ok(d["snap"]["gap"] == 14 and d["decorations"]["border_width"] == 3 and d["decorations"]["corner_radius"] == 14, "gaps, borders and corners are your settings")
    ok(d["input"]["keyboard"]["layout"] == "pl,us" and d["input"]["keyboard"]["options"] == "grp:alt_shift_toggle", "the keyboard too")
    ok(d["output"]["outline"]["thickness"] == 0, "no lines of the other monitor over the wallpaper")
    ok(d["decorations"]["blur"] is False and {"blur": True, "title": "Rice Settings"} in [{k: v for k, v in r.items() if k in ("title", "blur")} for r in d["window_rules"]], "blur only behind what is see-through")
    o = d["outputs"][0]
    ok(o["name"] == "DP-1" and o["mode"] == "2560x1440@144" and o["scale"] == 1.25 and o["position"] == [0, 0], "and the screen")
    k = d["keybindings"]
    ok(k["mod+1"] == "go-to-bookmark 1" and k["mod+shift+9"] == "move-to-bookmark 9" and "mod+shift+0" not in k, "nine places on the number keys")
    ok(any(v.endswith("/rice-drift run 0") for v in k.values()), "a command of your own goes through a number: no quotes to lose")
    ok(all(not v.startswith("exec hypr") and "swaymsg" not in v for v in k.values()), "no key speaks with another window manager")
    b = d["navigation"]["bookmarks"]
    ok(sorted(b, key=int) == [str(i) for i in range(1, 10)] and b["2"][0] > 2560 and b["3"][0] == 2 * b["2"][0], "the places are more than your screen apart, in a row")
    ok(all(os.path.exists(home + "/.local/bin/" + os.path.basename(a.split()[0])) for a in d["autostart"] if a.startswith(home)), "every script it starts is there")
    ok(d["background"]["type"] == "none", "the wallpaper is the shell's")

    ok(m.apply() is True and tomllib.load(open(m.OUT, "rb"))["mod_key"] == "super", "the config is written")
    with open(m.USER, "w") as fh:
        fh.write('focus_follows_mouse = true\nautostart = ["mine"]\n[keybindings]\n"mod+1" = "exec firefox"\n"super+q" = "none"\n[snap]\ngap = 99.0\n[[window_rules]]\napp_id = "x"\n')
    m.apply()
    d = tomllib.load(open(m.OUT, "rb"))
    ok(d["focus_follows_mouse"] is True and d["snap"]["gap"] == 99 and d["snap"]["outer_gap"] >= 0, "user.toml wins, the rest stays")
    ok(d["keybindings"]["mod+1"] == "exec firefox" and "mod+q" not in d["keybindings"], "a key you gave away is yours, however you write it")
    ok(d["autostart"][-1] == "mine" and len(d["autostart"]) > 5 and d["window_rules"][-1] == {"app_id": "x"}, "your lists are put behind the shell's")
    open(m.USER, "w").write("this is = = not toml\n")
    m.apply()
    ok("user.toml is left out" in open(m.OUT).read() and tomllib.load(open(m.OUT, "rb"))["snap"]["gap"] == 14, "a broken user.toml is left out, and the config works")
    open(m.USER, "w").write("nonsense_option = 1\n")
    m.apply()
    ok("nonsense_option" not in tomllib.load(open(m.OUT, "rb")), "one DriftWM refuses is left out too")
    open(m.USER, "w").write("")
    os.remove(m.OUT)
    open(m.OUT, "w").write("# mine\nmod_key = \"alt\"\n")
    m.apply()
    ok("mod_key = \"alt\"" in open(m.OUT + ".before-darkshadow").read(), "a config of your own is kept")

    t = {"a": 1, "b": [1.5, "x\"y"], "c": {"d e": True, "f": {"g": []}}, "h": [{"i": "ż"}, {"i": 2}]}
    ok(tomllib.loads("\n".join(m.toml(t))) == t, "what it writes reads back the same")

    marks = {str(i): [(i - 1) * 3000, 0] for i in range(1, 10)}
    st = {"outputs": [{"name": "A", "camera": [0, 0], "zoom": 1, "size": [1920, 1080], "active": True}, {"name": "B", "camera": [6000, 0], "zoom": 0.5, "size": [1920, 1080], "active": False}],
          "windows": [{"id": 1, "app_id": "a", "title": "near one", "position": [100, 0], "size": [1800, 1000], "is_focused": True, "is_widget": False},
                      {"id": 2, "app_id": "b", "title": "near three", "position": [5800, 200], "size": [400, 300], "is_focused": False, "is_widget": False},
                      {"id": 3, "app_id": "c", "title": "a widget", "position": [0, 0], "size": [10, 10], "is_widget": True}],
          "fullscreen": [{"id": 4, "app_id": "d", "title": "film", "output": "B"}], "pinned": []}
    s = m.words(st, marks)
    act = {w["output"]: w["idx"] for w in s["ws"] if w["is_active"]}
    ok(act == {"A": 1, "B": 3} and [w["id"] for w in s["ws"] if w["is_focused"]] == ["A:1"], "every screen shows a place of its own")
    w = {x["id"]: x for x in s["win"]}
    ok(w[1]["workspace_id"] == "A:1" and "B:1" in w[1]["also"] and w[2]["workspace_id"] == "A:3" and 3 not in w, "a window belongs to the nearest place, widgets to none")
    ok(not w[1]["is_floating"] and w[2]["is_floating"], "a small window counts as loose")
    ok(w[4]["fullscreen"] and w[4]["workspace_id"] == "B:3", "a fullscreen window is where its screen is")
    m.randr = lambda: {"A": (0, 0, 60, 1), "B": (1920, 0, 60, 1)}
    m.boxes(s, st)
    ok((w[1]["x"], w[1]["y"], w[1]["w"], w[1]["h"]) == (160, 40, 1800, 1000) and w[1]["visible"] and not w[2]["visible"], "where a window is on its screen")

    held = {}
    seen = []
    for x in (0, 500, 1600, 2900, 4300, 5600, 5950, 5999, 6000):
        st["outputs"][0]["camera"] = [x, 0]
        seen += [q["idx"] for q in m.words(st, marks, held=held)["ws"] if q["is_active"] and q["output"] == "A"]
    ok(2 not in seen and seen[0] == 1 and seen[-1] == 3, "flying from 1 to 3 does not say 2")
    ok(m.keys("SUPER + CTRL + Return") == "mod+ctrl+return" and m.keys("SUPER + mouse_up") is None and m.same("Super+Shift+A") == m.same("mod+shift+a"), "keys by their names there")
    print("\n%d checks passed" % n[0])
finally:
    shutil.rmtree(home, ignore_errors=True)
