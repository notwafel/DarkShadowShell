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
grep -q 'readonly property bool reserve: on && dc.reserve !== false && (!autoHide || pinned)' "$dock" \
  && ok "a dock that hides on hover reserves no room" || bad "the dock still reserves room while it hides"
grep -q '(smartHide && !windowNear) || pinned' "$dock" \
  && ok "the pin holds the dock out" || bad "the pin no longer holds the dock out"
grep -q 'onTriggered: if (!dockMouse.containsMouse && !dock.overPanelItems && !apps.overPanel)' "$dock" \
  && ok "the dock stays while the pointer is on its app menu" || bad "the app menu does not keep the dock out"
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


# The new mode and the two independent timings round-trip through the same helper as the Settings controls.
HOME="$t/home" "$root/bin/desktop-set" dock smartHide on >/dev/null
HOME="$t/home" "$root/bin/desktop-set" dock showMs 40 >/dev/null
HOME="$t/home" "$root/bin/desktop-set" dock hideMs 320 >/dev/null
HOME="$t/home" "$root/bin/desktop-set" state | python3 -c   'import json, sys; d = json.load(sys.stdin)["dock"]; assert d["smartHide"] and d["hover"] and d["showMs"] == 60 and d["hideMs"] == 320'
ok "the window-aware mode and independent timings persist"
HOME="$t/home" "$root/bin/desktop-set" dock behavior near >/dev/null
HOME="$t/home" "$root/bin/desktop-set" dock behavior always >/dev/null
HOME="$t/home" "$root/bin/desktop-set" state | python3 -c 'import json, sys; d = json.load(sys.stdin)["dock"]; assert not d["smartHide"] and not d["hover"]' || bad "the saved config did not match"
ok "the editor switches the two dock flags in one save"

printf '%s\n' '{"dock":{"showMs":140,"hideMs":300}}' >"$t/home/.config/rice/desktop.json"
HOME="$t/home" "$root/bin/desktop-set" migrate
HOME="$t/home" "$root/bin/desktop-set" state | python3 -c 'import json, sys; d = json.load(sys.stdin)["dock"]; assert (d["showMs"], d["hideMs"]) == (140, 300)' || bad "the saved config did not match"
HOME="$t/home" "$root/bin/desktop-set" dock hideMs 380 >/dev/null
HOME="$t/home" "$root/bin/desktop-set" migrate
HOME="$t/home" "$root/bin/desktop-set" state | python3 -c 'import json, sys; assert json.load(sys.stdin)["dock"]["hideMs"] == 380' || bad "the saved config did not match"
ok "saved dock timing survives even when it matches the former defaults"

# Magnifying the app delegates must not move the coordinate system or resize the Wayland window.
magnify="$(sed -n '/^    function updateMagnification()/,/^    }/p' "$dock")"
if [[ "$magnify" == *'list.restLayout.appsStart'* && "$magnify" == *'windowLength - list.restLength'* ]] &&
   grep -q 'restWidth: dock.vert ? dock.thick : list.restLength + 20' "$dock" &&
   grep -q 'restHeight: dock.vert ? list.restLength + 20 : dock.thick' "$dock"; then
  ok "magnification uses resting geometry for both dock orientations"
else
  bad "magnification feeds changes to the layout back into the pointer mapping"
fi

if grep -q 'size: dock.tile' "$dock" && grep -q 'scale: 1 + app.k' "$dock" &&
   grep -q 'ico.x + ico.s' "$dock" && grep -q 'ico.y + ico.s' "$dock"; then
  ok "magnification transforms the fixed-size icon and keeps the larger click target"
else
  bad "magnification resizes the icon texture or loses part of the click target"
fi

HOME="$t/home" "$root/bin/desktop-set" icons fill '#3456AB'
HOME="$t/home" "$root/bin/desktop-set" icons symbolSize 115
HOME="$t/home" "$root/bin/desktop-set" state | python3 -c 'import json, sys; i = json.load(sys.stdin)["icons"]; assert i["fill"] == "#3456AB" and i["symbolSize"] == 115' || bad "the saved config did not match"
ok "the filled icon color and shape symbol size persist"

HOME="$t/home" "$root/bin/desktop-set" widget month on DP-2 500 320
HOME="$t/home" "$root/bin/desktop-set" widget clock on HDMI-A-1
HOME="$t/home" "$root/bin/desktop-set" state | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["clock"]["output"] == "HDMI-A-1"
w = d["widgets"]["month"]
assert w["enabled"] and w["output"] == "DP-2" and (w["x"], w["y"]) == (500, 320)
' || bad "the desktop editor could not assign widgets to individual outputs"
ok "widgets remember the monitor and coordinates saved by the editor"
