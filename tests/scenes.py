#!/usr/bin/env python3
"""The looks of the lock screen, the picture while you are away and the login screen: every list of them agrees, each has its file, and
rice-lock writes what hypridle and the shell need."""
import json
import os
import re
import subprocess
import sys
import tempfile

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(p):
    with open(os.path.join(root, p), encoding="utf-8") as f:
        return f.read()


def want(ok, what):
    if not ok:
        sys.exit("not ok - " + what)


def names(text):
    return re.findall(r'"(\w+)"', text)


page, lock, sddm, scene = read("quickshell/rice-settings/LockPage.qml"), read("bin/rice-lock"), read("bin/rice-sddm"), read("quickshell/rice-desktop/Scene.qml")
scenes = names(re.search(r"^SCENES = (\[.*\])", lock, re.M).group(1))
away = names(re.search(r"^AWAY = (\[.*\])", lock, re.M).group(1))
files = dict(re.findall(r'(\w+): "(Scene\w+\.qml)"', scene))
want(set(files) == set(scenes) | set(away), "Scene.qml knows every look")
for f in files.values():
    want(os.path.exists(os.path.join(root, "quickshell/rice-desktop", f)) and os.path.exists(os.path.join(root, "quickshell/rice-settings", f)), f + " is there")


def shown(name):
    part = re.search(r"property var %s: \[(.*?)\]\n" % name, page, re.S).group(1)
    return re.findall(r'\{ k: "(\w+)"', part)


want(shown("locks") == ["depth", "dynamic"] + scenes + ["cards", "glance", "classic"], "Settings shows the looks of the lock screen: %s" % shown("locks"))
want(shown("aways") == ["off"] + away, "Settings shows the pictures: %s" % shown("aways"))
login = re.search(r"case \"\$v\" in ([\w|]+)\)", sddm).group(1).split("|")
want(set(shown("logins")) == set(login) | {"depth"}, "Settings shows the looks of the login screen: %s" % shown("logins"))
for k in set(login) & set(scenes):
    want(os.path.exists(os.path.join(root, "sddm/darkshadow-shell", files[k])), "the login screen has " + files[k])
in_page = re.search(r"sceneOn: \[(.*?)\]", page).group(1)
want(names(in_page) == scenes, "LockPage.sceneOn")

with tempfile.TemporaryDirectory() as home:
    os.makedirs(home + "/.config/hypr")
    env = dict(os.environ, HOME=home, PYTHONDONTWRITEBYTECODE="1", PATH=home + "/no:" + os.environ["PATH"])
    env.pop("WAYLAND_DISPLAY", None)

    def run(*a):
        return subprocess.run([sys.executable, root + "/bin/rice-lock", *a], env=env, capture_output=True, text=True, timeout=30)

    idle = home + "/.config/hypr/hypridle.conf"

    def text():
        with open(idle, encoding="utf-8") as f:
            return f.read()
    run("set", "lock_after", "5")
    want("away on" not in text(), "no picture until you ask for one")
    run("set", "away_after", "3")
    want("away on" in text() and "timeout = 180" in text(), "the picture comes after three minutes")
    run("set", "away_after", "8")
    want("away on" not in text(), "never after the lock")
    run("set", "away", "slides")
    want(json.loads(run("state").stdout)["away"] == "slides", "the picture is kept")
    want(run("set", "away", "nonsense").returncode != 0 or json.loads(run("state").stdout)["away"] == "slides", "only what there is")
    for k in scenes:
        run("set", "style", k)
        want(json.loads(run("state").stdout)["style"] == k, "the lock screen takes " + k)
    run("away", "try", "shapes")
    with open(home + "/.cache/rice/away", encoding="utf-8") as f:
        want(f.read().split()[1:] == ["try", "shapes"], "the shell is told which")
print("ok - %d looks for the lock screen, %d pictures, %d looks for the login screen" % (len(shown("locks")), len(away), len(shown("logins"))))
