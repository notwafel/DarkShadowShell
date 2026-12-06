#!/usr/bin/env bash
# The dock keeps its room only while it can be seen, its app menu keeps it out, and a fresh install pins only apps
# that are installed. Reads the QML and Python as text, no Quickshell needed.
# shellcheck disable=SC2015  # ok/bad are if-then-else after a test and both exit
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dock="$root/quickshell/rice-desktop/Dock.qml"
apps="$root/quickshell/rice-desktop/DockApps.qml"
page="$root/quickshell/rice-settings/InterfacePage.qml"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

# it keeps room only while it stays out: no hover-to-reveal, or held open with its pin (the pin and Pinned on startup
# stay: Settings > Dock, since V4.95)
grep -q 'readonly property bool reserve: on && dc.reserve !== false && (!coverable || pinned) && (!autoHide || pinned)' "$dock" \
  && ok "a dock that hides on hover, or when an app covers it, reserves no room" || bad "the dock still reserves room while it hides"
grep -q 'const open = pinned || hovering || apps.open || edit.open || editing' "$dock" \
  && grep -q 'if (open) return true' "$dock" \
  && ok "the pin and the pointer hold the dock out, even behind a window" || bad "the pin or the pointer no longer brings the dock back"
grep -q 'hideTimer; interval: dock.hideWaitMs; onTriggered: if (!dockMouse.containsMouse && !dock.overPanelItems && !apps.overPanel)' "$dock" \
  && ok "the dock stays while the pointer is on its app menu" || bad "the app menu does not keep the dock out"
# V7.26: a window over the dock's edge makes it step away with Infinite Desktop off too
grep -q 'readonly property bool coverable: on && hideOver && Wm.hypr' "$dock" \
  && ok "the dock hides behind a covering window without Infinite Desktop" \
  || bad "the dock only hides behind a window with Infinite Desktop on"
# ...but a dock that hides on hover still hides on hover: the covering rule is for one that stays out
grep -q 'if (autoHide) return false' "$dock" \
  && grep -q 'return !(coverable && covered)' "$dock" \
  && ok "a dock that stays out hides only behind a window; one that hides on hover still hides" \
  || bad "the covering rule keeps the dock out forever, or never hides it"
grep -q 'running: dock.coverable && !dock.autoHide' "$dock" \
  && grep -q 'Timer { interval: 450; repeat: true; running: dock.coverable' "$dock" \
  && ok "hyprctl is only polled when the dock stays out behind windows" \
  || bad "the dock polls hyprctl every 450 ms even while it hides on hover"
# V7.27: a window opening, moving or floating away is read at once, not at the next 450 ms poll
grep -q '^import Quickshell.Hyprland$' "$dock" \
  && grep -q 'function onRawEvent(event)' "$dock" \
  && grep -q "id: winPoke; interval: 40" "$dock" \
  && ok "the dock listens to Hyprland, so a window at its edge is noticed at once" \
  || bad "the dock still waits up to 450 ms for the next window read"
# V7.22: the hide timer restarts whenever the dock can hide, so hovering cannot latch true when only "hide behind an
# app" is on (then the dock worked a few times and never stepped away again)
grep -q 'if (dock.hideable && !edit.open) hideTimer.restart()' "$dock" \
  && grep -q 'else if (dock.hideable && !edit.open && !dockMouse.containsMouse) hideTimer.restart()' "$dock" \
  && ok "the dock hides again after hovering when a window covers it" || bad "hovering still latches the dock out"
# V7.27: Settings > Dock > Show and hide speed: one slider for the slide and the wait before it goes
grep -q 'readonly property int slideMs: Math.round(260 \* speedK)' "$dock" \
  && grep -q 'Behavior on t { NumberAnimation { duration: dock.slideMs; easing.type: Easing.OutCubic } }' "$dock" \
  && grep -q 'readonly property int hideWaitMs: dc.hideWait !== undefined' "$dock" \
  && ok "the speed slider moves the slide, and the wait before it hides is your own" \
  || bad "the dock still waits before it hides, or its slide is still fixed at 260"
