#!/usr/bin/env python3
"""rice-check and rice-sessions"""
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n = 0


def ok(good, what):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        sys.exit(1)


# k10temp exposes both the fan-control temperature and the physical die temperature.
import importlib.machinery
import importlib.util
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader("rice_check", ROOT + "/bin/rice-check")
check = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(check)
with tempfile.TemporaryDirectory() as h:
    values = {"name": "k10temp", "temp1_label": "Tctl", "temp1_input": "49000",
              "temp2_label": "Tdie", "temp2_input": "39000",
              "temp3_label": "Tccd1", "temp3_input": "53000"}
    for file, value in values.items():
        with open(os.path.join(h, file), "w") as stream:
            stream.write(value)
    glob = check.glob.glob
    check.glob.glob = lambda pattern: [h] if pattern == "/sys/class/hwmon/hwmon*" else glob(pattern)
    try:
        ok("39 °C" in check.c_temp(None)["text"], "CPU heat prefers the die sensor to Tctl and CCD")
    finally:
        check.glob.glob = glob


with tempfile.TemporaryDirectory() as h:
    b = h + "/.local/bin"
    os.makedirs(b)
    os.makedirs(h + "/tools")

    def tool(p, t):
        open(p, "w").write("#!/bin/sh\n" + t + "\n")
        os.chmod(p, 0o755)

    tool(b + "/rice-running", "exit 0")
    tool(b + "/rice-term", 'shift 4; printf "%s\\n" "$@" >"$HOME/term"')
    tool(h + "/tools/hyprctl", 'echo "Config error in file x.lua at line 3: gaps"')
    tool(h + "/tools/pacman", "exit 0")
    tool(h + "/tools/nmcli", "echo connected:full")
    tool(h + "/tools/busctl", 'echo "Comm=dunst"')
    env = {k: v for k, v in os.environ.items() if k not in ("NIRI_SOCKET", "HYPRLAND_INSTANCE_SIGNATURE", "XDG_SESSION_DESKTOP", "XDG_CURRENT_DESKTOP", "DESKTOP_SESSION")}
    env.update(HOME=h, PATH=h + "/tools:" + os.environ["PATH"], HYPRLAND_INSTANCE_SIGNATURE="x")

    def run(*a, **k):
        return subprocess.run([sys.executable, "-B", ROOT + "/bin/" + a[0], *a[1:]], env=dict(env, **k), capture_output=True, text=True)

    j = json.loads(run("rice-check", "json").stdout)
    i = {x["id"]: x for x in j["items"]}
    ok(i["shell"]["state"] == "ok" and i["crash"]["state"] == "ok" and "disk" in i and "mem" in i, "it looks at the desktop and the computer")
    ok(i["config"]["state"] == "bad" and "line 3" in i["config"]["text"], "a mistake in Hyprland's settings, with its line")
    ok(i["notif"]["state"] == "warn" and "dunst" in i["notif"]["text"] and i["notif"]["fix"] == "notif", "another program has the notifications")
    ok(i["net"]["state"] == "ok" and all(x["state"] in ("ok", "warn", "bad") and x["text"] for x in j["items"]), "every line says something")
    for k in range(5):
        os.makedirs(h + "/.cache/quickshell/crashes/c%d" % k)
    os.makedirs(h + "/.config/rice")
    open(h + "/.config/rice/extras.json", "w").write('{"askpass": true}')
    i = {x["id"]: x for x in json.loads(run("rice-check", "json").stdout)["items"]}
    ok(i["crash"]["state"] == "bad" and i["polkit"]["state"] == "ok", "many crashes; the shell's own password window counts")
    run("rice-check", "fix", "pacman")
    subprocess.run(["sleep", "0.3"])
    t = open(h + "/.cache/rice/check-fix.sh").read()
    ok("check-fix.sh" in open(h + "/term").read() and "sudo rm /var/lib/pacman/db.lck" in t and subprocess.run(["bash", "-n", h + "/.cache/rice/check-fix.sh"]).returncode == 0, "what needs a password goes to a terminal")
    ok(run("rice-check", "fix", "x; rm").returncode == 1, "only the ones it knows")

    s = h + "/s"
    os.makedirs(s)
    for f, t in {"hyprland": "Name=Hyprland\nExec=Hyprland", "hyprland-uwsm": "Name=Hyprland (uwsm)\nExec=uwsm start hyprland.desktop", "niri": "Name=niri\nExec=niri-session\nComment=Scrolls",
                 "plasma": "Name=Plasma (Wayland)\nExec=startplasma 100% x", "gone": "Name=Gone\nTryExec=/no/such\nExec=gone"}.items():
        open("%s/%s.desktop" % (s, f), "w").write("[Desktop Entry]\n" + t + "\n")
    st = h + "/state.conf"
    open(st, "w").write("[Last]\nUser=bartek\nSession=%s/hyprland.desktop\n" % s)
    E = dict(RICE_SESSION_DIRS=s, RICE_SDDM_STATE=st, DESKTOP_SESSION="hyprland")
    j = json.loads(run("rice-sessions", "json", **E).stdout)
    ok([x["id"] for x in j["items"]] == ["hyprland", "hyprland-uwsm", "niri", "plasma"] and [x["now"] for x in j["items"]] == [True, False, False, False] and j["get"] == ["mango", "sway", "drift"], "the desktops, the one that runs first")
    ok([x["shell"] for x in j["items"]] == [True, True, True, False], "where the shell runs")
    os.remove(s + "/niri.desktop")
    ok(json.loads(run("rice-sessions", "json", **E).stdout)["get"] == ["niri", "mango", "sway", "drift"], "what could be added")
    E["RICE_DM"] = "sddm"
    r = run("rice-sessions", "next", "plasma", **E)
    ok(r.returncode == 0 and open(st).read() == "[Last]\nSession=%s/plasma.desktop\nUser=bartek\n" % s, "SDDM: the next login, the rest of its file stays")
    ok([x["next"] for x in json.loads(run("rice-sessions", "json", **E).stdout)["items"]] == [False, False, True], "it says which comes next")
    os.remove(st)
    run("rice-sessions", "next", "hyprland", **E)
    ok(open(st).read() == "[Last]\nSession=%s/hyprland.desktop\n" % s, "also when there is no such file yet")
    ok(run("rice-sessions", "next", "../x", **E).returncode == 1, "only one that is there")
print("1..%d" % n)
