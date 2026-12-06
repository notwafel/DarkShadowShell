#!/usr/bin/env bash
# Flatpak apps in the launcher. Quickshell's DesktopEntries singleton reads the app folders once and watches them:
# a `flatpak install --user` writes into ~/.local/share/flatpak/exports/share/applications (the system one into
# /var/lib/flatpak/exports/share/applications), so those folders have to be in XDG_DATA_DIRS when the shell starts or
# it never looks at them (a shell started from a display manager without /etc/profile.d did not). `rice-desktop` holds
# both of them there, whether they exist yet or not, so the first `--user` install is seen too.
#
# What NOT to do: a `DesktopEntries { sortMode: ... }` in the shell (Quickshell 0.3 has no SortMode, no watchFiles, no
# updateApplications) does not load, and it took the whole desktop down (no bar, no dock). This test keeps that out.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
desk="$root/quickshell/rice-desktop/shell.qml"
launch="$root/bin/rice-desktop"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { n=$((n + 1)); printf 'not ok %d - %s\n' "$n" "$1"; }

# both folders are put in XDG_DATA_DIRS even before Flatpak made them (fp_keep), else the first --user install needs a
# restart of the shell
grep -q 'fp_keep "${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/exports/share"' "$launch" \
  && grep -q 'fp_keep "/var/lib/flatpak/exports/share"' "$launch" \
  && ok "the flatpak folders are in XDG_DATA_DIRS before they exist" \
  || bad "a flatpak --user install waits for a restart (its folder is only added once it exists)"

# the launcher asks for the list (it changes with a read of it)
grep -q 'DesktopEntries.applications.values.filter' "$root/quickshell/rice-desktop/Launcher.qml" \
  && ok "the launcher reads the app list, so it changes when it is read again" \
  || bad "the launcher binds the app model itself"

# nothing the shell cannot load (it would take the whole desktop down: no bar, no dock)
! grep -q 'DesktopEntries.SortMode\|watchFiles\|updateApplications\|onWatchedFilesChanged' "$desk" \
  && ok "the shell does not use DesktopEntries APIs that Quickshell 0.3 does not have" \
  || bad "the shell's DesktopEntries does not load on Quickshell 0.3 (no bar, no dock)"

echo "$n checks"
