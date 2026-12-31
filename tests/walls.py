#!/usr/bin/env python3
"""rice-walls: the list comes at once while previews are still being made, then with previews, sizes and colors"""
import json
import importlib.machinery
import importlib.util
import os
import shutil
import subprocess
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOL = ROOT + "/bin/rice-walls"
n = 0


def ok(c, what):
    global n
    n += 1
    print(("ok" if c else "not ok"), n, "-", what)
    if not c:
        raise SystemExit(1)

loader = importlib.machinery.SourceFileLoader("rice_walls", TOOL)
walls = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(walls)
ok(walls.player_scope("mpvpaper -o title=rice-main-wallpaper ALL video.mp4") is False
   and walls.player_scope("mpvpaper -o title=rice-own-DP-2 DP-2 video.mp4") == "DP-2"
   and walls.player_scope("mpvpaper -o no-audio ALL user-video.mp4") is None,
   "only recognized shell players are managed")
legacy_opts = "loop panscan=1.0 hwdec=auto-safe {}profile=fast framedrop=vo load-scripts=no config=no no-audio"
ok(walls.player_scope("mpvpaper -p -o " + legacy_opts.format("") + " ALL clip.mp4") is False
   and walls.player_scope("/usr/bin/mpvpaper -p --fps 30 -o "
                          + legacy_opts.format("vo=dmabuf-wayland ") + " DP-1 clip.mp4") is False,
   "players from both older releases are recognized")
with tempfile.TemporaryDirectory() as state:
    previous = walls.DIR
    walls.DIR = state
    marker = os.path.join(state, "gaming-on")
    open(marker, "w").close()
    ok(walls.gaming_suspends_video(), "gaming suspends video wallpaper by default")
    with open(os.path.join(state, "effects.json"), "w") as config:
        json.dump({"keep_wallpaper": True}, config)
    ok(not walls.gaming_suspends_video(), "gaming can keep video wallpaper on by explicit choice")
    os.unlink(marker)
    ok(not walls.gaming_suspends_video(), "leaving gaming mode allows wallpaper playback again")
    walls.DIR = previous

stopped = set()
walls.mpv_jobs = lambda: [(1, False), (2, "DP-1"), (3, "DP-2")]
real_live_now = walls.live_now
walls.live_now = lambda: ""
walls.stop_live = lambda: stopped.add(False)
walls.stop_own = lambda name: stopped.add(name)
walls.reap_players({"screens": {"DP-1": "/missing.mp4"}}, {"DP-1": "", "DP-2": ""})
ok(stopped == {False, "DP-1", "DP-2"}, "static or missing wallpapers release stale video players")


with tempfile.TemporaryDirectory() as state:
    walls.LIVE = state + "/live"
    walls.LIVE_DIR = state + "/frames"
    walls.CONF = state + "/wallpapers.json"
    os.mkdir(walls.LIVE_DIR)
    video = state + "/video.mp4"
    replacement = state + "/still.png"
    with open(video, "wb") as file:
        file.write(b"\x00\x00\x00\x18ftypisom")
    still = walls.live_frame_path(video)
    for path in (still, replacement):
        with open(path, "wb") as file:
            file.write(b"\x89PNG\r\n\x1a\n")
    walls.live_now = real_live_now
    walls.mpv_jobs = lambda: [(1, False), (2, "DP-2")]
    walls.stop_live = lambda: stopped.add(False)
    walls.stop_own = lambda name: stopped.add(name)
    walls.main_screen = lambda _: "DP-1"
    with open(walls.LIVE, "w") as file:
        file.write(video)
    os.utime(walls.LIVE, (1, 1))
    config = {"screens": {"DP-2": video}}
    stopped.clear()
    walls.reap_players(config, {"DP-1": still, "DP-2": still})
    ok(stopped == set() and walls.live_now() == video, "a live wallpaper keeps playing over its own frame")
    walls.reap_players(config, {"DP-1": replacement, "DP-2": replacement})
    ok(stopped == {False, "DP-2"} and not os.path.exists(walls.LIVE) and config["screens"]["DP-2"] == replacement,
       "a changed picture clears stale video selections on both outputs")
    with open(video, "wb") as file:
        file.write(b"\x89PNG\r\n\x1a\n")
    ok(not walls.video_source(video), "a still image with the old video extension does not start mpvpaper")


