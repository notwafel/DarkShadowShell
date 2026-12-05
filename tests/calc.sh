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
# floating like Settings: the compositor places it (a QML window cannot), the size is the one it opened with
grep -qF 'Quickshell.execDetached(["rice-wm", "float", win.title' "$w" \
  && grep -q 'rice-wm float TITLE W H' "$root/bin/rice-wm" \
  && echo "calc float: ok (a floating window in the middle, like Settings)" \
  || { echo "not ok - the Calculator is not floated by the window manager"; n=$((n + 1)); }

# the keypad fits the window: a key sized by its width alone pushed the last row ("=") under the fixed height
if grep -qF '(calc.height - 310 - (rows - 1) * spacing) / rows' "$root/quickshell/rice-apps/CalcApp.qml"; then
  echo "calc keys: ok (the keypad fits the window's height)"
else
  echo "not ok - the keypad can run under the window's edge"; n=$((n + 1))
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

# the history is a frosted menu (Ui.menu: the app overlay's card, the same as Files'), not a list pushed into the
# column that shoves the pad away
if grep -q 'Ui.menu(items, histBtn' "$root/quickshell/rice-apps/CalcApp.qml" \
   && grep -q 'property bool menuBlur: true' "$root/quickshell/rice-apps/CalcApp.qml"; then
  echo "calc history: ok (a frosted menu, as in Files)"
else
  echo "not ok - the history is not a menu"; n=$((n + 1))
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
