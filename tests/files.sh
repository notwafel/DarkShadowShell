#!/usr/bin/env bash
# Files, the shell's app: hidden files on by default (and an older config moved to it once), its own glass and the
# darker blocks setting, and a drawer that reads like this desktop, not Android. Reads the QML as text and runs the
# helper on a throwaway HOME, no Quickshell needed.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app="$root/quickshell/rice-apps/FilesApp.qml"
side="$root/quickshell/rice-apps/FilesSide.qml"
nav="$root/quickshell/rice-apps/NavItem.qml"
helper="$root/bin/rice-apps-helper"
page="$root/quickshell/rice-settings/ApplicationsPage.qml"
shell="$root/quickshell/rice-settings/shell.qml"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
export HOME="$T" XDG_CONFIG_HOME="$T/.config"

# V7.28: hidden files are on unless the config says otherwise, and the app keeps the two glass values when it saves
grep -q 'hidden = j.hidden !== false' "$app" \
  && grep -q 'alpha: files.alpha, panel: files.panel' "$app" \
  && ok "Files shows hidden files unless told otherwise, and a save keeps its glass" \
  || bad "Files still defaults hidden off, or wipes the glass on save"

# an older Files config (no v, hidden off) is moved to the new defaults once, keeping its view and sort
mkdir -p "$T/.config/rice/apps"
printf '{"view":"list","sort":"date","hidden":false}' > "$T/.config/rice/apps/files.json"
python3 "$helper" migrate >/dev/null
python3 - "$T/.config/rice/apps/files.json" <<'PYT' && ok "an older Files config gets hidden files on, its view and sort kept" || bad "the migration lost the old Files config"
import json, sys
j = json.load(open(sys.argv[1]))
assert j["hidden"] is True and j["v"] == 3, j
assert j["view"] == "list" and j["sort"] == "date", j
assert j["alpha"] == 0.72 and j["panel"] == 1, j
PYT
# and running it again changes nothing
python3 "$helper" migrate | grep -q '"changed": false' \
  && ok "the migration is done once" \
  || bad "the migration runs again and again"

# V7.33: a config from the old (v2) default has its nearly-solid 0.9 glass opened to 0.72 once
mkdir -p "$T/.config/rice/apps"
printf '{"view":"grid","hidden":true,"alpha":0.9,"panel":1,"v":2}' > "$T/.config/rice/apps/files.json"
python3 "$helper" migrate >/dev/null
python3 - "$T/.config/rice/apps/files.json" <<'PYT2' && ok "an old Files config gets its glass opened (0.9 -> 0.72) once" || bad "the old glass was left nearly solid"
import json, sys
j = json.load(open(sys.argv[1]))
assert j["v"] == 3 and abs(j["alpha"] - 0.72) < 0.001, j
assert j["view"] == "grid" and j["hidden"] is True, j
PYT2

# V7.28: the app has its own transparency and inside panels, and Settings has the page for them
grep -q 'property real alpha: 0.72' "$app" && grep -q 'property real panel: 1' "$app" \
  && grep -q 'color: files.glass(Theme.surfaceLow)' "$app" \
  && grep -q 'root.app === "files" || root.app === "calc" ? "transparent"' "$root/quickshell/rice-apps/shell.qml" \
  && grep -q 'files.pc(Theme.surfaceC)' "$app" \
  && grep -q '"alpha", 0.72' "$page" && grep -q '"panel", 1' "$page" \
  && grep -q 'idx: 47' "$shell" && grep -q 'pages: \[47, 48\]' "$shell" \
  && ok "Files takes its own glass and inside panels, set in Settings > Applications" \
  || bad "Files has no glass of its own, or Settings has no page for it"

# V7.30: a drive is a soft card of its own: a tinted icon square, the used percentage, a slim bar and the free space
grep -q 'height: rail ? 60 : (usage >= 0 ? 64 : 48)' "$nav" \
  && grep -q 'Math.round(n.usage \* 100) + "%"' "$nav" \
  && grep -q 'visible: !n.rail && n.usage >= 0' "$nav" \
  && grep -q 'Theme.alpha(n.on ? Theme.primary : Theme.ink, n.on ? 0.22 : 0.07)' "$nav" \
  && ok "a drive reads as a card: its icon square, its percentage and a slim bar" \
  || bad "the drives still look like plain folder rows"

# V7.54: the drawer reaches the window edge (the app is one glass panel now), its places still a soft rounded
# selection rather than a Material pill
grep -q 'anchors.margins: 0' "$side" \
  && grep -q 'radius: 0' "$side" \
  && grep -q 'Theme.alpha(Theme.primary, 0.18)' "$nav" \
  && grep -q 'Theme.rM' "$nav" \
  && ok "the Files drawer is flush with the window and keeps a soft rounded selection" \
  || bad "the Files drawer still looks like the Android drawer"


