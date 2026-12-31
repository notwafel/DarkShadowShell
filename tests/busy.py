#!/usr/bin/env python3
"""rice-busy on a fake Hyprland: the desktop widgets hear about a workspace right away, also while a browser changes its
title all the time (before V8.60 it waited for a quiet moment and never answered). And niri's events, one by one."""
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
n = 0


def check(good, name):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, name))
    if not good:
        sys.exit(1)


tmp = tempfile.mkdtemp()
d = tmp + "/hypr/sig"
os.makedirs(d)
ws, clients, stop = {"now": 1}, [], []
queries = []
window = {"address": "0x1", "workspace": {"id": 1}, "mapped": True, "at": [10, 50], "size": [1900, 1000], "floating": False}


def listen(name):
    s = socket.socket(socket.AF_UNIX)
    s.bind(d + "/" + name)
    s.listen(50)
    return s


def answer(s):
    while True:
        c = s.accept()[0]
        q = c.recv(200).decode()
        queries.append(q)
        r = [{"name": "DP-1", "focused": True, "width": 1920, "height": 1080, "x": 0, "y": 0, "scale": 1,
              "activeWorkspace": {"id": ws["now"]}},
             {"name": "HDMI-A-1", "width": 1920, "height": 1080, "x": 1920, "y": 0, "scale": 1,
              "activeWorkspace": {"id": 4}}] if "monitors" in q else [window]
        c.sendall(json.dumps(r).encode())
        c.close()


def say(t):
    for c in clients:
        try:
            c.sendall((t + "\n").encode())
        except OSError:
            pass


def titles():
    while not stop:
        say("windowtitle>>abc")
        time.sleep(0.03)


ev = listen(".socket2.sock")
threading.Thread(target=answer, args=(listen(".socket.sock"),), daemon=True).start()
threading.Thread(target=lambda: [clients.append(ev.accept()[0]) for _ in range(9)], daemon=True).start()
env = dict(os.environ, XDG_RUNTIME_DIR=tmp, HYPRLAND_INSTANCE_SIGNATURE="sig")
env.pop("NIRI_SOCKET", None)
p = subprocess.Popen([sys.executable, ROOT + "/bin/rice-busy", "DP-1"], stdout=subprocess.PIPE, text=True, env=env)
got = []
threading.Thread(target=lambda: [got.append((time.time(), x.strip())) for x in p.stdout], daemon=True).start()
time.sleep(1.5)
check([v for _, v in got] == ["1"], "the first answer: windows cover the screen")
before = len(queries)
say("focusedmon>>HDMI-A-1,2")
say("focusedmonv2>>HDMI-A-1,2")
time.sleep(0.35)
check(len(queries) == before, "pointer crossing monitors does not requery a fixed output")
got.clear()
threading.Thread(target=titles, daemon=True).start()
time.sleep(0.2)
want = []
for w, pause in ((2, 0.5), (1, 0.5), (2, 0.15), (1, 0.15), (3, 0.5)):
    ws["now"] = w
    want.append((time.time(), "1" if w == 1 else "0"))
    say("workspace>>%d" % w)
    time.sleep(pause)
stop.append(1)
p.kill()
check([v for _, v in got] == [v for _, v in want], "every switch is told, while a title keeps changing")
check(max(g[0] - w[0] for g, w in zip(got, want)) < 0.1, "and right away")

ws["now"] = 1
window.update(floating=True, size=[400, 300])
rects = subprocess.Popen([sys.executable, ROOT + "/bin/rice-busy", "DP-1", "--rects", "--all-outputs", "--dock", "HDMI-A-1"],
                         stdout=subprocess.PIPE, text=True, env=env)
