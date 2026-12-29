#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
mkdir -p "$test_home/.config/rice" "$test_home/run"
for poll in 0 1; do
  HOME="$test_home" XDG_RUNTIME_DIR="$test_home/run" HYPRLAND_INSTANCE_SIGNATURE=mock RI_TEST_POLL="$poll" \
    lua "$root/tests/rice-infinite.lua" "$root/lua/rice-infinite.lua"
done
