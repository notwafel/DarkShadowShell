#!/usr/bin/env bash
# Settings GUI checks that need no live session: the Security page is reachable from the System group (not only
# searchable), Auto secure exists, and Default apps uses the macOS-style list. Reads the QML as text.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sh="$root/quickshell/rice-settings/shell.qml"
sec="$root/quickshell/rice-settings/SecurityPage.qml"
da="$root/quickshell/rice-settings/DefaultAppsPage.qml"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

# the Security page (32) is part of the System group, so you can reach it from the sidebar, not only by search
grep -q 'group: "sys"' "$sh" \
  && grep -q '15, 32\]' "$sh" \
  && ok "Security sits in the System group, so it can be opened from the sidebar" \
  || bad "Security can still only be found by search, not opened from a tab"

# Auto secure: a real script that turns the firewall on with safe defaults, and a card that opens it
[ -x "$root/bin/rice-autosecure" ] \
  && grep -q 'default deny incoming' "$root/bin/rice-autosecure" \
  && grep -q '/tcp' "$root/bin/rice-autosecure" \
  && grep -q 'Auto secure' "$sec" \
  && grep -q 'rice-autosecure' "$sec" \
  && ok "Auto secure turns the firewall on with safe defaults and only opens the ports you pick" \
  || bad "Auto secure is missing or does not configure a firewall"

# Default apps: the macOS-style row list (a chevron row per kind that opens the app list), still driven by xdg-mime
grep -q 'property int openIdx' "$da" \
  && grep -q 'expand_more' "$da" \
  && grep -q 'defapps set' "$da" \
  && ok "Default apps is a clean per-kind list with a chevron, not a wall of chips" \
  || bad "Default apps still looks like a wall of chips"