# V7.27: the window stays mapped and takes no input while it is out of sight, so showing it is only the slide
grep -q 'visible: dock.on' "$dock" \
  && grep -q 'mask: (dockWin.fullscreenWin || !down) ? goneRegion : (dock.mag > 0 ? magRegion : null)' "$dock" \
  && grep -q 'Region { id: goneRegion; item: gone }' "$dock" \
  && grep -q 'exclusionMode: dock.reserve && down ? ExclusionMode.Normal : ExclusionMode.Ignore' "$dock" \
  && ok "the dock window waits mapped and out of the way, so it appears without the compositor's pause" \
  || bad "the dock window is still unmapped while hidden, so showing it waits for the compositor"
grep -q '"speed": 65, "hideWait": 60' "$root/bin/desktop-set" \
  && grep -q 'cmd == "dock" and a\[2\] == "hideWait"' "$root/bin/desktop-set" \
  && grep -q 'dock", "hideWait", Math.round(x)' "$root/quickshell/rice-settings/InterfacePage.qml" \
  && grep -q 'ep.dk.setKey("hideWait", Math.round(v / 20) \* 20)' "$root/quickshell/rice-desktop/EditPanel.qml" \
  && ok "the wait before it hides is a dock setting too, shown in Settings and Edit dock" \
  || bad "the wait before it hides cannot be set from Settings"
grep -q '"speed": 65' "$root/bin/desktop-set" \
  && grep -q 'cmd == "dock" and a\[2\] == "speed"' "$root/bin/desktop-set" \
  && grep -q 'dock", "speed", Math.round(x)' "$root/quickshell/rice-settings/InterfacePage.qml" \
  && grep -q 'ep.dk.setKey("speed", Math.round(v / 5) \* 5)' "$root/quickshell/rice-desktop/EditPanel.qml" \
  && ok "the speed is a dock setting, stored as a number and shown in Settings" \
  || bad "the speed cannot be set from Settings, or is stored as on/off"
grep -q '^import Quickshell.Io$' "$dock" \
  && ok "the dock imports the Process type it uses" || bad "the dock uses Process without Quickshell.Io"
grep -q 'am.overPanel = hovered' "$apps" && ok "the app menu reports the pointer on its card" || bad "overPanel is not wired"
# the pointer on an icon: the panel's HoverHandler keeps it (dockMouse lost it there, so the dock hid and came back)
grep -q 'dock.overPanelItems = hovered' "$dock" && ok "the icons keep the dock out" || bad "the dock flickers over its icons"
( grep -q 'DesktopEntries.heuristicLookup(id) === null' "$page" && grep -q 'l.concat(gone)' "$page" ) \
  && ok "the pins list knows the apps that are gone" || bad "no gone pins"

# the default pins: only the apps that have a .desktop file. The script is run (not copied): a NameError at import,
# like desktop_id below DEFAULTS, gives an empty list and used to pass this check.
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
mkdir -p "$t/a/applications" "$t/b/applications" "$t/home"
: >"$t/a/applications/kitty.desktop"; : >"$t/b/applications/steam.desktop"
if ! out="$(HOME="$t/home" XDG_DATA_DIRS="$t/a:$t/b" XDG_DATA_HOME="$t/none" "$root/bin/desktop-set" state 2>&1)"; then
  bad "desktop-set does not run: $out"
