#!/usr/bin/env bash
# The card's contents are drawn out with the shape, not faded in after it: the island's card faces, the bar's own
# cards and the Wi-Fi / Bluetooth / sound / power menus are opaque from the first frame and their growing clip
# reveals the text and icons. Reads the QML as text, no Quickshell needed.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
isl="$root/quickshell/rice-desktop/DynIsland.qml"
pop="$root/quickshell/rice-desktop/BarPop.qml"
drop="$root/quickshell/rice-desktop/DropCard.qml"
bar="$root/quickshell/rice-desktop/Bar.qml"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

grep -q 'opacity: inCard ? (act ? 1 : 0)' "$isl" \
  && ok "the island's card faces are opaque, revealed by the card's clip" \
  || bad "the island still fades its card contents in after the shape"

grep -q 'opacity: bp.cf' "$pop" && ! grep -q '(bp.openE - 0.45)' "$pop" \
  && ok "the bar's cards carry their content as the shape grows" \
  || bad "the bar's cards still fade content in once open"

grep -q 'width: dc.openW; height: dc.openH' "$drop" && ! grep -q '(dc.openE - 0.45)' "$drop" \
  && ok "the Wi-Fi / Bluetooth / sound / power menus carry their content as the shape grows" \
  || bad "the menus still fade content in once open"

# V7.24: the island's notification card grows out of the bar pill that Side names (left / middle / right)
grep -q 'noteMid: !isl.noteLook || !isl.nf' "$isl" && grep -q 'leftMid: zl.any' "$bar" \
  && ok "the island's notification card grows out of the bar pill its Side names (left / middle / right)" \
  || bad "the island's notification card ignores the Side setting"

# V7.27: a notification on screen yields when the island is asked for, so the Side setting cannot lock the island
grep -q 'function dropNote()' "$isl" \
  && grep -q 'hoverToday = false; dropNote()' "$isl" \
  && grep -q 'if (note && hov.hovered)' "$isl" \
  && grep -q 'if (isl.infoOpen || isl.pinned || isl.hovering) return' "$isl" \
  && ok "a notification yields to the island (its card, its pointer); it cannot take over an open one" \
  || bad "a notification still wins the island's card, whatever its Side, or takes over an open island"

# V7.27: a click inside a card keeps it -- a hole in its background must not read as a click beside it
grep -q 'MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }' "$isl" \
  && ok "a click on the card's background keeps the card; only a click beside it closes the island" \
  || bad "a click on the card's background still falls through and closes the island"

# V7.27: the island's cards cross when you move between them, and Lyrics gives the words room
grep -q 'duration: fc.act ? 170 : (fc.inCard ? 90 : 60)' "$isl" \
  && grep -q 'transform: Translate { y: fc.inCard && !fc.act ? 8 : 0' "$isl" \
  && ok "moving between the island's cards is a motion (the old face leaves, the new one rises in)" \
  || bad "the island's cards still swap their faces in one frame"
grep -q 'cardMode === "media" && mediaLyr ? 212 : 184' "$isl" \
  && grep -q 'height: Math.max(60, parent.height - 76 - 52)' "$isl" \
  && ok "Lyrics grows the card a little and the words take the room" \
  || bad "picking Lyrics still leaves the card the player's size"

# V7.28: the island's own glass and the darker blocks inside it are two settings, apart from the bar's transparency
ip="$root/quickshell/rice-settings/IslandPage.qml"
grep -q '"island_alpha": 0.72, "island_panel": 0.38' "$root/bin/rice-bar" \
  && grep -q 'island_alpha' "$ip" && grep -q 'island_panel' "$ip" \
  && grep -q 'bc.island_alpha' "$bar" \
  && grep -q 'readonly property real panelA' "$isl" \
  && grep -q 'readonly property color panelC' "$isl" \
  && grep -q 'pal.container.r' "$isl" \
  && grep -q 'readonly property color islGlass' "$bar" \
  && ok "the island's glass and the blocks inside it are separate settings (Dynamic island > Glass)" \
  || bad "the island's transparency is still tied to the bar, or the inside panel has no setting"