# V7.32: the drive icon is centred in a centred square (it was lifted 9 px out of it), so the tile no longer drifts up
grep -q 'anchors.verticalCenterOffset: 0' "$nav" \
  && grep -q 'anchors.topMargin: 5' "$nav" \
  && grep -q 'V7.32: the square stays centred and the icon sits in it' "$nav" \
  && ok "a drive's icon is centred in its tinted square, not drifting up" \
  || bad "the drive icon still drifts up inside its square"

# the icons of the apps are all drawn: one drawing that fails (the Calculator's pad) left the app menu without icons
python3 "$helper" icons | grep -q 'darkshadow-calc.svg' && [ -s "$T/.local/share/icons/hicolor/scalable/apps/darkshadow-calc.svg" ] \
  && ok "every app icon is drawn, the Calculator's too" || bad "an app icon is missing (the Calculator's pad?)"

# V7.32: the window is clear and the card is the only dark layer (it used to stack two, dark with no blur to show)
grep -q 'root.app === "files" || root.app === "calc" ? "transparent" : Theme.surface' "$root/quickshell/rice-apps/shell.qml" \
  && ok "Files is one glass layer, not two (lighter, and the blur shows)" \
  || bad "Files still stacks the window colour under its card"

# V7.32: the details pane loads once the width settles, not every animation frame
grep -q 'onWidthChanged: loadT.restart()' "$root/quickshell/rice-apps/FilesDetails.qml" \
  && grep -q 'Timer { id: loadT; interval: 90' "$root/quickshell/rice-apps/FilesDetails.qml" \
  && ok "the details pane (the i button) loads once, so its slide is smooth" \
  || bad "the details pane still reloads on every width frame (stuttering)"

# V7.31: the list/grid switch selects an inset pill, so no square corners
seg="$root/quickshell/rice-apps/Seg.qml"
grep -q 'anchors.fill: parent; anchors.margins: 3' "$seg" && grep -q 'radius: Theme.sq ? 0 : (height / 2)' "$seg" \
  && ! grep -q 'radius: Theme.sq ? 0 : (0)' "$seg" \
  && ok "the grid / list switch rounds the selected part (no square corners)" \
  || bad "the grid / list switch still shows square corners"

# V7.31: the menus are the same glass as the app
ov="$root/quickshell/rice-apps/Overlay.qml"
grep -q 'property real glass: 1' "$ov" && grep -q 'Theme.alpha(Theme.surfaceHigh, ov.glass)' "$ov" \
  && grep -q 'Overlay { glass: loader.item && loader.item.alpha !== undefined' "$root/quickshell/rice-apps/shell.qml" \
  && ok "the Files menus (right click, the three dots) are see-through like the window" \
  || bad "the Files menus are still solid blocks"

# V7.36: opening the details pane animates the window width; the tiles glide to their new cells instead of jumping,
# and the pop-in of a new folder is left alone (the Behaviour only turns on after the first layout)
grep -q 'Behavior on x { enabled: c.laid' "$root/quickshell/rice-apps/Cell.qml" \
  && grep -q 'Behavior on y { enabled: c.laid' "$root/quickshell/rice-apps/Cell.qml" \
  && grep -q 'Behavior on x { enabled: c.laid' "$root/quickshell/rice-apps/Line.qml" \
  && grep -q 'Qt.callLater(function() { c.laid = true })' "$root/quickshell/rice-apps/Cell.qml" \
  && ok "the files glide when the details pane resizes the window" \
  || bad "the files still jump to their new cells"

# V7.36: Home <-> Recent only changes the mode, so it had no animation; every place animates now
fv="$root/quickshell/rice-apps/FilesView.qml"
grep -q 'function onModeChanged()' "$fv" && grep -q 'enterA.restart()' "$fv" \
  && ok "Home <-> Recent slides in like every other place" \
  || bad "switching to Recent still has no animation"

# V7.36: the menus and the dialogs take a still of the app behind them and blur it (the compositor cannot blur
# inside a window), and the Files settings can turn that frost off
grep -q 'component Frosted: Item' "$ov" && grep -q 'blurEnabled: true' "$ov" \
  && grep -q 'sourceItem: fr.from' "$ov" \
  && grep -q 'blurMenu: loader.item && loader.item.menuBlur !== undefined' "$root/quickshell/rice-apps/shell.qml" \
  && grep -q 'menuBlur: files.menuBlur' "$app" \
  && grep -q 'Frost the menus' "$page" \
  && ok "the right-click menu and the dialogs are frosted, with a switch in Settings" \
  || bad "the menus are still flat glass or the frost has no setting"

