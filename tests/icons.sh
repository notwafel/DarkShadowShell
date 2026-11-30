#!/usr/bin/env bash
# Changing the icon pack has to reload every icon into the new pack. A gen counter drops an answer from before the
# change, and the running lookup must NOT be stopped (stopping it could keep it from restarting, leaving every
# picture icon blank with only the glyph looks, themed/filled/mono, still drawn). Reads the QML as text.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ic="$root/quickshell/rice-desktop/Icons.qml"
sh="$root/quickshell/rice-desktop/shell.qml"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

# a lookup that was already running for the old pack must not write into the new pack's cache
grep -q 'ic.gen++' "$ic" \
  && grep -q 'look.gen !== ic.gen' "$ic" \
  && ok "a lookup started before the pack change is thrown away" \
  || bad "a stale lookup can still write old-pack files into the new pack's cache"

# and the lookup itself is not killed on the change, or it may never start again (blank picture icons)
! grep -q 'look.running = false' "$ic" \
  && ok "the lookup is not stopped on a pack change, so the pictures come back" \
  || bad "stopping the lookup on a pack change can leave the picture icons blank"

# the pack chosen in Settings/Edit mode reaches the icon lookup
grep -q 'Binding { target: Icons; property: "theme"' "$sh" \
  && ok "the chosen icon pack reaches the icon lookup" \
  || bad "the icon pack is not wired to the lookup"

# V7.56: a pack change queues every already-known name again in the new pack, so the icons come back even on the
# parts of the shell that do not ask again by themselves (before, some stayed blank or on the old pack)
grep -q 'const names = Object.keys(ic.files)' "$ic" \
  && grep -q 'ic.pending = names' "$ic" \
  && ok "a pack change looks every known icon up again in the new pack" \
  || bad "after a pack change some icons can stay blank or on the old pack"