# V7.30: the launcher's results can leave files and the web out (Settings > Launcher > Search results)
rp="$root/quickshell/rice-settings/RofiPage.qml"
ln="$root/quickshell/rice-desktop/Launcher.qml"
grep -q '"files": True, "web": True' "$root/bin/rice-rofi" \
  && grep -q '"transparency", "blur", "icons", "files", "web"' "$root/bin/rice-rofi" \
  && grep -q 'I18n.t("Files from your home")' "$rp" && grep -q 'I18n.t("Search the web")' "$rp" \
  && grep -q 'readonly property bool filesOn' "$ln" && grep -q 'readonly property bool webOn' "$ln" \
  && grep -q 'ln.filesOn && fq === filesFor' "$ln" && grep -q 'ln.webOn && q !== ""' "$ln" \
  && ok "the launcher can leave files and the web out of its results (Settings > Launcher > Search results)" \
  || bad "the launcher always searches files and the web"

# V7.30: a right click opens the desktop menu on every monitor, and "Widgets here" moves the widgets to that monitor
grep -q 'model: Quickshell.screens' "$root/quickshell/rice-desktop/DeskMenu.qml" \
  && grep -q 'dm.show(m.x, m.y, modelData)' "$root/quickshell/rice-desktop/DeskMenu.qml" \
  && grep -q 'n: "Widgets here"' "$root/quickshell/rice-desktop/DeskMenu.qml" \
  && grep -Fq 'widgets \"" + dm.here' "$root/quickshell/rice-desktop/DeskMenu.qml" \
  && ok "the desktop menu opens on every monitor, and the widgets can be moved to that monitor from it" \
  || bad "the desktop menu (or the widget editor) only works on the main screen"

# V7.30: the widgets hide when a window takes (nearly) the whole screen -- 90% on the Infinite Desktop, where every
# window floats -- and they go quickly
grep -q 'cover_frac(c, rect) < 0.90' "$root/bin/rice-busy" \
  && grep -q 'duration: w.hidden ? 130 : 380' "$root/quickshell/rice-desktop/WidgetWindow.qml" \
  && ok "the widgets hide at 90% of the screen, and the fade out is quick" \
  || bad "the widgets still hide for a window that barely covers the desktop, or the fade is slow"

# V7.27: the bell in the right island opens the control center, so it is the control center's sliders, not a bell
cc="$root/quickshell/rice-desktop/ControlCenter.qml"
grep -Fq 'name: "tune"; glyph: "\uf1de"' "$bar" \
  && ok "the bar's bell reads as the control center it opens (the sliders, as macOS has)" \
  || bad "the bar still shows a bell for the control center"

# V7.27: the control center takes the bar's palette (like the Wi-Fi menu) and its switches are one strip, like the
# island's Today / System pills
grep -q 'NPal { id: pal; theme: "shell"' "$cc" \
  && grep -q 'id: grid' "$cc" \
  && grep -q 'color: on ? cc.primary : (tm.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")' "$cc" \
  && ok "the control center is the bar's own panel, its switches one strip with solid pills when on (the island's tabs)" \
  || bad "the control center still uses another palette or a grid of separate cards"

# V7.27: right-clicking another tray icon folds the last menu back quickly, then grows the new one from its icon
tray="$root/quickshell/rice-desktop/TrayMenu.qml"
grep -q 'function show(it, x) {' "$tray" \
  && grep -q 'tmu.quick = false; tmu.open = true' "$tray" \
  && grep -q 'duration: tmu.quick ? 190' "$tray" \
  && ok "another tray icon's menu takes the old one down first, then animates out of its own icon" \
  || bad "a tray menu on screen still swaps its rows in one frame for the next app"

# V7.25: the menus are drawn out of the bar like the island (opaque shape), not a dot that fades in/out
grep -q 'readonly property real seed' "$drop" && ! grep -q 'tc \* 6' "$drop" \
  && ok "the menus are drawn out of the bar, closing is the same motion backwards (no dot fade)" \
  || bad "the menus still fade a dot in and out instead of drawing the card out of the bar"

# V7.25: the island's notification uses the shell/island palette, not the Notifications Theme (that is for pop-ups)
grep -q 'theme: "shell"; alpha: isl.pal' "$isl" && ! grep -q 'nf ? isl.nf.theme' "$isl" \
  && ok "the island's notification is the same color as the bar panels, not the pop-up theme" \
  || bad "the island's notification still takes the Notifications Theme color"

