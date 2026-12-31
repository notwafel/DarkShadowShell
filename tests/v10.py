#!/usr/bin/env python3
"""V10: modes (what they change comes back, but not what you changed yourself), undo of settings, startup apps, the Workshop, the
calculator"""
import importlib.machinery
import importlib.util
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = str(pathlib.Path(__file__).resolve().parents[1])
sys.dont_write_bytecode = True
H = tempfile.mkdtemp(prefix="v10-")
R = H + "/.config/rice"
B = H + "/.local/bin"
os.makedirs(R)
os.makedirs(B)
os.environ.update(HOME=H, XDG_STATE_HOME=H + "/state", XDG_DATA_HOME=H + "/data", XDG_DATA_DIRS=H + "/none", XDG_RUNTIME_DIR=H + "/run")
os.makedirs(H + "/run")
n = bad = 0


def ok(c, what, more=""):
    global n, bad
    n += 1
    bad += not c
    print("%sok %d - %s%s" % ("" if c else "not ", n, what, "" if c else ": " + str(more)))


def put(p, t):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(t if isinstance(t, str) else json.dumps(t))


def load(name):
    l = importlib.machinery.SourceFileLoader(name.replace("-", "_"), ROOT + "/bin/" + name)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader(l.name, l))
    l.exec_module(m)
    return m


# ---------------- modes: the switches are a file here ----------------
sw = {"dnd": False, "awake": False, "nightlight": False, "gaming": False, "power": "balanced", "bar_hide": False, "dock_hide": False, "quiet": False, "volume": 70, "look": "darkshadow"}
m = load("rice-modes")
m.get = lambda k: sw.get(k)
m.put = lambda k, v: sw.__setitem__(k, v)
real = m.run
m.run = lambda a, t=20: sw.__setitem__("look", a[2]) if a[:2] == ["rice-theme", "apply"] else sw.__setitem__("look", "darkshadow") if a[:2] == ["rice-theme", "back"] else ""
first = dict(sw)
c = m.load()
ok([x["key"] for x in c["modes"]] == ["work", "game", "movie", "night"], "the four that come with it")
m.change(c, m.find(c, "movie"), "hand")
ok(sw["dnd"] and sw["awake"] and sw["bar_hide"] and sw["dock_hide"] and sw["quiet"], "Movie switches its things", sw)
m.change(c, m.find(c, "night"), "hand")
ok(sw["nightlight"] and sw["dnd"] and not sw["awake"] and not sw["bar_hide"] and sw["power"] == "power-saver", "straight to Night: what Movie did is gone", sw)
m.change(c, None, "")
ok(sw == first, "ending it: everything as before", sw)
m.change(c, m.find(c, "work"), "hand")
sw["dnd"] = False                                    # you, while it is on
m.change(c, None, "")
ok(sw == first, "what you changed back yourself stays", sw)
sw["dnd"] = True
m.change(c, m.find(c, "work"), "hand")
m.change(c, None, "")
ok(sw["dnd"] is True, "what was on before stays on")
sw["dnd"] = False
sw["power"] = None                                   # a computer without power modes
m.change(c, m.find(c, "game"), "hand")
ok(sw["power"] is None and sw["gaming"], "what this computer does not have is left alone")
m.change(c, None, "")
sw["power"] = "balanced"
mine = m.clean({"key": "a", "name": "  Reading  ", "icon": "x y", "shape": "?", "acts": {"look": "nord", "volume": 900, "dnd": "yes", "evil": 1}, "auto": {"from": "9:05", "to": "25:00", "days": [6, 0, 9, True], "apps": ["  mpv "]}})
ok(mine["name"] == "Reading" and mine["icon"] == "tune" and mine["acts"] == {"look": "nord", "volume": 100} and mine["auto"] == {"from": "09:05", "to": "", "days": [0, 6], "apps": ["mpv"]}, "a mode keeps only what makes sense", mine)
m.change(c, mine, "hand")
ok(sw["look"] == "nord" and sw["volume"] == 100, "a look and the volume")
m.change(c, None, "")
ok(sw == first, "... and back", sw)
T = lambda s: time.strptime(s, "%Y-%m-%d %H:%M")     # 2026-12-28 is a Monday
late = {"from": "22:00", "to": "06:00", "days": [0], "apps": []}
ok(m.in_time(late, T("2026-12-28 23:00")) and m.in_time(late, T("2026-12-29 05:59")) and not m.in_time(late, T("2026-12-29 06:00")) and not m.in_time(late, T("2026-12-29 23:00"))
   and not m.in_time(late, T("2026-12-28 05:00")), "over midnight the day it began on counts")
