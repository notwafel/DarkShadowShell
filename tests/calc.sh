#!/usr/bin/env bash
# tests/calc.sh: the Calculator — the maths (the parser in CalcApp.qml, run by node when it is there) and the window
set -u
d="$(cd "$(dirname "$0")" && pwd)"
if command -v node >/dev/null 2>&1; then node "$d/calc.js" || exit 1; else echo "calc maths: skipped (no node)"; fi
# the window: small, centered, on top, and it takes the keyboard (no Hyprland rule needed for it)
w="$(cd "$(dirname "$0")/.." && pwd)/quickshell/rice-apps/CalcWindow.qml"
for p in 'PanelWindow' 'aboveWindows: true' 'WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive' 'implicitWidth: Math.min((scr ? scr.width : 1280) - 2 * pad, 380)'; do
  grep -qF "$p" "$w" || { n=$((${n:-0} + 1)); echo "not ok - CalcWindow misses: $p"; }
done
[ "${n:-0}" = 0 ] && echo "calc window: ok"
exit "${n:-0}"
