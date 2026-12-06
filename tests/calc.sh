#!/usr/bin/env bash
# tests/calc.sh: the Calculator — the maths (the parser in CalcApp.qml, run by node when it is there), the window, and
# the words in every language
set -u
d="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$d/.." && pwd)"
n=0
if command -v node >/dev/null 2>&1; then node "$d/calc.js" || exit 1; else echo "calc maths: skipped (no node)"; fi
# the window: one window for every app (a layer surface of its own once left the screen empty and the keyboard with
# it), small and clear, so the Calculator's own glass is what shows
w="$root/quickshell/rice-apps/shell.qml"
for p in 'root.app === "calc" ? "CalcApp.qml"' 'root.app === "calc" ? 360 : 1200' 'root.app === "calc" ? 560 : 760' 'root.app === "files" || root.app === "calc" ? "transparent"'; do
  grep -qF "$p" "$w" || { n=$((n + 1)); echo "not ok - the Calculator's window misses: $p"; }
done
[ ! -e "$root/quickshell/rice-apps/CalcWindow.qml" ] || { n=$((n + 1)); echo "not ok - CalcWindow.qml is back (the layer surface)"; }
[ "$n" = 0 ] && echo "calc window: ok"
# floating like Settings: the compositor floats it and then gives it the size (a QML window cannot resize itself);
# a rule that keeps a size would hold the window while its corner is dragged, so the size is not in the rule
grep -q 'title = "^Calculator$"' "$root/config/hypr/hyprland.lua" \
  && ! grep -q 'rice-calc' -A6 "$root/config/hypr/hyprland.lua" | grep -q 'size =' \
  && grep -qF "('title=\"^Calculator$\"', None)" "$root/bin/rice-niri" \
  && grep -qF 'rice-calc-size' "$root/quickshell/rice-apps/CalcApp.qml" \
  && [ -x "$root/bin/rice-calc-size" ] \
  && echo "calc float: ok (a floating window in the middle, its size asked of the compositor like Settings)" \
  || { echo "not ok - the Calculator is not floated or sized like Settings"; n=$((n + 1)); }

# the keys follow the window: sized by width alone they stayed small in a big window, or ran under its edge
if grep -qF 'inside.height - inside.topH - (rows - 1) * spacing' "$root/quickshell/rice-apps/CalcApp.qml" \
   && grep -qF 'Math.min(availW / calc.cols, availH / rows)' "$root/quickshell/rice-apps/CalcApp.qml"; then
  echo "calc keys: ok (square keys, the biggest that fit the window)"
else
  echo "not ok - the keys do not follow the window's size"; n=$((n + 1))
fi

# one key per key: the pad is a list of rows, and a Grid takes one item per row as one cell (every row came out as
# one key with its texts joined: "CC%/")
if grep -q 'readonly property var keys: calc.padKeys(calc.mode)' "$root/quickshell/rice-apps/CalcApp.qml" \
   && grep -q 'model: pad.keys' "$root/quickshell/rice-apps/CalcApp.qml" \
   && grep -q 'required property string modelData' "$root/quickshell/rice-apps/CalcApp.qml"; then
  echo "calc grid: ok (one key per key)"
else
  echo "not ok - the pad's rows are a Grid's items: one key a row"; n=$((n + 1))
fi

# the history is kept the way Files keeps its prefs (Sys.savePrefs + a Timer), not with a detached helper that was
# never on the PATH (it wrote nothing), and "C" does not wipe it
if grep -q 'Sys.savePrefs("calc"' "$root/quickshell/rice-apps/CalcApp.qml" \
   && ! grep -q 'if (k === "C") { history = \[\]' "$root/quickshell/rice-apps/CalcApp.qml"; then
  echo "calc store: ok (the history is written like Files' prefs)"
else
  echo "not ok - the history is not kept"; n=$((n + 1))
fi

# a sum is read as it is written on the pad (2 × 3, not 2*3), and the history keeps the typed form to put back
grep -q 'function pretty(s)' "$root/quickshell/rice-apps/CalcApp.qml" \
  && grep -q 'text: calc.expr === "" ? " " : calc.pretty(calc.expr)' "$root/quickshell/rice-apps/CalcApp.qml" \
  && grep -q 'history = \[{ e: pretty(line), r: text, x: line }\]' "$root/quickshell/rice-apps/CalcApp.qml" \
  && echo "calc look: ok (× and ÷ on the screen and in the history)" \
  || { echo "not ok - the screen or the history shows the raw * and /"; n=$((n + 1)); }

# the history is a list inside the window (GNOME's History mode), drawn over the pad, not pushed into the column and
# not a menu: a menu needs a click outside itself to close, and in a small window it sat on the keys
if grep -q 'id: histList' "$root/quickshell/rice-apps/CalcApp.qml" \
   && grep -q 'model: calc.history' "$root/quickshell/rice-apps/CalcApp.qml" \
   && grep -q 'Frosted {' "$root/quickshell/rice-apps/CalcApp.qml" \
   && grep -q 'property: "shot"' "$root/quickshell/rice-apps/shell.qml" \
   && ! grep -q 'Ui.menu(items, histBtn' "$root/quickshell/rice-apps/CalcApp.qml"; then
  echo "calc history: ok (a list in the window, frosted like Files' menus)"
else
  echo "not ok - the history is not a list in the window"; n=$((n + 1))
fi

# every key of the pad does something: "!" used to be typed as the word "fact" (never evaluated) and √ π e were
# dropped by press() — the keys were there and did nothing
python3 - "$root/quickshell/rice-apps/CalcApp.qml" <<'PY' || n=$((n + 1))
import re, sys
src = open(sys.argv[1], encoding="utf-8").read()
pads = src[src.index("readonly property var pads"):src.index("readonly property var labels")]
fn = set(re.findall(r'"(\w+|\W)": "(?:[^"]*)"', src[src.index("readonly property var fnKeys"):]))
fn |= {"sqrt", "sin", "cos", "tan", "log", "ln"}
press = src[src.index("function press(k)"):src.index("function key(k)")]
handled = fn | {"C", "CE", "back", "=", "+/-", "hex", "dec", "oct", "bin"}
keys = set(re.findall(r'"([^"]*)"', pads)) - {"basic", "advanced", "programming"}
dead = sorted(k for k in keys if k not in handled and not re.fullmatch(r"[0-9a-fA-F.+\-*/%()^]", k))
if dead:
    print("not ok - keys the pad shows but press() ignores: " + ", ".join(dead))
    sys.exit(1)
print("calc pad: ok (every key does something)")
PY

# the window starts at all: "a in b" in the maths is read as a property binding and the file does not load
if ! python3 "$d/qml-in.py" "$root/quickshell"; then
  echo "not ok - a in b in a QML file"; n=$((n + 1))
fi
# the words are translated (the table the desktop and the app menu use): the same English text in every language
python3 - "$root" <<'PY' || n=$((n + 1))
import json, glob, sys, os
root = sys.argv[1]
need = ["Calculator", "History", "Basic", "Adv.", "Prog.", "Nothing worked out yet", "Cannot divide by zero", "Error", "Clear history"]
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
