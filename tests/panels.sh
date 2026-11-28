#!/usr/bin/env bash
# The card's contents are drawn out with the shape, not faded in after it: the island's card faces, the bar's own
# cards and the Wi-Fi / Bluetooth / sound / power menus are opaque from the first frame and their growing clip
# reveals the text and icons. Reads the QML as text, no Quickshell needed.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
isl="$root/quickshell/rice-desktop/DynIsland.qml"
pop="$root/quickshell/rice-desktop/BarPop.qml"
drop="$root/quickshell/rice-desktop/DropCard.qml"
bar="$root/quickshell/rice-desktop/Bar.qml"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

grep -q 'opacity: inCard ? (act ? 1 : 0)' "$isl" \
  && ok "the island's card faces are opaque, revealed by the card's clip" \
  || bad "the island still fades its card contents in after the shape"

grep -q 'opacity: bp.cf' "$pop" && ! grep -q '(bp.openE - 0.45)' "$pop" \
  && ok "the bar's cards carry their content as the shape grows" \
  || bad "the bar's cards still fade content in once open"

grep -q 'width: dc.openW; height: dc.openH' "$drop" && ! grep -q '(dc.openE - 0.45)' "$drop" \
  && ok "the Wi-Fi / Bluetooth / sound / power menus carry their content as the shape grows" \
  || bad "the menus still fade content in once open"

# V7.24: the island's notification card grows out of the bar pill that Side names (left / middle / right)
grep -q 'noteMid: !isl.noteLook || !isl.nf' "$isl" && grep -q 'leftMid: zl.any' "$bar" \
  && ok "the island's notification card grows out of the bar pill its Side names (left / middle / right)" \
  || bad "the island's notification card ignores the Side setting"
