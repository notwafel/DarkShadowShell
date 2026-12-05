#!/usr/bin/env bash
# tests/fileportal.sh: the picker — the helper's listing and filters, and the backend's self-test
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
H="$ROOT/bin/rice-apps-helper"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/d1" "$T/d2"; : >"$T/a.txt"; : >"$T/b.png"
fail() { echo "FAIL: $*"; exit 1; }

# the backend takes the name its .portal file names (DBusName): under any other name the portal finds no backend
grep -q '^NAME = "org.freedesktop.impl.portal.desktop.rice"$' "$ROOT/community/portal/rice-fileportal" \
  || fail "rice-fileportal does not take the DBusName the .portal file names"

r="$("$H" pick "$T")" || fail "pick $T exited non-zero"
printf '%s' "$r" | grep -q '"d1"' || fail "folder d1 missing"
printf '%s' "$r" | grep -q '"a.txt"' || fail "file a.txt missing"

r="$("$H" pick "$T" --dirs-only)" || fail "pick --dirs-only exited non-zero"
printf '%s' "$r" | grep -q '"d1"' || fail "folder d1 missing in dirs-only"
printf '%s' "$r" | grep -q '"a.txt"' && fail "file a.txt shown in dirs-only"

r="$("$H" pick "$T" --filter image/png)" || fail "pick --filter exited non-zero"
printf '%s' "$r" | grep -q '"b.png"' || fail "b.png missing with the image/png filter"
printf '%s' "$r" | grep -q '"a.txt"' && fail "a.txt shown with the image/png filter"
printf '%s' "$r" | grep -q '"d1"' || fail "folders must stay visible with a file filter"
: >"$T/z.mp3"
r="$("$H" pick "$T" --filter audio/mpeg)" || fail "pick --filter audio/mpeg exited non-zero"
printf '%s' "$r" | grep -q '"z.mp3"' || fail "z.mp3 missing with the audio/mpeg filter"
# a type the computer does not know has no extension: nothing is taken, it does not fall back to every file
r="$("$H" pick "$T" --filter application/x-nothing-like-this)" || fail "pick of an unknown type exited non-zero"
printf '%s' "$r" | grep -q '"a.txt"' && fail "an unknown filter let every file through"

# a folder that is not there (or not readable) is an error, not a crash
r="$("$H" pick "$T/nope")" || fail "pick of a missing folder exited non-zero"
printf '%s' "$r" | grep -q '"error"' || fail "a missing folder has no error in the answer"

"$ROOT/community/portal/rice-fileportal" --self-test >/dev/null 2>&1 || fail "rice-fileportal --self-test"

echo "fileportal: ok"