# V7.26: a card's face stays while the card shrinks, so its text leaves with the shape, not before it
grep -q 'inCard ? (isl.cardMode === name && (isl.big || card.tc > 0.005))' "$isl" \
  && grep -q 'scale: inCard ? 1 : (act ? 1 : 0.94)' "$isl" \
  && ok "the island's card keeps its content while it closes (the shrink carries it, as opening does)" \
  || bad "the island's card still hides its content before the shape closes, or scales it"

# V7.26: the bar's own cards (right side of the bar: weather, system, date, music) are drawn out of the bar too
grep -q 'readonly property real seed' "$pop" && ! grep -q 'Math.min(1, bp.t \* 6)' "$pop" \
  && ok "the bar's own cards are drawn out of the bar, closing is the same motion backwards (no dot fade)" \
  || bad "the bar's own cards still fade a dot in and out"

# V7.26: the tray's app menu moves like the Wi-Fi menu (shape out of the icon, closing backwards), no scale fade
grep -q 'readonly property real seed' "$root/quickshell/rice-desktop/TrayMenu.qml" \
  && ! grep -q 'opacity: Math.min(1, t \* 1.6)' "$root/quickshell/rice-desktop/TrayMenu.qml" \
  && ! grep -q 'xScale: 0.86' "$root/quickshell/rice-desktop/TrayMenu.qml" \
  && ok "the tray's app menu is drawn out of the icon like the Wi-Fi menu, and closes the same way" \
  || bad "the tray's app menu still scales and fades instead of drawing out of the icon"


# V7.31: the control center closes with Esc and uses the island's motion
cc="$root/quickshell/rice-desktop/ControlCenter.qml"
grep -q 'Keys.onEscapePressed: cc.open = false' "$cc" && grep -q 'cc.open ? WlrKeyboardFocus.OnDemand' "$cc" \
  && grep -q 'easing.type: Easing.InOutCubic' "$cc" && grep -q '(1 - cc.et) \* 20' "$cc" \
  && ok "the control center closes with Esc and slides in like the Wi-Fi menu" \
  || bad "the control center still ignores Esc or appears without motion"

# V7.31: notifications obey Time on screen, and an unknown side can never land in the middle
nf="$root/quickshell/rice-desktop/Notifs.qml"; nc="$root/quickshell/rice-desktop/NotifCard.qml"
grep -q 'return x === "left" || x === "center" ? x : "right"' "$nf" \
  && grep -q 'right: nfy.posX !== "left" && nfy.posX !== "center"' "$nf" \
  && grep -q 'Math.min(app, user)' "$nc" \
  && ok "notifications stay on the right, and Time on screen cuts a long app timeout" \
  || bad "notifications can still land in the middle or ignore Time on screen"

# V7.31: the island ignores V7.28's solid default that was written into bar.json
grep -q 'Math.abs(Number(bc.island_alpha) - 0.86) > 0.001' "$bar" \
  && ok "the Dynamic island follows the bar's transparency again (V7.28's 0.86 is ignored)" \
  || bad "the Dynamic island is still solid from the old default"

# V7.31: the desktop weather can stop while a window covers the screen
grep -q '"weatherOff": False' "$root/bin/desktop-set" && grep -q 'cmd == "weather-off"' "$root/bin/desktop-set" \
  && grep -q 'root.weatherOff && root.busy' "$root/quickshell/rice-desktop/shell.qml" \
  && grep -q 'Auto-off weather on the desktop' "$root/quickshell/rice-settings/DesktopPage.qml" \
  && ok "the weather on the desktop can auto-off like the widgets" \
  || bad "the weather on the desktop has no auto-off switch"

# V7.36: the smooth, CSS-like glass is a TINY radius (1 px) with 4 passes, not a big single blur (that tiles)
grep -q 'size           = 1' "$root/config/hypr/hyprland.lua" \
  && grep -q 'passes         = 4' "$root/config/hypr/hyprland.lua" \
  && grep -q 'ignore_opacity = true' "$root/config/hypr/hyprland.lua" \
  && grep -q 'xray           = false' "$root/config/hypr/hyprland.lua" \
  && ok "blur is the smooth small-radius glass (1 px, 4 passes, xray off)" \
  || bad "blur is still the big blocky one"

