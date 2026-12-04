#!/usr/bin/env bash
# Infinite Desktop's Lua config, with a fake Hyprland (tests/rice-infinite.lua): the two screen modes, a new window on
# the second screen and turning it off. Needs lua (Arch: lua; Debian: lua5.4); skipped when it is not there.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v lua >/dev/null || { echo "lua is not installed: skipped"; exit 0; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
HOME="$tmp" XDG_RUNTIME_DIR="$tmp" lua "$root/tests/rice-infinite.lua" "$root/lua/rice-infinite.lua"
# and as 0.56+: the pointer itself (no input group) and the warp at the edge of the screen
HOME="$tmp" XDG_RUNTIME_DIR="$tmp" RI_TEST_POLL=1 lua "$root/tests/rice-infinite.lua" "$root/lua/rice-infinite.lua"
# rice-infinite daemon: never started on 0.56+ (Hyprland has the push), on 0.55 only for a member of the input group
# (a keylogger permission: the installer no longer adds anyone)
mkdir -p "$tmp/.local/bin"
printf '#!/bin/sh\nprintf "%%s" "$*" > "$HOME/args"\n' > "$tmp/.local/bin/rice-canvasd"
chmod +x "$tmp/.local/bin/rice-canvasd"
try_daemon() {  # $@: the words after rice-infinite
  rm -f "$tmp/args"
  HOME="$tmp" XDG_RUNTIME_DIR="$tmp" HYPRLAND_INSTANCE_SIGNATURE=sig "$root/bin/rice-infinite" "$@" >/dev/null 2>&1 || true
  for _ in $(seq 50); do [ -f "$tmp/args" ] && break; sleep 0.02; done
  cat "$tmp/args" 2>/dev/null
}
printf sig > "$tmp/rice-infinite.poll"
[ -z "$(try_daemon daemon)" ] && echo "ok - 0.56+: nothing reads /dev/input (Hyprland has the push)" \
  || { echo "not ok - 0.56+: rice-canvasd ran"; exit 1; }
rm -f "$tmp/rice-infinite.poll"
in_input() { id -nG 2>/dev/null | tr ' ' '\n' | grep -qx input; }
if in_input; then
  # on 0.55 (no marker) it runs, but only because this login is already in the group
  [ "$(try_daemon daemon)" = "--push-only" ] && echo "ok - 0.55 and in the group: the daemon runs" \
    || { echo "not ok - 0.55 and in the group: the daemon runs"; exit 1; }
else
  [ -z "$(try_daemon daemon)" ] && echo "ok - 0.55 without the input group: it does not even start" \
    || { echo "not ok - 0.55 without the input group: it started"; exit 1; }
fi
# Settings' Allow never joins the group; it says how to leave it
r="$(HOME="$tmp" "$root/bin/rice-infinite" allow 2>&1)"
case "$r" in *gpasswd*) echo "ok - allow tells you how to leave the input group" ;;
  *) echo "not ok - allow tells you how to leave the input group"; exit 1 ;; esac
