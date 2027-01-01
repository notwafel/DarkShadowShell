#!/usr/bin/env python3
"""niri: the parts of its config the shell's look depends on, and that the cards of the bar can come up more than once."""
import glob
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import re
import tempfile
from unittest.mock import patch

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import sys
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader("rice_niri", os.path.join(root, "bin", "rice-niri"))
rn = importlib.util.module_from_spec(importlib.util.spec_from_loader("rice_niri", loader))
loader.exec_module(rn)

qml = os.path.join(root, "quickshell", "rice-desktop")
f = rn.F((26, 4))
rules = "\n".join(rn.layer_rules(f, False))

with tempfile.TemporaryDirectory() as temp:
    rice = Path(temp)
    with patch.object(rn, "RICE", temp):
        (rice / "border-custom").touch()
        (rice / "palette.json").write_text('{"primary":"#112233","tertiary":"#445566"}')
        assert rn.colors({"borders": {"mode": "wallpaper"}})[:2] == ("#112233", "#445566")
        assert rn.colors({"borders": {"mode": "custom", "active": "#abcdef"}})[:2] == ("#abcdef", "#abcdef")
        (rice / "keys.conf").write_text("fullscreen = SUPER + ALT + F\n")
        binds = "\n".join(rn.binds_section(f, {}, "foot", "thunar"))
        assert re.search(r'Mod\+Alt\+F[^\n]*\{ fullscreen-window; \}', binds)
        assert "Mod+Shift+F" not in binds

        sock = rice / "niri-socket"
        sock.touch()
        cache = rice / "niri-outputs.json"
        cache.write_text('["DP-1"]')
        with patch.dict(os.environ, {"NIRI_SOCKET": str(sock)}), patch.object(rn, "niri_bin", return_value="niri"), \
                patch.object(rn.subprocess, "run") as run:
            run.return_value.stdout = '{"HDMI-A-1":{}}'
            with patch.object(rn.os, "replace", side_effect=OSError("interrupted write")):
                rn.known_outputs()
            assert json.loads(cache.read_text()) == ["DP-1"]
            assert rn.known_outputs() == ["DP-1", "HDMI-A-1"]
            assert json.loads(cache.read_text()) == ["DP-1", "HDMI-A-1"]

# the wallpaper stays still behind the workspaces
back = re.search(r'match namespace="(\^\([^"]*mpvpaper[^"]*)"', rules).group(1)
for n in ("rice-backdrop", "awww-daemon", "swww-daemon", "mpvpaper", "rice-wallfx"):
    assert re.search(back, n), n
assert not re.search(back, "rice-bar") and not re.search(back, "rice-widget")

# every card of the shell blurs what is behind it, windows too; what lies on the wallpaper does not
yes = re.search(r'match namespace="(\^rice-)"', rules).group(1)
no = re.search(r'exclude namespace="([^"]*)"', rules).group(1)
names = set()
for p in glob.glob(qml + "/*.qml"):
    names.update(re.findall(r'WlrLayershell\.namespace: "([^"]+)"', open(p).read()))
assert "rice-taskview" in names and "rice-widget" in names
for n in names:
    over = bool(re.search(yes, n)) and not re.search(no, n)
    assert over == (n not in ("rice-widget", "rice-widget-editor", "rice-backdrop", "rice-desktop-click", "rice-wallfx")), n

# no blur without a niri that has it, or when it is off
assert "background-effect" not in "\n".join(rn.layer_rules(rn.F((25, 11)), False))
assert "background-effect" not in "\n".join(rn.layer_rules(f, True))

# niri's own hot corner is off: the bar has a button there
m = "\n".join(rn.misc(f, False, {}, False))
assert re.search(r"hot-corners \{\s*off\s*\}", m), m

# V9.2.9: the window of the bar's cards must not wait for something that is only visible inside of it
bar = open(qml + "/Bar.qml").read()
line = re.search(r"visible: bar\.visible && \((.*)\)\n", bar).group(1)
assert "barPop.visible" not in line and "trayMenu.visible" not in line, line
isl = open(qml + "/DynIsland.qml").read()
assert "cardShown: card.visible" not in isl

# the blur is there while something moves: nobody waits for the end of an animation
for p in glob.glob(qml + "/*.qml"):
    for x in re.findall(r"NiriBlur \{[^\n]*", open(p).read()):
        assert not re.search(r"on: [^;}]*\bt > 0?\.9", x), (os.path.basename(p), x)
print("niri: ok")
