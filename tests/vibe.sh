#!/usr/bin/env bash
# The island's waves go with the music, not with the screen. cava was running only while something showed the beat,
# and what shows it on the island stopped while a window was fullscreen (the desktop's widgets hide then, VibeEdge
# already knew): cava stopped, Vibe.level stayed at its last value, and the island's edge stood still until the
# game was left. Reads the QML as text.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
isl="$root/quickshell/rice-desktop/DynIsland.qml"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { n=$((n + 1)); printf 'not ok %d - %s\n' "$n" "$1"; }

# what listens for the beat on the island: it has to outlive a fullscreen window (nothing of it hides then)
grep -q 'function beatOn' "$isl" && ! grep -q 'CavaUser { active: isl.breathe }' "$isl" \
  && ok "the island's beat is not tied to what hides over a fullscreen window" \
  || bad "the island stops listening for the beat while a window is fullscreen"

grep -q 'CavaUser { active: isl.beatOn() }' "$isl" \
  && grep -q 'readonly property bool listening: need > 0' "$root/quickshell/rice-desktop/Vibe.qml" \
  && ok "one cava for the island (Vibe.need), and it keeps running" \
  || bad "the island's beat has no listener that stays on"

# the breathing pill: still only at rest, and still with the desktop's motion (Light mode)
grep -q 'readonly property bool breathe: .*!Look.lite' "$isl" \
  && ok "the breathing is off in Light mode, as before" \
  || bad "the breathing forgot Light mode"

echo "$n checks"
