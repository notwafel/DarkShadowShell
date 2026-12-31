#!/usr/bin/env python3
"""A wallpaper for each screen (rice-walls set FILE --on SCREEN): which screen gets which picture, what stays, what comes
back after a login, and that a live wallpaper on one screen leaves the other one alone. Pretend awww and mpvpaper."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOL = ROOT + "/bin/rice-walls"
H = tempfile.mkdtemp()
W = H + "/Pictures/Wallpapers"
for d in (W, H + "/bin", H + "/run", H + "/.config/rice", H + "/.config/quickshell/hyprquickpaper", H + "/.local/bin"):
    os.makedirs(d)
for n in "abcde":
    open(W + "/" + n + ".jpg", "w").write(n)
for n in "vw":
    open(W + "/" + n + ".mp4", "w").write(n)
shutil.copy(ROOT + "/quickshell/hyprquickpaper/commands.sh", H + "/.config/quickshell/hyprquickpaper/")
shutil.copy(TOOL, H + "/.local/bin/rice-walls")
MARK = "screens-walls-" + str(os.getpid())


def tool(name, text):
    open(H + "/bin/" + name, "w").write(text)
    os.chmod(H + "/bin/" + name, 0o755)


# awww: a file for each screen says what it shows. The second form of "query" is the one with a name in front
tool("awww", '''#!/usr/bin/env python3
import json, os, sys
P = %r
s = json.load(open(P)); a = sys.argv[1:]
if a[0] == "query":
    for n, p in s.items(): print((": " if len(s) > 2 else "") + n + ": 1920x1080, scale: 1, currently displaying: " + ("image: " + p if p else "color: 000000"))
else:
    on = a[a.index("--outputs") + 1].split(",") if "--outputs" in a else list(s)
    for n in on: s[n] = a[1]
    json.dump(s, open(P, "w"))
''' % (H + "/shown"))
tool("mpvpaper", '#!/bin/bash\nexec -a "mpvpaper $* ' + MARK + '" sleep 120\n')
tool("ffmpeg", '#!/bin/bash\nfor f; do :; done\necho x > "$f"\n')
for t in ("magick", "convert", "matugen", "notify-send", "rice-running"):
    tool(t, "#!/bin/sh\nexit 1\n")
env = dict(os.environ, HOME=H, PATH=H + "/bin:" + os.environ["PATH"], XDG_RUNTIME_DIR=H + "/run", WALLPAPER_DIR="")
env.pop("HYPRLAND_INSTANCE_SIGNATURE", None)


def ok(c, what):
    print(("ok    " if c else "FAIL  ") + what)
    if not c:
        print("      ", shown(), conf(), videos())
        end()
        raise SystemExit(1)


def end():
    subprocess.run(["pkill", "-9", "-f", MARK])
    shutil.rmtree(H, ignore_errors=True)


def run(*a, code=0):
    p = subprocess.run(["python3", TOOL, *a], env=env, capture_output=True, text=True, timeout=30)
    if code is not None and p.returncode != code:
        print(p.stdout, p.stderr)
        end()
        raise SystemExit("rice-walls " + " ".join(a) + " gave " + str(p.returncode))
    time.sleep(0.15)
    return p


def plug(**k):
    json.dump({n.replace("_", "-"): p for n, p in k.items()}, open(H + "/shown", "w"))


def shown():
    return {n: os.path.basename(p) for n, p in json.load(open(H + "/shown")).items()}


def conf():
    return {n: os.path.basename(p) for n, p in json.load(open(H + "/.config/rice/wallpapers.json")).get("screens", {}).items()}


def videos():
    """[(where, what)] that play"""
    out = []
    for l in subprocess.run(["pgrep", "-af", MARK], capture_output=True, text=True).stdout.splitlines():
        if " mpvpaper " in l:
            w = l.split(" " + MARK)[0].split()
            out.append((w[-2], os.path.basename(w[-1])))
    return sorted(out)


def now():
    return os.path.basename(open(H + "/.cache/hyprquickpaper-current").read().strip())


try:
    plug(DP_1="", HDMI_A_1="")
    run("set", W + "/a.jpg")
    ok(shown() == {"DP-1": "a.jpg", "HDMI-A-1": "a.jpg"}, "one wallpaper is on both screens")
    run("set", W + "/b.jpg", "--on", "HDMI-A-1")
    ok(shown() == {"DP-1": "a.jpg", "HDMI-A-1": "b.jpg"} and now() == "a.jpg", "the second screen gets its own, the colors stay with the main one")
    run("set", W + "/c.jpg")
    ok(shown() == {"DP-1": "c.jpg", "HDMI-A-1": "b.jpg"} and now() == "c.jpg", "a new wallpaper leaves the second screen alone")
    s = json.loads(run("screens").stdout)
    ok([(x["name"], x["main"], x["own"], os.path.basename(x["current"])) for x in s] == [("DP-1", True, False, "c.jpg"), ("HDMI-A-1", False, True, "b.jpg")], "the pickers are told what each screen shows")
    ok(json.loads(run("list").stdout)["screens"] == s, "the list of wallpapers says it too")
    run("set", W + "/d.jpg", "--on", "all")
    ok(shown() == {"DP-1": "d.jpg", "HDMI-A-1": "d.jpg"} and conf() == {}, "all: every screen has the same one again")
    run("set", W + "/e.jpg", "--on", "DP-1")
    ok(shown() == {"DP-1": "e.jpg", "HDMI-A-1": "d.jpg"} and conf() == {"HDMI-A-1": "d.jpg"} and now() == "e.jpg", "only the main one: the second keeps what it had")
    ok(run("set", W + "/a.jpg", "--on", "DP-9", code=None).returncode != 0 and shown()["DP-1"] == "e.jpg", "a screen that is not there: nothing changes")
    ok(run("set", W + "/a.jpg", "--no", "DP-1", code=None).returncode != 0 and shown()["DP-1"] == "e.jpg", "a mistyped option: nothing changes")

    # the main screen is the one you chose in Settings
    json.dump({"main": "HDMI-A-1"}, open(H + "/.config/rice/screens.json", "w"))
    run("set", W + "/a.jpg", "--on", "all")
    run("set", W + "/b.jpg", "--on", "HDMI-A-1")
    ok(shown() == {"DP-1": "a.jpg", "HDMI-A-1": "b.jpg"} and now() == "b.jpg", "with another main screen the colors follow that one")
    os.remove(H + "/.config/rice/screens.json")

    # plugged in again, a new login, a third screen
    run("set", W + "/a.jpg", "--on", "all")
    run("set", W + "/b.jpg", "--on", "HDMI-A-1")
    plug(DP_1=W + "/a.jpg")
    run("set", W + "/c.jpg")
    ok(shown() == {"DP-1": "c.jpg"} and conf() == {"HDMI-A-1": "b.jpg"}, "unplugged: the main one changes, the other is remembered")
    plug(DP_1=W + "/c.jpg", HDMI_A_1="", DP_2="")
    run("screens", "fix")
    ok(shown() == {"DP-1": "c.jpg", "HDMI-A-1": "b.jpg", "DP-2": "c.jpg"}, "plugged in: its own is back, a new screen gets the wallpaper")
    run("start")
    ok(shown() == {"DP-1": "c.jpg", "HDMI-A-1": "b.jpg", "DP-2": "c.jpg"}, "login keeps the saved wallpaper on each screen")
    run("login-random", "on")
    run("start")
    ok(shown()["HDMI-A-1"] == "b.jpg" and shown()["DP-1"] == shown()["DP-2"] != "c.jpg", "a different wallpaper at login: only where no screen has its own")

    # one screen, as most people have: nothing is different
    plug(eDP_1="")
    run("set", W + "/d.jpg")
    ok(shown() == {"eDP-1": "d.jpg"} and now() == "d.jpg", "one screen: as before")
    plug(HDMI_A_1="")
    run("set", W + "/d.jpg")
    ok(shown() == {"HDMI-A-1": "d.jpg"}, "only the second screen is there (a closed lid): it can be changed")

    # live wallpapers
    plug(DP_1="", HDMI_A_1="")
    run("set", W + "/a.jpg", "--on", "all")
    run("set", W + "/v.mp4", "--on", "HDMI-A-1")
    ok(videos() == [("HDMI-A-1", "v.mp4")] and shown()["DP-1"] == "a.jpg" and now() == "a.jpg", "a video on the second screen, the main one keeps its picture")
    run("set", W + "/b.jpg")
    ok(videos() == [("HDMI-A-1", "v.mp4")] and shown()["DP-1"] == "b.jpg", "a new picture does not stop it")
    run("set", W + "/w.mp4")
    ok(videos() == [("DP-1", "w.mp4"), ("HDMI-A-1", "v.mp4")], "two videos, each on its screen")
    run("set", W + "/c.jpg", "--on", "HDMI-A-1")
    ok(videos() == [("DP-1", "w.mp4")] and shown()["HDMI-A-1"] == "c.jpg", "a picture on the second one: only its video stops")
    run("set", W + "/w.mp4", "--on", "all")
    ok(videos() == [("ALL", "w.mp4")], "a video on every screen")
    run("set", W + "/a.jpg", "--on", "HDMI-A-1")
    ok(videos() == [("DP-1", "w.mp4")] and shown()["HDMI-A-1"] == "a.jpg", "it leaves the screen that gets its own picture")
    run("set", W + "/w.mp4", "--on", "all")
    run("set", W + "/a.jpg", "--on", "DP-1")
    ok(videos() == [("HDMI-A-1", "w.mp4")] and shown()["DP-1"] == "a.jpg", "only the main one gets a picture: the video stays on the other")
    subprocess.run(["pkill", "-f", MARK])
    run("start")
    ok(videos() == [("HDMI-A-1", "w.mp4")], "after a login it plays there again")
    # what moves over the wallpaper: the same names in the tool, the desktop and Settings, and nothing by default
    import re
    src = lambda f: open(ROOT + "/" + f).read()
    kinds = re.findall(r'"(\w+)"', re.search(r"^OVER = \((.*)\)", src("bin/rice-walls"), re.M).group(1))
    ok(kinds[0] == "off" and json.loads(run("state").stdout)["over"] == {"style": "off", "amount": 60}, "nothing moves over it until you say so")
    ok(re.findall(r'"(\w+)"', re.search(r"kinds: \[(.*?)\]", src("quickshell/rice-desktop/Walls.qml")).group(1)) == kinds[1:]
       and re.findall(r"(\w+): \d", re.search(r"property real style: \(\{(.*?)\}\)", src("quickshell/rice-desktop/Sky.qml")).group(1)) == kinds[1:]
       and all('["%s", ' % k in src("quickshell/rice-settings/WallpaperPage.qml") for k in kinds), "the desktop and Settings know every kind")
    for k in kinds[1:]:
        run("over", k)
    run("over", "amount", "140")
    ok(json.loads(run("state").stdout)["over"] == {"style": kinds[-1], "amount": 100}, "a kind and how much of it are kept")
    ok(run("over", "sharks", code=None).returncode != 0, "one that does not exist is refused")

    run("manage", "off")
    ok(videos() == [], "wallpapers off: no video is left")
finally:
    end()
