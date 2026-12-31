#!/usr/bin/env python3
"""perf: the launcher does not animate what it lists while it pours out of the bar (no Behavior runs during the
opening and closing animation), and the desktop menu is a glass card, not an opaque one."""
import os
import re

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
qml = os.path.join(root, "quickshell", "rice-desktop") + "/"


def read(f):
    return open(qml + f).read()


n = 0


def ok(good, what):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        raise SystemExit(1)


m3 = read("LauncherM3.qml")
# every Behavior in the launcher is off until the card is all there (t > 0.99); while it pours, a Behavior on
# a color or opacity ran at the screen's refresh rate for the whole card
beh = re.findall(r"Behavior on \w+ \{([^\n]*)", m3)
ok(len(beh) > 0 and all("enabled: m3." in b for b in beh), "every launcher Behavior waits for the card to open")

# V9.8.2: the tray menu is a region of its own in the bar's mask (not cut off by the bar's own strip), so its entries
# take clicks from the moment it is seen
bar = read("Bar.qml")
mask = bar[bar.index("item: !bar.on ? hitNone"):bar.index("    Item {\n        id: hitMenu")]
ok("bar.unifiedCards ? hitNone : hitMenu; intersection: Intersection.Subtract" in mask and
   "bar.unifiedCards ? hitMenu : hitNone" in mask and "bar.unifiedCards ? hitIsl : hitNone" in mask,
   "cards have an input region both in the shared island surface and in the separate card surface")
ok("implicitHeight: unifiedCards ? fullH" in bar and "parent: bar.mergeCards" not in bar,
   "an island can use the full surface without moving it into a new window on open")
for file in ("BarPop.qml", "DynIsland.qml"):
    s = read(file)
    ok("CardReveal {" in s and "joinSpan > 0 ? 1 :" in s and "P.islandBox(" in s,
       file + " reveals its full-size content inside the growing island")
reveal = read("CardReveal.qml")
ok("path: reveal.glass.cardPath" in reveal and "clip: true" in reveal
   and "layer.enabled: reveal.rounding" in reveal,
   "the reveal clips to the glass outline and releases the mask afterwards")
ok("onWantedIconChanged: if (!iconTick.running) iconTick.start()" in bar
   and "interval: 125; onTriggered: trayIcon.source = ti.wantedIcon" in bar,
   "bursts of tray icon changes are coalesced before repainting the bar")
island = read("DynIsland.qml")
ok("playerBeat: waveVisible" in island and 'big && cardMode === "media" && card.t >= 0.99' in island
   and "model: isl.meterVisible ? 1 : 0" in island and "users > 0 && Player.playing" in read("IslandBeat.qml")
   and 'WlrLayershell.namespace: "rice-island-beat"' in island
   and 'WlrLayershell.namespace: "rice-island-player-beat"' in island
   and "const target = IslandBeat.levels" in island and "pixelStep: 2" in island
   and "opacity: expandedBeatWindow.visible ? 0 : 1" in island
   and 'idleBeat: waveVisible && !bar.extra && faceNow === "idle"\n' in island,
   "both playback meters share sampled levels and draw on their own small surfaces")
ok('(pinned || hoverOpen) && !(bar && bar.cardOpen)' in island and 'isl.hovering && !isl.bar.cardOpen' in island
   and '1 - P.smooth(card.t)' in island and 'rounding: card.joinSpan > 0 && card.t < 0.999' in island,
   "the player can reveal when idle, with rounded corners throughout the transition")
ok("running: mc.running && mc.open && mc.loading" in read("MusicCardWidget.qml"),
   "the desktop lyric spinner only runs while the lyrics are open")
widget = read("WidgetWindow.qml")
ok("clip: w.rectClip" in widget and "exposed.length <= 1" in widget
   and "layer.enabled: w.contentActive && !w.rectClip" in widget,
   "a widget's first exposed strip draws with a rectangular clip")
launcher = read("Launcher.qml")
ok("indexedApps: apps.map" in launcher and "score(e.name, q, e.terms, e.comment)" in launcher
   and "list.sort((a, b) => b.s - a.s)" in launcher,
   "launcher ranks normalized app data without rereading desktop entries on each keystroke")
ok("searching: m3.spot && ln.open && !m3.home && count > 0" in m3
   and "onSearchingChanged:" in m3 and "-6 * (1 - listV.reveal)" in m3,
   "Spotlight reveals the list once when search results first appear")
ok("ln.nlines * 58 + 28" in m3 and "Math.max(6, ln.nlines)" not in m3,
   "Spotlight respects row counts below six")
ok('WlrLayershell.namespace: "rice-island-countdown"' in island
   and "value: isl.noteLeft; handle: false; moving: false; thick: 3" in island
   and "externalPhase: (noteRun.last % 1600)" in island,
   "notification countdown updates its own small surface")