# V7.36: the delete-forever dialog was a grey slab with a heavy scrim; it is the same glass as the menus now
grep -q 'Theme.alpha("#000000", 0.28)' "$ov" \
  && grep -q 'color: ov.blurMenu && ov.shot ? "transparent" : Theme.surfaceHigh' "$ov" \
  && ok "the confirm dialogs are glass, not a grey slab" \
  || bad "the confirm dialogs are still grey"

# V7.36: Settings > Applications > Default apps: the everyday kinds, each with the apps that can open it, and the
# choice goes through xdg-mime (the same list the rest of the system reads)
mkdir -p "$T/.local/share/applications"
printf '[Desktop Entry]\nType=Application\nName=Test Browser\nExec=true %%u\nMimeType=x-scheme-handler/https;text/html;\n' > "$T/.local/share/applications/test-browser.desktop"
printf '[Desktop Entry]\nType=Application\nName=Test Editor\nExec=true %%F\nMimeType=text/plain;\n' > "$T/.local/share/applications/test-editor.desktop"
python3 "$helper" defapps | python3 -c '
import json, sys
d = json.load(sys.stdin)
cat = {c["key"]: c for c in d["cats"]}
assert cat["web"]["apps"][0]["id"] == "test-browser.desktop", cat["web"]
assert cat["text"]["apps"][0]["id"] == "test-editor.desktop", cat["text"]
assert cat["files"]["name"] == "Files", cat["files"]["name"]
' && ok "the default apps list finds a browser for links and an editor for text" \
  || bad "the default apps list does not pair apps with their kinds"
dpage="$root/quickshell/rice-settings/DefaultAppsPage.qml"
grep -q 'defapps' "$dpage" && grep -q 'page.pick(cat.modelData, modelData.id)' "$dpage" \
  && grep -q 'idx: 48; cur: win.page; page: Component { DefaultAppsPage' "$shell" \
  && grep -q 'pages: \[47, 48\]' "$shell" \
  && ok "Default apps is a page in Settings > Applications and sets the choice" \
  || bad "the Default apps page is not wired into Settings"

# V7.37.1: no drop shadow behind the right-click menu (it looked like a dark slab); the blur itself is the glass,
# and its strength is a setting
! grep -q 'Qt.rgba(0, 0, 0, 0.28)' "$ov" \
  && grep -q 'blur: fr.amount' "$ov" \
  && grep -q 'Menu blur strength' "$page" \
  && grep -q 'menuBlurAmount: files.menuBlurAmount' "$app" \
  && ok "the menu has no shadow, and its blur strength is set in Settings" \
  || bad "the menu still has a shadow, or the blur strength cannot be set"

# V7.37.1: choosing a browser (or a player) sets it for every kind in that category, not just one, and it shows at
# once; a missing default that hides its mime types is still listed as the chosen one
mkdir -p "$T/bin"
cat > "$T/bin/xdg-mime" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >> "$HOME/xdglog"
exit 0
SH
chmod +x "$T/bin/xdg-mime"
PATH="$T/bin:$PATH" python3 "$helper" defapps set test-editor.desktop "text/plain,text/markdown" | python3 -c 'import json,sys; assert json.load(sys.stdin)["ok"] is True'
cnt=$(grep -c '^default test-editor.desktop text/' "$T/xdglog")
[ "$cnt" = 2 ] && grep -q 'page.pick(cat.modelData, modelData.id)' "$dpage" \
  && ok "choosing an app sets every kind in its category at once" \
  || bad "choosing an app only sets one kind"

# V7.42: a window cannot blur what is behind an element inside it, so the menu frosts the composited screen around
# the window instead: the app or the desktop behind the Files window is in that still, and Hyprland says where the
# window sits on its monitor. Everywhere else the app's own still stays as the fallback
sc="$root/quickshell/rice-apps/ScreenFrost.qml"
grep -q 'ScreencopyView {' "$sc" \
  && grep -q 'captureSource: sf.screen' "$sc" \
  && grep -q 'hideSource: true' "$sc" \
  && grep -q 'sourceRect: Qt.rect(sf.winX + sf.area.x, sf.winY + sf.area.y' "$sc" \
  && grep -q 'Hyprland.activeToplevel' "$ov" \
  && grep -q 'Hyprland.toplevels.values' "$ov" \
  && grep -q 'visible: ov.blurMenu && ov.scrGeo !== null && frScr.ready && menu.visible' "$ov" \
  && grep -q 'visible: ov.blurMenu && (ov.scrGeo === null || !frScr.ready) && ov.shot !== null && menu.visible' "$ov" \
  && ok "the menu blurs the real screen behind the window, another app included" \
  || bad "the menu still blurs only the app's own scene (no backdrop blur)"