ok(m.is_open(["steam"], ["steam_app_730"]) and m.is_open(["Firefox"], ["org.mozilla.firefox"]) and not m.is_open(["code"], ["barcode", "codeblocks"]), "an app by the name of its window")
c["modes"][3]["auto"].update({"from": "22:00", "to": "06:00"})
c["modes"][2]["auto"]["apps"] = ["mpv"]
m.jwrite(m.CFG, c)
night, day = T("2026-12-28 23:00"), T("2026-12-28 12:00")
m.check(night, [])
ok(m.now()["key"] == "night" and m.now()["by"] == "time", "it starts by the clock")
m.check(night, ["mpv"])
ok(m.now()["key"] == "movie", "an open app goes before the clock")
m.check(night, [])
ok(m.now()["key"] == "night", "... and then the clock again")
m.due = (lambda f: lambda cc, t=None, wins=None: f(cc, t or night, wins if wins is not None else []))(m.due)
m.end(m.load())
m.check(night, [])
ok(m.now() is None and sw == first, "ended by hand: it does not come right back", sw)
m.check(day, [])
m.check(night, [])
ok(m.now() is not None, "the next evening it does")
m.check(day, [])
ok(m.now() is None and sw == first, "and it ends by itself", sw)
m.change(m.load(), m.find(m.load(), "work"), "hand")
m.check(night, ["mpv"])
ok(m.now()["key"] == "work", "one you started by hand is never changed")
m.change(m.load(), None, "")
os.remove(m.NOW)

# ---------------- undo of settings ----------------
ch = load("rice-changes")
put(R + "/bar.json", {"style": "flow", "opacity": 0.7, "layout": {"left": ["a"], "right": []}})
put(R + "/keys.conf", "launcher=SUPER + R\n")
ch.look()
ok(ch.jread(ch.LOG, []) == [], "the first look only learns")


def edit(**kw):
    j = json.load(open(R + "/bar.json"))
    j.update(kw)
    time.sleep(0.01)
    put(R + "/bar.json", j)
    ch.look()
    return ch.jread(ch.LOG, [])


l = edit(style="notch")
ok(len(l) == 1 and l[0]["l"][0]["was"] == "flow", "a change is remembered", l)
l = edit(opacity=0.5)
l = edit(opacity=0.4)
ok(len(l) == 2 and l[0]["l"][0]["was"] == 0.7 and l[0]["l"][0]["now"] == 0.4, "a slider is one change, from where it began", l)
l = edit(opacity=0.7)
ok(len(l) == 1, "back where it was: no change at all", l)
l = edit(extra=1)
ch.undo(l[0]["id"])
j = json.load(open(R + "/bar.json"))
ok("extra" not in j and j["style"] == "notch", "undo takes a new one away and leaves the rest", j)
l = ch.jread(ch.LOG, [])
ch.undo(l[0]["id"])
ok(json.load(open(R + "/bar.json"))["style"] == "flow" and ch.jread(ch.LOG, []) == [], "undo of the older one; undoing is no change itself")
put(R + "/bar.json", "{\"style\": ")
ch.look()
ok(True, "half a file does not stop it")
put(R + "/bar.json", {"style": "pills"})
d = os.listdir(ch.DAYS)
ch.go_day(d[0])
ok(json.load(open(R + "/bar.json"))["style"] == "flow" and len(os.listdir(ch.DAYS)) == 2, "a whole day back, and today is kept", os.listdir(ch.DAYS))

# ---------------- startup ----------------
put(H + "/data/applications/one.desktop", "[Desktop Entry]\nType=Application\nName=One\nExec=touch %s/started-one %%U\nMimeType=application/pdf;\n" % H)
put(H + "/data/applications/two.desktop", "[Desktop Entry]\nType=Application\nName=Two\nExec=\"%s/my prog\" --name %%c 100%%%%\nNoDisplay=true\n[Desktop Action x]\nExec=no\n" % H)
s = load("rice-startup")
a = s.apps()
ok(set(a) == {"one", "two"} and s.command(a["two"]) == [H + "/my prog", "--name", "Two", "100%"] and s.command(a["one"]) == ["touch", H + "/started-one"], "what an entry starts, without its places for files", [s.command(x) for x in a.values()])
s.main(["add", "one"])
s.main(["add", "one"])
s.main(["add", "gone"])
s.main(["hide", "two"])
ok([x["id"] for x in s.jread()["starts"]] == ["one", "gone"] and s.jread()["hidden"] == ["two"], "added once, hidden")
s.run()
time.sleep(0.8)
ok(os.path.exists(H + "/started-one"), "it starts (and one that is gone is skipped)")
os.remove(H + "/started-one")
s.run()
time.sleep(0.4)
ok(not os.path.exists(H + "/started-one"), "once per login")