pour = read("Pour.qml")
ok("parent: pw.joined ? pw.bar.cardRoot" in pour and "joined ? P.islandWidth(t, startW)" in pour
   and "Region { item: hitGame }" in bar and "Math.max(460, reservedGameRoom)" in bar
   and "if (joined) bar.reservedGameRoom = Math.max" in pour and "CardReveal {" in pour,
   "the game panel uses the bar surface, island motion and input region when joined")
ok("compactMotion ? Item.Center" in m3 and "opacity: m3.soft" in m3,
   "the launcher settles gently with its configured surface opacity")
desktop = read("shell.qml")
ok(all("running: " + name + ".contentActive" in desktop for name in ("mediaWin", "musicWin", "playerWin", "vizWin", "termWin"))
   and "fk > 0 && !occluded && !Look.locked" in read("WidgetWindow.qml")
   and "moving: false" in read("MediaWidget.qml"),
   "covered media widgets suspend playback animations even when their surfaces stay mapped")
viz = read("BarViz.qml")
ok("activeToplevel.fullscreen" in viz and "now - bv.renderedAt < 55" in viz
   and "out.some(" in viz, "the spectrum skips duplicate draws and pauses for fullscreen apps")
tm = read("TrayMenu.qml")
ok("P.islandPart(width, host.hw, host.hw)" in tm
   and "Math.min(ax - width / 2 - 6, host.hx - 6)" in tm
   and "areaW, x + width / 2, x + width / 2" in tm and "Joint { id: jt" in tm,
   "the tray expands around the final position under the selected icon")
ok("glass: jt" in tm and "x: tmu.joinSpan > 0 ? -shape.x" in tm and "scale: tmu.joinSpan > 0 ? 1" in tm,
   "tray rows stay at their final size and position as the viewport reveals them")
ok("open && item !== it && t > 0.01" in tm and "Behavior on x" in tm
   and "opacity: tmu.pageProgress" in tm and "trayMenu.show(modelData, p.x, ti.index === 0)" in bar,
   "switching tray apps moves and resizes the open panel, with a left inset for the first icon")
bar_pop = read("BarPop.qml")
ok("P.islandPart(width, host.hw, originW)" in bar_pop
   and "startsAtHost ? host.hx + host.hw / 2 - x" in bar_pop
   and "joinSpan === 0 || leaf.ready" in bar_pop
   and "lf.open && (lf.clippedReveal || lf.pop.embeddedInto)" in read("CardLeaf.qml"),
   "bar panels start from the host and load their contents before the reveal")
ok("interval: 42" in island and "delta * (delta > 0 ? 0.42 : 0.27)" in island
   and "next.some((value, i) => value !== target[i])" in island,
   "sharp audio changes settle progressively on the existing rendering cadence")
ok("ListView {" in tm and "menuHeight" in tm and "P.islandBox(t, width, height, areaW" in tm and "CardReveal {" in tm,
   "tray rows are virtualized and the shoulders animate with the width")

joint = read("Joint.qml")
ok("roundedJoin && host ? Math.min(24" in joint and "(j.sl > 0 ? -r" in joint,
   "a wider island card draws its concave shoulder above the seam")
ok("ShapePath.WindingFill" in joint and "path: j.merged ? j.joinedPath()" in joint
   and "parent: j.merged ? j.paintRoot : j" in joint and "bar.hostPainted(zone)" in bar,
   "one continuous contour replaces the ordinary host fill while an island panel is open")
ok("isl.togglePanel(k)" in bar and "embeddedInto: panelPage" in island
   and "t: card.t" in island and "parent: pop.embeddedInto || reveal.viewportItem" in bar_pop
   and "if (embeddedInto) return" in bar_pop,
   "center pages reveal inside the actual player card without a second panel animation")
ok("hostWidth + depth * Math.max" in read("pour.js")
   and "P.islandBox" in island and "P.islandBox" in bar_pop
   and "1 + d / base" in joint
   and "Math.max(rise, restCorner)" in joint
   and "d < 0 ? Math.min(16, -d / 2) : rise" in joint,
   "the center island retains its resting corners until the panel shoulders grow")
ok("cardPath: merged ? joinedPath(true)" in joint
   and "[hostX, 0, mid, 0]" in joint and "[panelX, 0, panelX, panelRise]" in joint,
   "one continuous curve joins each side and supplies the same edge to the content clip")
ok("bar.coveredLights(modelData, height - 5)" in bar
   and "joint.host === h && joint.visible" in bar and 'if (Fest.lights === "" && flash !== what' in island,
   "holiday lights stay on the host edge and fade with actual panel coverage")
ok("visible && !islandTakes ? level : 0" in read("VolumeOsd.qml") and "mt1.go" not in bar,
   "a hidden volume OSD and the music title do not animate in the background")