# V7.48: the menu is a real popup window of the app, and Hyprland's decoration:blur:popups (already on) blurs it, the
# same setting that frosts the dock's menus; the in-window still is only the fallback elsewhere
ms="$root/quickshell/rice-apps/MenuSurface.qml"
grep -q 'PopupWindow {' "$ms" \
  && grep -q 'anchor.window: holder' "$ms" \
  && grep -q 'layerMenu.open(items, p.x, p.y, menuW)' "$ov" \
  && grep -q 'decoration = { blur = { popups = true' "$root/config/hypr/hyprland.lua" \
  && ! grep -q 'rice-files-menu' "$root/bin/desktop-set" \
  && ok "the Files menu is a popup, blurred by the compositor like the dock's menus" \
  || bad "the Files menu is not a popup, so Hyprland cannot blur behind it"

# V7.54: a click inside the app but outside the popup closes the menu, the menu is kept inside the window instead of
# being placed off it near an edge, and no focus grab is used (it could not keep the popup, so it stayed shut)
grep -q 'ov.layerMenu !== null && ov.layerMenu.opened' "$ov" \
  && grep -q 'Math.min(W - mw - 8, nx)' "$ms" \
  && ! grep -q 'HyprlandFocusGrab' "$ms" \
  && ok "a click outside the popup closes the menu, it stays inside the window, and no focus grab breaks it" \
  || bad "the popup stays up on an outside click, opens off the window, or a focus grab broke it"

# the still is one frame of the monitor, placed under the menu exactly where the window sits on it
grep -q 'return { x: t.lastIpcObject.at\[0\] - m.x, y: t.lastIpcObject.at\[1\] - m.y' "$ov" \
  && grep -q 'screenNamed(m.name)' "$ov" \
  && ok "the screen still is cropped to the menu under the window" \
  || bad "the screen still is not placed under the window"

# V7.42: a press anywhere in the window puts the menu away, not only a right click, and it reopens at the new click;
# clicking another app takes the focus away, and that puts it away too
grep -q 'visible: menu.open' "$ov" && grep -q 'onPressed: ov.closeMenu()' "$ov" \
  && grep -q 'function onActiveChanged() { if (!Window.window.active' "$ov" \
  && grep -q 'menu.ox = p.x; menu.oy = p.y' "$ov" \
  && ok "the menu goes away on any click and reopens where you clicked" \
  || bad "the menu stays up on a left click, or reopens at a stale place"

# V7.44: the box you drag on the empty space is a child of the view itself, so it is painted above every tile and
# takes its files from the tiles it touches (the old cell math put the selection a column off)
grep -q 'parent: b.view' "$root/quickshell/rice-apps/Band.qml" \
  && grep -q 'mapToItem(b.view.contentItem, 0, 0)' "$root/quickshell/rice-apps/Band.qml" \
  && grep -q 'function pick()' "$root/quickshell/rice-apps/Band.qml" \
  && ok "the drag box is drawn above the files and picks the tiles it touches" \
  || bad "the drag box is still hidden under the icons, or picks by the wrong math"

# V7.44: the details pane sits beside the files again (it covered the last columns and read as over the icons)
grep -q 'anchors.right: det.left' "$root/quickshell/rice-apps/FilesApp.qml" \
  && grep -q 'anchors.rightMargin: 20$' "$root/quickshell/rice-apps/FilesApp.qml" \
  && ! grep -q 'color: d.fa.glass(Theme.surfaceLow)' "$root/quickshell/rice-apps/FilesDetails.qml" \
  && ok "the details pane sits beside the files, not over them" \
  || bad "the details pane still covers the files"

# V7.42: the frost is ours now, so Menu blur strength is the blur itself, not a tint on the compositor's
grep -q 'blur: sf.amount' "$sc" && grep -q 'amount: ov.blurAmount' "$ov" \
  && grep -q 'Menu blur strength' "$page" \
  && ok "Menu blur strength changes the menu's blur for real" \
  || bad "Menu blur strength does nothing on the menu"

# V7.44: Settings writes files.json; a running Files has to take the new strength and the new glass at once
grep -q 'watchChanges: true' "$app" && grep -q 'onFileChanged: reload()' "$app" \
  && grep -q 'files.applyLook(JSON.parse(text()))' "$app" \
  && grep -q 'function applyLook(j)' "$app" \
  && ok "a change in Settings reaches the Files that is already open" \
  || bad "Settings still only changes the next Files window"

# V7.44: the menu's frost is a crop of the screen in window coordinates, so the card fades: a scaling card left the
# blur behind its corners for the whole animation. The old screen frame is dropped when a menu opens (never stale)
grep -q 'V7.44: the frost is a crop of the screen' "$ov" \
  && ! grep -qE 'scale: open \? 1 : 0\.9$' "$ov" \
  && grep -q 'cap.captureFrame()' "$sc" \
  && ! grep -q 'cap.captureSource = null' "$sc" \
  && ok "the menu fades, and its screen still is this opening's, not the last one" \
  || bad "the menu still scales over a frozen crop, or shows the previous menu's backdrop"