try:
    updates = []
    threading.Thread(target=lambda: [updates.append(json.loads(line)) for line in rects.stdout], daemon=True).start()
    time.sleep(0.35)
    check(len(updates) == 1 and not updates[0]["busy"] and updates[0]["rects"] == [[10, 50, 400, 300]]
          and updates[0]["dockRects"] == [], "floating windows report individual widget coverage")
    time.sleep(0.3)
    before = queries.count("j/clients")
    time.sleep(0.4)
    check(2 <= queries.count("j/clients") - before <= 6 and len(updates) == 1,
          "stationary windows use the idle interval and do not republish geometry")
    window["at"] = [450, 200]
    time.sleep(0.45)
    check(not updates[-1]["busy"] and updates[-1]["rects"] == [[450, 200, 400, 300]] and updates[-1]["dockRects"] == [],
          "a drag updates coverage without Hyprland events")
    # Change while an event's follow-up checks are queued.
    # Neither follow-up should hold faster geometry samples back.
    window["floating"] = False
    say("changefloatingmode>>1,0")
    time.sleep(0.10)
    window["floating"] = True
    say("changefloatingmode>>1,1")
    time.sleep(0.10)
    window["at"] = [750, 200]
    until = time.monotonic() + 0.12
    while updates[-1]["rects"][0][0] != 750 and time.monotonic() < until:
        time.sleep(0.005)
    check(updates[-1]["rects"][0][0] == 750, "event follow-up checks do not delay drag polling")
    for x in (860, 1170, 920):
        window["at"] = [x, 200]
        until = time.monotonic() + 0.12
        while updates[-1]["rects"][0][0] != x and time.monotonic() < until:
            time.sleep(0.005)
        check(updates[-1]["rects"][0][0] == x, "fast drag keeps publishing intermediate positions")
    window["floating"] = False
    say("changefloatingmode>>1,0")
    time.sleep(0.35)
    window["at"] = [921, 200]
    until = time.monotonic() + 0.15
    while updates[-1]["rects"][0][0] != 921 and time.monotonic() < until:
        time.sleep(0.005)
    check(updates[-1]["rects"][0][0] == 921, "a tiled window reports a one-pixel change without movement events")
    window["floating"] = True
    say("changefloatingmode>>1,1")
    window["at"] = [1900, 700]
    time.sleep(0.25)
    check(updates[-1]["dockRects"] == [[-20, 700, 400, 300]], "a window straddling outputs reaches the dock in its own coordinates")
    say("closewindow>>1")
    time.sleep(0.10)
    check(updates[-1]["rects"] == [] and updates[-1]["dockRects"] == [],
          "a close event clears coverage before the client snapshot catches up")
    say("openwindow>>1,1,test,Test")
    time.sleep(0.10)
    check(updates[-1]["dockRects"] == [[-20, 700, 400, 300]], "an open event can reuse the same address")
    check(updates[-1]["outputs"] == {"DP-1": updates[-1]["rects"], "HDMI-A-1": updates[-1]["dockRects"]},
          "one geometry sample includes local coordinates for every output")
finally:
    rects.kill()
    rects.wait()

ld = importlib.machinery.SourceFileLoader("rice_busy", ROOT + "/bin/rice-busy")
mod = importlib.util.module_from_spec(importlib.util.spec_from_loader("rice_busy", ld))
ld.exec_module(mod)
monitor = {"name": "DP-1", "activeWorkspace": {"id": 1}, "width": 1920, "height": 1080}
edge = dict(window, at=[0, 1], size=[1920, 1078], floating=False)
check(mod.coverage("DP-1", [monitor], [edge])[2] == [[0, 0, 1920, 1080]],
      "a rounding gap at a tiled output edge does not leak a widget pixel")
check(mod.coverage("DP-1", [monitor], [dict(edge, floating=True)])[2] == [[0, 1, 1920, 1078]],
      "a floating window still reveals one pixel at the output edge")
s = mod.Niri()
s.take({"WorkspacesChanged": {"workspaces": [{"id": 1, "idx": 1, "output": "A", "is_active": True, "is_focused": True},
                                             {"id": 2, "idx": 2, "output": "A", "is_active": False, "is_focused": False}]}})
s.take({"WindowsChanged": {"windows": [{"id": 7, "workspace_id": 1, "is_floating": False}]}})
check(s.busy("A") and s.busy(""), "niri: a tiled window covers the desktop")
s.take({"WorkspaceActivated": {"id": 2, "focused": True}})
check(not s.busy("A"), "niri: the empty workspace is empty")
s.take({"WindowOpenedOrChanged": {"window": {"id": 8, "workspace_id": 2, "is_floating": True}}})
check(not s.busy("A"), "niri: a floating window leaves the widgets")
s.take({"WorkspaceActivated": {"id": 1, "focused": True}})
s.take({"WindowClosed": {"id": 7}})
check(not s.busy("A"), "niri: the last window closed")