# V7.36: the update description (Dynamic Island + Update Center + What's new) renders the changelog markdown
grep -q 'textFormat: Text.StyledText' "$root/quickshell/rice-desktop/DynIsland.qml" \
  && grep -q 'isl.md(isl.up.news\[0\])' "$root/quickshell/rice-desktop/DynIsland.qml" \
  && grep -q 'text: page.md(modelData)' "$root/quickshell/rice-settings/UpdatePage.qml" \
  && grep -q 'text: wn.md(modelData)' "$root/quickshell/rice-settings/WhatsNew.qml" \
  && ok "the update description shows the changelog as markdown (bold, code)" \
  || bad "the update description still shows raw ** and backticks"

# V7.33: Alt + Tab raises the picked window (Lua dispatcher first, since the legacy one is gone on the Lua build)
grep -q 'hl.dsp.window.bring_to_top' "$root/bin/rice-taskview" \
  && grep -q 'alterzorder' "$root/bin/rice-taskview" \
  && ok "Alt + Tab brings the picked window to the front" \
  || bad "Alt + Tab focuses a window but leaves it under the others"

# V7.31: Steam hover cards keep their place and the pointer; the pointer can be given back after a stream
grep -q 's.x < 1100 or s.y < 700' "$root/lua/rice-infinite.lua" \
  && grep -q 'rice-pointer-free' "$root/lua/rice-keymap.lua" \
  && grep -q 'window.close' "$root/lua/rice-desktop.lua" \
  && [ -x "$root/bin/rice-pointer-free" ] \
  && ok "Steam hover windows do not drag the canvas, and a stuck stream pointer can be freed" \
  || bad "Steam hover windows still recentre, or the pointer cannot be freed"

# V7.46: the control center's cards are the VPN row's glass (a low tint of the key color), the layer gets a blur rule,
# and a VPN that is up says which relay it is on (Mullvad, or an nmcli VPN)
grep -q 'property color card: Look.flat ? pal.card : Qt.rgba(pal.primary.r, pal.primary.g, pal.primary.b, 0.16)' "$cc" \
  && grep -q 'property color cardHi: Look.flat ? pal.cardHi : Qt.rgba(pal.primary.r' "$cc" \
  && grep -q '"m=$(mullvad status' "$cc" \
  && grep -q 'cc.vpn = v' "$cc" \
  && grep -q 'Tr.t("VPN on")' "$cc" \
  && grep -q '"rice-cc", c\["blur"\], 0.2' "$root/bin/rice-notify" \
  && ! grep -q 'rice-cc-blur' "$root/bin/desktop-set" \
  && ok "the control center is see-through, blurred behind, and names the VPN and its relay" \
  || bad "the control center cards stay solid, or a VPN never shows"

# V7.44: Settings does not show before the saved size is read (it opened big, then shrank), and that first hidden
# moment is not treated as a closed window (which armed the quit timer)
s="$root/quickshell/rice-settings/shell.qml"; pr="$root/quickshell/rice-settings/Prefs.qml"
grep -q 'property bool configRead: false' "$pr" && grep -q 'visible: Prefs.configRead' "$s" \
  && grep -q 'property bool everShown: false' "$s" && grep -q 'if (everShown) park()' "$s" \
  && ok "Settings shows at its saved size, and waiting for it does not park it" \
  || bad "Settings still opens big and shrinks, or parks itself while loading"

# V7.50: Settings is never kept ready in the background: the ~300 MB it waited with cost more than the second it
# saved. The switch is gone, an older install's settings-keep is removed, and preload does nothing
grep -q 'rm -f "$HOME/.config/rice/settings-keep"' "$root/bin/rice-settings" \
  && grep -q 'if \[ "${1:-}" = preload \]; then exit 0; fi' "$root/bin/rice-settings" \
  && grep -q 'echo on' "$root/bin/rice-settings" \
  && ! grep -q 'settings-keep' "$root/quickshell/rice-settings/shell.qml" \
  && ! grep -q 'Keep Settings ready' "$root/quickshell/rice-settings/DesktopPage.qml" \
  && grep -q 'parkT.restart()' "$s" \
  && ok "Settings quits after you close it (no 300 MB kept ready between sessions)" \
  || bad "Settings still waits in memory in the background"

