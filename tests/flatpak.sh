#!/usr/bin/env bash
# Flatpak apps in the launcher: Quickshell reads the .desktop files once, when the shell starts. A `flatpak install
# --user` writes its own file into ~/.local/share/flatpak/exports/share/applications, and the system one into
# /var/lib/flatpak/exports/share/applications, which are inside no folder Quickshell watches: the app showed up only
# after a reboot. Here the shell looks at those two folders once a second and reads the app list again when it changes.
# It also holds both in XDG_DATA_DIRS for what it starts (a session without /etc/profile.d did not know them).
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
desk="$root/quickshell/rice-desktop/shell.qml"
launch="$root/bin/rice-desktop"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { n=$((n + 1)); printf 'not ok %d - %s\n' "$n" "$1"; }

grep -q 'onWatchedFilesChanged: apps.updateApplications()' "$desk" \
  && ok "the app list is read again when a desktop file appears" \
  || bad "nothing asks Quickshell to read the apps again"

# both folders, the --user one and the system one, read in the shell and put into XDG_DATA_DIRS by the launcher
grep -q 'flatpak/exports/share/applications' "$desk" && grep -q 'flatpak/exports/share' "$launch" \
  && ok "the flatpak folders are watched, and their desktop files are known" \
  || bad "a flatpak --user install waits for a reboot (its folder is not watched)"

# the folders are watched, not a .desktop file: Flatpak writes one file per app, and the name that lists them.
# (BSD grep has no -A in a pipe here, so the two names are looked for in the file, once each)
[ "$(grep -c 'function flatAppDirs' "$desk")" = 1 ] && [ "$(grep -c 'apps.watchFiles = flatAppDirs()' "$desk")" = 1 ] \
  && ok "the watched paths are the folders, made anew for each read" \
  || bad "the watched paths are not the flatpak folders"
# and the launcher's list follows a new read (a binding on the app model itself never changed: the install needed a
# reboot). It reads the list, so it changes with it
grep -q 'DesktopEntries.applications.values.filter' "$root/quickshell/rice-desktop/Launcher.qml" \
  && ok "the launcher asks for the app list, so it changes when the list is read again" \
  || bad "the launcher still binds the app model itself"

echo "$n checks"