fi
out="$(printf '%s' "$out" | python3 -c 'import json, sys; print(" ".join(json.load(sys.stdin)["dock"]["apps"]))')"
[ "$out" = "kitty steam" ] && ok "a default pin needs its .desktop file" || bad "the default pins are: $out"
# Settings > Dock > Show pin button: off until it is turned on
grep -q 'dc.pinButton === true' "$dock" && ok "the pin button is off until it is turned on" || bad "the pin button still shows by default"
grep -q '"pinButton": false' "$root/settings/rice/desktop.json" && ok "the shipped settings keep the pin button off" || bad "the shipped settings show the pin button"
grep -q '"pinButton": False' "$root/bin/desktop-set" && ok "a config made by desktop-set keeps the pin button off" || bad "desktop-set turns the pin button on"

# V7.21: an old config (media and now text on) is turned off once, and written back so the dock sees it
mkdir -p "$t/home/.config/rice"
printf '%s' '{"rev":1,"dock":{"enabled":true,"media":true,"nowText":true}}' >"$t/home/.config/rice/desktop.json"
out="$(HOME="$t/home" XDG_DATA_DIRS="$t/a:$t/b" XDG_DATA_HOME="$t/none" "$root/bin/desktop-set" state 2>&1)"
on="$(printf '%s' "$out" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["dock"]["media"], d["dock"]["nowText"], d["rev"])')"
[ "$on" = "False False 2" ] && ok "an old dock config starts with media and now text off" || bad "the old dock config was not migrated: $on"
grep -q '"media": false' "$t/home/.config/rice/desktop.json" && ok "the migration is written back for the dock" || bad "the migrated config was not saved"

# V7.22: the Settings preview is the real dock's geometry (cell = tile + 12, thick = tile + 26, radius capped at 26,
# 10 px from the edge), so it matches the dock in every style
grep -q 'cell: tile + 12 \* scale' "$page" \
  && grep -q 'thick: tile + 26 \* scale' "$page" \
  && grep -q 'Math.min(thick / 2, 26 \* scale)' "$page" \
  && grep -q 'margin: full ? 0 : 10 \* scale' "$page" \
  && ok "the dock preview uses the real dock's geometry" || bad "the preview drifts from the real dock"

# V7.44: the dock's right-click menu is frosted like the desktop menu (Hyprland layer rules), so it is not a grey slab
grep -q 'rice-dock-edit-blur' "$root/bin/desktop-set" \
  && grep -q 'rice-dock-edit-blur' "$root/config/hypr/rice-dock.lua" \
  && grep -q 'grep -q rice-dock-edit' "$root/quickshell/rice-desktop/DockEdit.qml" \
  && grep -q 'NPal { id: pal; theme: "shell"; alpha: 0.72 }' "$root/quickshell/rice-desktop/DockEdit.qml" \
  && grep -q 'NPal { id: pal; theme: "shell"; alpha: 0.72 }' "$root/quickshell/rice-desktop/DeskMenu.qml" \
  && ok "the dock and desktop menus are see-through and blurred behind, like the desktop menu should be" \
  || bad "the dock menu is still an opaque grey slab with nothing blurred behind it"

# V7.56: the desktop menu's Files/Terminal/Browser/Music/Photos draw the same custom glyph on a soft shape as
# Screenshot/Edit widgets/Settings (before, a mix of real app pictures and glyphs looked patched together)
dm="$root/quickshell/rice-desktop/DeskMenu.qml"
grep -q '{ a: "", i: "folder", g: 0xF024B, n: "Files"' "$dm" \
  && grep -q '{ a: "", i: "terminal", g: 0xF018D, n: "Terminal"' "$dm" \
  && grep -q '{ a: "", i: "public", g: 0xF0AC, n: "Browser"' "$dm" \
  && grep -q '{ a: "", i: "music_note", g: 0xF075A, n: "Music"' "$dm" \
  && grep -q '{ a: "", i: "photo_library", g: 0xF02E9, n: "Photos"' "$dm" \
  && ! grep -q 'a: "darkshadow-files"' "$dm" \
  && ok "Files/Terminal/Browser/Music/Photos in the desktop menu use the same glyph icons as the rest" \
  || bad "the desktop menu still mixes real app pictures with glyph icons"