# V7.45: a parked (hidden) Settings must not ask Hyprland to resize (the dispatch landed on the focused app, so every
# app opened at Settings' size). Only a shown Settings asks, and the size script ignores a Settings Hyprland lists but
# has not mapped
grep -q 'if (!visible) return' "$root/quickshell/rice-settings/shell.qml" \
  && grep -q 'Timer { interval: 220; running: win.visible; onTriggered: win.applySize() }' "$root/quickshell/rice-settings/shell.qml" \
  && grep -q 'c.get("mapped", True) and not c.get("hidden", False)' "$root/bin/rice-settings-size" \
  && ok "a hidden Settings no longer resizes the focused app; only a shown one asks for its size" \
  || bad "a parked Settings still resizes whatever window is focused"

# V7.44: the widgets can be on every screen, each screen with its own set and its own places: the shell makes one
# window per screen (Variants), auto-hide listens per screen, and desktop-set --screen keeps the screens apart
shl="$root/quickshell/rice-desktop/shell.qml"; ww="$root/quickshell/rice-desktop/WidgetWindow.qml"
grep -q 'model: root.wScreensOn("weather")' "$shl" \
  && grep -q 'required property var modelData' "$shl" \
  && grep -q 'function wScreensOn(id)' "$shl" \
  && grep -q 'root.hideOn(modelData.name)' "$shl" \
  && grep -q 'property var scr: null' "$ww" \
  && grep -q 'scr: modelData' "$shl" \
  && ok "each widget is made once for every screen it is on, and each screen fades on its own" \
  || bad "the widgets are still one window on one screen"

grep -q 'property bool widgetsAll' "$root/quickshell/rice-desktop/Mon.qml" \
  && grep -q '"widgets_all": d.get("widgets_all") is True' "$root/bin/rice-screens" \
  && grep -q 'Widgets on every screen' "$root/quickshell/rice-settings/ScreenPage.qml" \
  && grep -q '"widgets-all", v ? "on" : "off"' "$root/quickshell/rice-settings/ScreenPage.qml" \
  && ok "Settings > Monitors can put the widgets on every screen" \
  || bad "the widgets still cannot be on more than one screen"

dp="$root/quickshell/rice-settings/DesktopPage.qml"
grep -q 'page.ctl.dset("widget", modelData.key, card.on ? "off" : "on", page.targetScreen())' "$dp" \
  && grep -q 'visible: page.perScreen' "$dp" \
  && grep -q 'function targetScreen()' "$dp" \
  && grep -q 'const per = group === "widget" && screen && screen !== ""' "$root/quickshell/rice-settings/shell.qml" \
  && ok "the widget cards switch one screen's set at a time" \
  || bad "a widget switched on in Settings still goes to every screen"

# and for real: a screen starts empty (every widget and the clock off, not a copy of the main set), then keeps its
# own places, and the main set is left alone
tmpw="$(mktemp -d)"
mkdir -p "$tmpw/.local/bin"
printf '#!/bin/sh\nexit 0\n' > "$tmpw/.local/bin/rice-desktop"; chmod +x "$tmpw/.local/bin/rice-desktop"
HOME="$tmpw" "$root/bin/desktop-set" widget weather on >/dev/null 2>&1
HOME="$tmpw" "$root/bin/desktop-set" pos weather 40 370 >/dev/null 2>&1
HOME="$tmpw" "$root/bin/desktop-set" --screen HDMI-A-1 widget media on >/dev/null 2>&1
HOME="$tmpw" "$root/bin/desktop-set" --screen HDMI-A-1 pos weather 120 30 >/dev/null 2>&1
python3 - "$tmpw" <<'PY' && ok "a screen starts empty, then keeps its own places, and the main set is untouched" \
  || bad "desktop-set --screen writes into the main set"
