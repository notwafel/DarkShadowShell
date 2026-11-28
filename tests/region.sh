#!/usr/bin/env bash
# The language of the shell reaches the whole OS locale: rice-region prints the LANG/LANGUAGE a child (and the
# session, after `live`) takes, for the shell's language and for this page's, and every language gets a real region.
# Runs rice-region in throwaway HOMEs, no session needed.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
reg="$root/bin/rice-region"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

h="$work/h"; mkdir -p "$h/.config/rice"
printf '{"lang":"pl"}' > "$h/.config/rice/settings-app.json"
out="$(HOME="$h" python3 "$reg" env)"
printf '%s' "$out" | grep -q 'LANG="pl_PL.UTF-8"' || bad "the shell language does not set LANG"
printf '%s' "$out" | grep -q 'LANGUAGE="pl_PL:pl:en"' || bad "the shell language does not set LANGUAGE"
ok "a language picked in the shell is a full locale (pl_PL.UTF-8), not only the shell"

# a language with no locale made here still gets LANGUAGE, so gettext falls back to it
printf '{"lang":"sv"}' > "$h/.config/rice/settings-app.json"
HOME="$h" python3 "$reg" env | grep -q 'LANGUAGE="sv_SE:sv:en"' \
  && ok "every language maps to a real region (sv -> sv_SE)" || bad "sv has no region"

# this page's own language also reaches the locale, and `live` pushes it to a running session without crashing
rm -f "$h/.config/rice/settings-app.json"
HOME="$h" python3 "$reg" set lang de >/dev/null || bad "set lang de"
HOME="$h" python3 "$reg" state | grep -q '"lang": "de"' || bad "the page does not keep the language"
HOME="$h" python3 "$reg" live || bad "live"
HOME="$h" python3 "$reg" env | grep -q 'LANG="de_DE.UTF-8"' \
  && ok "the page's language is the OS locale too, and live pushes it" || bad "the page's language is not the locale"