shadow = read("Shadow.qml")
ok("sh.radius + spread" in shadow,
   "the bar shadow follows the rounded painted edges")
ok("path: joint.joinedPath()" in bar and "path: exactCut.cut ?" in shadow,
   "joined shoulder shadows use the same path as the painted glass")
ok("glass !== null" in shadow and "].concat(cutouts)" in shadow,
   "joined glass keeps shadow away from the host and panel interiors")
cc = read("ControlCenter.qml")
ok("parent: cc.hostedPage || viewport" in cc and 'k === "control" || kind === "control"' in read("BarPop.qml"),
   "the bell shares the card geometry and slides its page when switching to another menu")

ok("cc.toggleFrom(cc.shortcutBar" in read("ControlCenter.qml") and "Math.min(580, areaW - 16)" in read("BarPop.qml"),
   "the Control Center shortcut opens the same wider card as the bell")
ok("notificationTarget" in read("DynIsland.qml") and "centerCardOpen" in read("DynIsland.qml")
   and "Hyprland.focusedMonitor" in desktop and "Look.hush(" not in read("Notifs.qml"),
   "notifications use one output and do not pause other panels")
ok("model: Quickshell.screens" in desktop and "bar: root.cardOwner" in desktop
   and "dc.bar.dismissCards()" in read("DeskCatch.qml") and "!outsideCatcher" in bar,
   "outside clicks across outputs and outside keypresses can dismiss bar cards")

dm = read("DeskMenu.qml")
card = re.search(r"Rectangle \{\s*\n\s*id: card\b.*?\n\s*\}", dm, re.S)
ok(card is not None, "the desktop menu has its card")
# pal.surface IS Look.panel (NPal: baseSurface ... a, a = Look.flat ? 1 : alpha), the one the control center and the
# clipboard use; the card used to be a surface color of its own, solid when the theme said so
ok(re.search(r'NPal \{ id: pal; theme: "shell"; alpha: Look\.panel; cardAlpha: Look\.tiles \}', dm) is not None and
   "color: pal.surface" in card.group(0), "the desktop menu card is the see-through panel surface")
ok("NiriBlur { win: win; items: [card] }" in dm, "niri blurs behind the desktop menu card")
ok("else nb.real.poke()" not in read("NiriBlur.qml"), "niri leaves stable blur regions alone on follow-up frames")
ok("editRequested(output)" in dm and 'root.startEditing("", output)' in desktop
   and "root ? root.editScreen" in read("EditorWindow.qml"),
   "the desktop context menu edits the output that received the click")
editor = read("EditorWindow.qml")
ok("tall: desktopH > desktopW" in editor and "width: ed.desktopW; height: ed.desktopH; clip: true" in editor
   and "previewW / desktopW, previewH / desktopH" in editor
   and "sourceSize.width: ed.tall ? -1" in editor
   and "root.sw" not in editor and "root.sh" not in editor,
   "portrait preview, dragging and resize use the edited output's logical dimensions")
ok('tall && mode === "desktop" ? ph - 214 - portraitPanelH' in editor
   and 'ph - sideEnd - portraitPanelH' in editor and "maxH: ed.sideHeight" in editor,
   "portrait desktop editing keeps the controls below a bounded preview")
ok('active: Fest.snow !== "" && !Fest.calm' in dm and "Desk.outputRects[desktop.modelData.name]" in dm,
   "desktop snowfall is enabled and clipped separately on each display")
ok("Behavior on opacity" in read("Snowfall.qml") and "sf.exposed !== null && sf.panes.length > 0" in read("Snowfall.qml"),
   "desktop snowfall fades back in after full occlusion")
ok("out * (mid - panelX) > panelRise" in joint,
   "an inset island shoulder preserves the outer cap and rounds into the panel")
ok(reveal.count("layer.textureSize: reveal.textureSize") == 2 and "width * dpr / 64" in reveal,
   "the panel content and outline reuse render textures as the surface grows")

# V9.8.1: what keeps redrawing at idle: the clock's seconds dot only while the widget is seen, the bar's seconds and
# song title, the snow and the sky stop behind windows and on the lock screen, the atom also holds still in a calm
for f, need in [
    ("ClockWidget.qml", "running: ck.secs && ck.visible && !Look.covered"),
    ("Bar.qml", "running: bc.seconds === true && bar.visible && !Look.covered && !Look.locked"),
    ("DeskMenu.qml", "Desk.visibleParts(0, 0, width, height, 1, windows.concat(cards))"),
    ("Snowfall.qml", "sf.panes.length > 0 && !Fest.calm"),
    ("AtomMark.qml", "!Look.covered && !Look.calm"),
    ("shell.qml", 'Binding { target: Look; property: "locked"; value: root.locked }'),
]:
    ok(need in read(f), f + " pauses at idle/behind windows/lock")