with tempfile.TemporaryDirectory() as home:
    conf = os.path.join(home, ".config", "rice", "wallpapers.json")
    os.makedirs(os.path.dirname(conf))
    env = dict(os.environ, HOME=home)

    def wall_cli(*args):
        return subprocess.check_output(["python3", TOOL, *args], env=env, text=True)

    ok(json.loads(wall_cli("state"))["login_random"] is False, "a fresh install keeps the previous wallpaper at login")
    with open(conf, "w") as file:
        json.dump({"login_random": True, "transition": {"style": "fade"}}, file)
    old = json.loads(wall_cli("state"))
    ok(old["login_random"] is False and old["transition"]["style"] == "fade",
       "an update disables the old default shuffle and keeps other wallpaper settings")
    wall_cli("login-random", "on")
    ok(json.loads(wall_cli("state"))["login_random"] is True, "shuffle is still available as an opt-in")
    wall_cli("login-random", "off")
    ok(json.loads(wall_cli("state"))["login_random"] is False, "the login setting persists when re-enabled")


H = tempfile.mkdtemp()
W = H + "/Pictures/Wallpapers"
os.makedirs(W)
os.makedirs(H + "/bin")
for name in ("red one.jpg", "ąć #1 100%.png", "grey.jpg", "film.mp4"):
    open(W + "/" + name, "w").write("x")
# ImageMagick and ffmpeg that take their time; the color of a picture is in its name
fake = H + "/bin/fake"
open(fake, "w").write('''#!/usr/bin/env python3
import os, sys, time
a = sys.argv[1:]
me = os.path.basename(sys.argv[0])
open(%r, "a").write(me + " " + " ".join(a) + "\\n")
if me == "ffprobe": print("1280,720"); raise SystemExit
if "-format" in a: print("3840 2160"); raise SystemExit
if a[-1] == "rgb:-":
    src = open(a[0][:-3]).read()
    sys.stdout.buffer.write(bytes((200, 20, 20) if "red" in src else (90, 90, 92)) * 1024); raise SystemExit
time.sleep(0.4)
open(a[-1], "w").write(" ".join(a))
''' % (H + "/calls"))
os.chmod(fake, 0o755)
for t in ("magick", "ffmpeg", "ffprobe"):
    os.symlink(fake, H + "/bin/" + t)
env = dict(os.environ, HOME=H, PATH=H + "/bin:" + os.environ["PATH"], WALLPAPER_DIR="")


def ask():
    a = time.time()
    p = subprocess.run(["python3", TOOL, "list"], env=env, stdout=subprocess.PIPE, timeout=20)
    return json.loads(p.stdout), time.time() - a


j, sec = ask()
ok(len(j["walls"]) == 4 and all(w["thumb"] == "" for w in j["walls"]), "every wallpaper is in the first list, the previews are not there yet")
ok(sec < 1.2, "the list does not wait for the previews (%.2f s)" % sec)
for _ in range(60):
    time.sleep(0.2)
    j, _s = ask()
    if all("cols" in w and w["thumb"] for w in j["walls"]):
        break
w = {x["name"]: x for x in j["walls"]}
ok(all("cols" in x and x["thumb"] for x in j["walls"]), "a moment later all have a preview and colors")
ok(w["red one"]["hues"] == ["red"] and w["grey"]["hues"] == ["grey"], "found under their color, without color under grey")
ok((w["grey"]["w"], w["grey"]["h"]) == (3840, 2160) and w["film"]["w"] == 1280 and w["film"]["live"], "the size of a picture and of a video")
ok(all(len(x["cols"]) == 5 and all(c[0] == "#" and len(c) == 7 for c in x["cols"]) for x in j["walls"]), "five colors each")
time.sleep(0.5)
before = open(H + "/calls").read()
ask()
time.sleep(0.8)
ok(open(H + "/calls").read() == before, "nothing is read a second time")
open(W + "/grey.jpg", "w").write("another picture")
os.remove(W + "/red one.jpg")
ask()
time.sleep(2.5)
m = json.load(open(H + "/.cache/rice/walls-meta.json"))
ok(len(m) == 3, "a wallpaper that is gone is forgotten")
j, _s = ask()
ok(all("cols" in x for x in j["walls"]), "a changed one is read again")
shutil.rmtree(H)
print("1..%d" % n)