# ---------------- the Workshop ----------------
w = load("rice-workshop")
lib = H + "/disk/SteamLibrary"
put(H + "/.local/share/Steam/steamapps/libraryfolders.vdf", '"libraryfolders"\n{\n "0" { "path" "%s" }\n}\n' % lib)
W = lib + "/steamapps/workshop/content/431960/"
for i, j in (("111111", {"type": "Video", "file": "a.mp4", "title": "V", "preview": "p.gif"}), ("222222", {"type": "scene", "file": "scene.pkg", "title": "S"}), ("333333", {"type": "video", "file": "../../../../out.mp4", "title": "out"}), ("444444", {"type": "application", "file": "x.exe", "title": "exe"})):
    put(W + i + "/project.json", j)
put(W + "111111/a.mp4", "xxxx")
put(H + "/disk/out.mp4", "x")
out = json.loads(subprocess.run([sys.executable, ROOT + "/bin/rice-workshop", "list"], capture_output=True, text=True, env=dict(os.environ, PATH="/usr/bin:/bin")).stdout)
ok([x["id"] for x in out["items"]] == ["111111", "222222"] and out["items"][0]["path"].endswith("/a.mp4"), "Steam's folder on another disk; a video outside its folder and programs stay out", out)
page = ('<a href="https://steamcommunity.com/sharedfiles/filedetails/?id=123456789"><img src="https://images.steamusercontent.com/ugc/1/A/?imw=200&amp;b=1"></a>'
        '<div class="workshopItemTitle ellipsis">Rain &amp; light</div><a href="/sharedfiles/filedetails/?id=123456789">x</a><a href="/sharedfiles/filedetails/?id=99999999">no picture</a>')
ok(w.parse(page) == [{"id": "123456789", "name": "Rain & light", "pic": "https://images.steamusercontent.com/ugc/1/A/?imw=200&b=1"}], "the Workshop's page", w.parse(page))
try:
    w.fetch("https://evil.example/ugc/1", 10)
    ok(False, "pictures only from Steam")
except ValueError:
    ok(True, "pictures only from Steam")
wa = load("rice-walls")
ok(wa.scene(W + "222222/project.json") == "scene" and wa.workshop_file(W + "111111/project.json").endswith("/a.mp4") and wa.workshop_file(W + "333333/project.json") == "" and wa.workshop_file(W + "444444/project.json") == "", "what rice-walls plays of it")

# ---------------- mute, mouse ----------------
e = load("rice-ease")
e.main(["mute", "Discord"])
e.main(["mute", "discord"])
ok(e.load()["muted"] == ["discord"], "an app is muted once, in any case")
e.main(["mouse", "5", "launcher"])
ok(open(R + "/mouse.conf").read() == "mouse:276=launcher\n", "a side button")
try:
    e.main(["mouse", "4", "x; rm -rf"])
    ok(False, "only actions")
except SystemExit:
    ok(True, "only actions")

# ---------------- the calculator ----------------
if shutil.which("node"):
    js = ROOT + "/quickshell/rice-desktop/calc.js"
    t = {"2+2*3": 8, "2(3+4)": 14, "200+10%": 220, "50%*80": 40, "2^3^2": 512, "-2^2": -4, "sin(30)": 0.5, "5!": 120, "1/0": None, "3+": None, "(1+2": 3, "1,5*2": 3, "tan(90)": None, "alert(1)": None, "0.1+0.2": 0.3}
    r = subprocess.run(["node", "-e", 'const s=require("fs").readFileSync(%s,"utf8").replace(".pragma library","");const c=new Function(s+";return calc")();console.log(JSON.stringify(%s.map(e=>c(e,true,0))))' % (json.dumps(js), json.dumps(list(t)))], capture_output=True, text=True)
    got = json.loads(r.stdout or "[]")
    wrong = [(k, g) for (k, v), g in zip(t.items(), got) if (g is None) != (v is None) or v is not None and abs(g - v) > 1e-9]
    ok(len(got) == len(t) and not wrong, "the calculator", wrong or r.stderr[-300:])
print("1..%d" % n)
shutil.rmtree(H, ignore_errors=True)
sys.exit(1 if bad else 0)
