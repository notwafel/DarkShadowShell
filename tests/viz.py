#!/usr/bin/env python3
"""V9.4.0: the visualizer's styles are the same everywhere, an old one becomes the default, the modules that are gone leave the bar"""
import json
import os
import re
import subprocess
import sys
import tempfile

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
home = tempfile.mkdtemp(prefix="viz-")
os.makedirs(home + "/.config/rice")
env = dict(os.environ, HOME=home)
read = lambda p: open(root + "/" + p).read()
run = lambda *a: subprocess.run([sys.executable] + list(a), env=env, capture_output=True, text=True)

want = ["rounded", "bars", "pills", "blocks", "peaks", "echo", "liquid", "hills", "stems", "steps"]
assert json.loads(re.search(r'STYLES = \{"visualizer": (\[.*?\])', read("bin/desktop-set")).group(1)) == want
for f in ("quickshell/rice-desktop/shell.qml", "quickshell/rice-desktop/EditPanel.qml"):
    got = re.search(r'\[\["rounded", "Rounded"\].*?\]\]', read(f)).group(0)
    assert re.findall(r'\["(\w+)", "', got) == want, f
assert re.findall(r'"(\w+)"\]', re.search(r'\[\["Rounded", "rounded"\].*?\]\]', read("quickshell/rice-settings/DesktopPage.qml")).group(0)) == want
viz = read("quickshell/rice-desktop/VizWidget.qml")
for s in want[1:]:
    assert '%s === "%s"' % ("vz.style" if s == "liquid" else "sty", s) in viz, s
for f in ("BarViz", "VizWidget"):
    assert "Look.eco" not in read("quickshell/rice-desktop/%s.qml" % f)          # it moves on battery

# a style of before: not there any more, so the default is drawn
json.dump({"widgets": {"visualizer": {"enabled": True, "style": "strings", "bars": "32"}}}, open(home + "/.config/rice/desktop.json", "w"))
st = json.loads(run(root + "/bin/desktop-set", "state").stdout)["widgets"]["visualizer"]
assert "style" not in st and st["enabled"] is True and st["bars"] == "32", st
assert run(root + "/bin/desktop-set", "wset", "visualizer", "style", "peaks").returncode == 0
assert json.loads(run(root + "/bin/desktop-set", "state").stdout)["widgets"]["visualizer"]["style"] == "peaks"

# a bar with the two modules that are gone keeps all the others in their place
json.dump({"flow": True, "music_added": True, "layout": {"left": ["launcher", "media", "workspaces"], "center": ["island"], "right": ["focus", "music", "power"]}}, open(home + "/.config/rice/bar.json", "w"))
lay = json.loads(run(root + "/bin/rice-bar", "state").stdout)["layout"]
assert lay["left"] == ["launcher", "workspaces"] and lay["right"] == ["music", "power"] and "focus" not in lay["available"] and "media" not in lay["available"], lay
print("viz: ok")