import json, sys
d = json.load(open(sys.argv[1] + "/.config/rice/desktop.json"))
g, h = d["widgets"], d["screens"]["HDMI-A-1"]["widgets"]
assert g["weather"]["enabled"] is True and g["weather"]["x"] == 40 and g["weather"]["y"] == 370
assert h["weather"]["x"] == 120 and h["weather"]["y"] == 30
assert h["weather"]["enabled"] is False          # a screen starts empty
assert g["media"]["enabled"] is False and h["media"]["enabled"] is True
assert d["screens"]["HDMI-A-1"]["clock"]["enabled"] is False   # its clock starts off too
PY
rm -rf "$tmpw"

# V7.45: the desktop widgets keep their layer surfaces mapped and only fade the content, so going fullscreen no longer
# unmaps every layer in the middle of the transition (that crashed Qt's Wayland client: the black blink); a hidden
# widget still takes no clicks
grep -q 'visible: active$' "$ww" \
  && ! grep -q 'visible: active && fk > 0.01' "$ww" \
  && grep -q 'w.passive || w.editing || w.hidden || w.fk <= 0.01' "$ww" \
  && ok "a fullscreen keeps the widget surfaces mapped; a hidden widget still takes no clicks" \
  || bad "a fullscreen still unmaps every widget layer and can crash the shell"

# V7.50: one weather source for the whole desktop (BarSvc), not one rice-weather per widget: the weather widgets read
# BarSvc.wx, and BarSvc has the single 30-minute fetch
n=0
for f in WeatherWidget SkyWidget ForecastWidget WeatherPillsWidget; do
  grep -q 'bin/rice-weather' "$root/quickshell/rice-desktop/$f.qml" && n=$((n+1))
done
[ "$n" = 0 ] \
  && grep -q 'BarSvc.wx' "$root/quickshell/rice-desktop/WeatherWidget.qml" \
  && grep -q 'BarSvc.wx' "$root/quickshell/rice-desktop/SkyWidget.qml" \
  && grep -q 'BarSvc.wx' "$root/quickshell/rice-desktop/ForecastWidget.qml" \
  && grep -q 'BarSvc.wx' "$root/quickshell/rice-desktop/WeatherPillsWidget.qml" \
  && grep -q 'interval: 1800000; running: true' "$root/quickshell/rice-desktop/BarSvc.qml" \
  && ok "the weather widgets share one fetch (BarSvc), not a rice-weather each" \
  || bad "weather is still fetched once per widget"

# V7.50: one Clock for the desktop instead of a Timer per widget (some ticked every second for an HH:mm)
okc=1
for f in CalendarWidget UserCard DateWidget ProgressWidget DatePillWidget DockMod VBar SkyWidget; do
  grep -q 'Clock.now' "$root/quickshell/rice-desktop/$f.qml" || okc=0
  grep -q 'now = new Date()' "$root/quickshell/rice-desktop/$f.qml" && okc=0
done
[ "$okc" = 1 ] && grep -q 'property date now: new Date()' "$root/quickshell/rice-desktop/Clock.qml" \
  && ok "the date widgets read one Clock, not a timer each" \
  || bad "a date widget still runs its own new Date() timer"

# V7.50: the canvas waves and liquid gauges share one 50 ms tick (Tick) instead of a timer each; it only runs while
# something is actually animating
[ -f "$root/quickshell/rice-desktop/Tick.qml" ] \
  && grep -q 'running: t.active' "$root/quickshell/rice-desktop/Tick.qml" \
  && grep -q 'Tick.now' "$root/quickshell/rice-desktop/WavyLine.qml" \
  && grep -q 'Tick.now' "$root/quickshell/rice-desktop/WavyArc.qml" \
  && grep -q 'Tick.now' "$root/quickshell/rice-desktop/GaugeWidget.qml" \
  && ! grep -q 'Date.now() % 1600\|Date.now() % 2200\|Date.now() % 3000\|Date.now() % 2400' "$root/quickshell/rice-desktop/WavyLine.qml" "$root/quickshell/rice-desktop/WavyArc.qml" "$root/quickshell/rice-desktop/GaugeWidget.qml" \
  && ok "the waves and gauges share one tick, not a timer each" \
  || bad "a wave or gauge still runs its own phase timer"
