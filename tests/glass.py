#!/usr/bin/env python3
"""glass: native Hyprland blur everywhere it can blur, and no own blur work on Hyprland that nothing shows there:
the overview backdrop of niri/MangoWM is only made there, and the soft copies of the wallpaper (lock screen Frost
glass, widget editor, lock widgets) are only read while something on screen shows them."""
import os
import re

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
qml = os.path.join(root, "quickshell", "rice-desktop") + "/"


def read(f):
    return open(qml + f).read()


n = 0


def ok(good, what):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        raise SystemExit(1)


shell = read("shell.qml")
make = re.search(r"^.*NiriBackdrop \{[^\n]*$", shell, re.M)
ok(make is not None, "the shell makes the overview backdrop")
ok(make.group(0).lstrip().startswith("LazyLoader {") and "Wm.told" in make.group(0),
   "the overview backdrop is made only on niri/MangoWM, never on Hyprland")

nb = read("NiriBackdrop.qml")
ok("visible: Wm.told && " not in nb and 'visible: path !== "" &&' in nb,
   "the backdrop no longer carries the dead Hyprland check")

face = read("LockFace.qml")
ok(re.search(r"property bool frostWanted\b", face), "LockFace is told whether something shows its soft copy")
ok(re.search(r"Image \{ id: frostImg;[^\n]*source: f\.edit \|\| f\.frostWanted \?", face),
   "the soft copy is read only when something shows it (or in the edit preview)")
ok(re.search(r"active: digits\.glass && \(f\.edit \|\| f\.frostWanted\)", face),
   "the Glass digits are only built when shown")

lock = read("../rice-lockscreen/LockDepth.qml")
ok(re.search(r"frostWanted = q > 0 \|\| faceGlass \|\| \(wl\.item !== null && wl\.item\.glassOn === true\)", lock),
   "the lock screen wants the soft copy for the password view, Glass digits or a Frost widget")
ok(re.search(r"frostWanted: d\.frostWanted", lock), "and tells the face")
ok(re.search(r'Image \{ id: small;[^\n]*source: d\.q > 0\.01', lock),
   "the blurred password picture is only read while the password view is there")

lw = read("LockWidget.qml")
ok(re.search(r"readonly property bool glassOn\b", lw), "a lock widget says when its glass is on")
lws = read("LockWidgets.qml")
ok(re.search(r"function scan\(\) \{ glassOn = live && kids\.some", lws), "the lock widgets tell the lock screen")

ed = read("EditorWindow.qml")
ok(re.search(r"property bool glassOn: solid && Look\.blur && !Look\.flat && mode !== \"dock\"", ed),
   "the editor knows when its glass can show (not in the dock tab)")
ok(re.search(r"Image \{ id: softImg;[^\n]*source: ed\.glassOn \? wallImg\.source", ed),
   "the editor reads its soft copy only then")
print("# %d checks, 0 failed" % n)
