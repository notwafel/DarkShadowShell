#!/usr/bin/env bash
# V7.56: after the computer sleeps the bar and the dock can come back dead; the only cure was restarting the shell
# by hand. A jump in the wall clock from a sleep (a 4 s tick, a gap over 20 s) restarts the shell the same way.
# Reads QML as text; no live session here.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sh="$root/quickshell/rice-desktop/shell.qml"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

grep -q 'property double wakeTick: Date.now()' "$sh" \
  && grep -q 'now - root.wakeTick > 20000' "$sh" \
  && grep -q 'rice-desktop\\" restart' "$sh" \
  && ok "a wake from sleep restarts the shell so the bar and dock are not left dead" \
  || bad "nothing restarts the shell after a sleep, so the bar and dock can stay dead"
