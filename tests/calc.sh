#!/usr/bin/env bash
# tests/calc.sh: the Calculator — the maths (the parser in CalcApp.qml, run by node when it is there), the window, and
# the words in every language
set -u
d="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$d/.." && pwd)"
n=0
if command -v node >/dev/null 2>&1; then node "$d/calc.js" || exit 1; else echo "calc maths: skipped (no node)"; fi
# the window: small, centered, on top, and it takes the keyboard (no Hyprland rule needed for it)
w="$root/quickshell/rice-apps/CalcWindow.qml"
for p in 'PanelWindow' 'aboveWindows: true' 'WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive' 'implicitWidth: Math.min((scr ? scr.width : 1280) - 2 * pad, 380)'; do
  grep -qF "$p" "$w" || { n=$((n + 1)); echo "not ok - CalcWindow misses: $p"; }
done
[ "$n" = 0 ] && echo "calc window: ok"
# the window starts at all: "a in b" in the maths is read as a property binding and the file does not load
if ! python3 "$d/qml-in.py" "$root/quickshell"; then
  echo "not ok - a in b in a QML file"; n=$((n + 1))
fi
# the words are translated (the table the desktop and the app menu use): the same English text in every language
python3 - "$root" <<'PY' || n=$((n + 1))
import json, glob, sys, os
root = sys.argv[1]
need = ["Calculator", "History", "Basic", "Adv.", "Prog.", "Nothing worked out yet", "Cannot divide by zero", "Error"]
missing = 0
for f in sorted(glob.glob(root + "/quickshell/rice-desktop/lang/*.json")):
    t = json.load(open(f, encoding="utf-8"))
    gap = [k for k in need if k not in t]
    if gap:
        print("not ok - %s misses the Calculator's words: %s" % (os.path.basename(f), ", ".join(gap)))
        missing = 1
if not missing:
    print("calc words: ok")
sys.exit(missing)
PY
exit "$n"
