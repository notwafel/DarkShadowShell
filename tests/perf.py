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

bar = read("Bar.qml")
mask = bar[bar.index("item: !bar.on ? hitNone"):bar.index("    Item {\n        id: hitGame")]
ok("bar.unifiedCards ? hitNone : hitPop; intersection: Intersection.Subtract" in mask and
   "bar.unifiedCards ? hitPop : hitNone" in mask and "bar.unifiedCards ? hitIsl : hitNone" in mask,
   "cards have an input region both in the shared island surface and in the separate card surface")
ok("implicitHeight: unifiedCards ? fullH : barH + gap * 2 + 64" in bar
   and "Math.max(460, reservedGameRoom)" in bar,
   "closing a panel keeps the shared bar surface at the same height")
for file in ("BarPop.qml", "DynIsland.qml"):
    s = read(file)
    ok("CardReveal {" in s and "joinSpan > 0 ||" in s and "? 1 : P.seen" in s and "P.islandBox(" in s,
       file + " reveals its full-size content inside the growing island")
ok("(roots || joinSpan > 0)" in bar
   and "hugFill: bar.fillOf(host)" in bar
   and "rooted ? P.smooth(t)" in read("BarPop.qml")
   and "rooted ? P.smooth(t)" in read("DynIsland.qml"),
   "Flow, Floating and Notch share the host glass and reveal their cards directly from the edge")
ok("anchors.fill: hitBar" in bar and "z: -1" in bar and "onClicked: bar.dismissCards()" in bar,
   "clicking the empty bar dismisses open cards")
ok("mediaHeight: Player.has ? 184 : 110" in read("DynIsland.qml")
   and "height: isl.mediaHeight" in read("DynIsland.qml")
   and "Player.has ? btns.y + btns.height + 16 : cov.height" in read("CardMusic.qml"),
   "the idle player card fits its header without reserving room for hidden controls")
launcher = read("Launcher.qml")
ok('where === (bar.atBottom ? "bottom" : "top")' in launcher
   and "WlrLayershell.keyboardFocus: mapped ?" in launcher
   and "m3.input.forceActiveFocus()" in launcher
   and "onQueryChanged: { resultT.restart(); fileT.restart() }" in launcher
   and "reuseItems: true" in m3,
   "the launcher respects its position and accepts input before building result delegates")
reveal = read("CardReveal.qml")
ok("path: reveal.glass.cardPath" in reveal and "clip: true" in reveal
   and "layer.enabled: reveal.rounding" in reveal,
   "the reveal clips to the glass outline and releases the mask afterwards")
ok("onWantedIconChanged: if (!iconTick.running) iconTick.start()" in bar
   and "interval: 125; onTriggered: trayIcon.source = ti.wantedIcon" in bar,
   "bursts of tray icon changes are coalesced before replacing the image")
foreground = bar[bar.index("component BarForeground:"):bar.index("Component { id: mLauncher")]
tray = bar[bar.index("Component { id: mTray"):bar.index("Component { id: mVolume")]
ok('WlrLayershell.namespace: "rice-bar-foreground"' in foreground
   and "mask: Region {}" in foreground and "ExclusionMode.Ignore" in foreground
   and "parent: surface.visible ? surface.contentItem : foreground" in foreground
   and "bar.swap !== 0 || bar.slideOffset !== 0" in foreground
   and "bar.joinedVisible" not in foreground
   and "height: bar.traySize" in tray and "parent: traySurface.paintItem" in tray
   and "ti.mapToItem(body, ti.width / 2, 0)" in tray,
   "tray images keep their click-through surface while bar panels open or close and keep their bar hitboxes")
rules = open(os.path.join(root, "lua", "rice-desktop.lua")).read()
ok('namespace = "rice-bar-foreground" }, blur = false, no_anim = true' in rules
   and "parent: atomSurface.paintItem" in bar and "parent: vizSurface.paintItem" in bar,
   "the tray, Atom and visualizer update without a second blur or compositor animation")
stats = read("Stats.qml")
ok('gpu ? [] : ["--no-gpu"]' in stats
   and "running: stats.gpuUsers > 0; gpu: true" in stats
   and "AtomHold { on: atom.running && atom.live }" in bar
   and "gpu: true" in read("CardSystem.qml")
   and all("gpu: true" in read(f) for f in ("GamePanel.qml", "TrioWidget.qml", "ResourcesWidget.qml")),
   "only visible GPU readouts request GPU polling")
island = read("DynIsland.qml")
ok("playerBeat: waveVisible" in island and 'big && cardMode === "media" && card.t >= 0.99' in island
   and "model: isl.meterVisible ? 1 : 0" in island and "users > 0 && Player.playing" in read("IslandBeat.qml")
   and 'WlrLayershell.namespace: "rice-island-beat"' in island
   and 'WlrLayershell.namespace: "rice-island-player-beat"' in island
   and "const target = IslandBeat.levels" in island and "pixelStep: 2" in island
   and "opacity: expandedBeatWindow.visible ? 0 : 1" in island
   and 'idleBeat: waveVisible && !bar.extra && faceNow === "idle"\n' in island,
   "both playback meters share sampled levels and draw on their own small surfaces")
ok('interval: 550; running: isl.canHoverOpen; onTriggered: isl.hoverOpen = true' in island
   and 'hov.hovered && !hoverBlocked && Player.playing' in island
   and 'onPressed: isl.stopHoverOpen()' in island and 'else { hoverBlocked = false; closeT.restart()' in island,
   "the hover dwell reacts to playback and card availability, and a click blocks it until the pointer leaves")
notch = bar[bar.index("component Notch:"):bar.index("// ---------- the bar ----------")]
ok('readonly property real joinSpan: notch || sty === "dynamic"' in bar
   and "if (it === isl && joinSpan > 0) switchCard(isl" in bar
   and "host: isl.bar ? isl.bar.pourHostFor(isl) : null" in island
   and all("kh: joinSpan > 0 ? P.islandHeight(t)" in read(f)
           and "kw: joinSpan > 0 ? P.islandWidth(t," in read(f)
           for f in ("BarPop.qml", "DynIsland.qml", "Pour.qml")),
   "the Notch island opens its pages in the same card with the same reveal curves as Dynamic Island")
ok("x: nt.hx; width: Math.max(0, nt.hw)" in notch and "height: parent.height" in notch
   and "readonly property real oL: side < 0 ? 0 : hr" in notch
   and "readonly property real oR: side > 0 ? 0 : hr" in notch
   and "wideOf(" not in bar and "hostJoined(" not in notch
   and "blurThrough: bar.hostPainted(nt)" in notch
   and 'color: blurThrough ? "transparent" : bar.flowFill' in notch
   and "outerCorner = host.flushEdge ? 0 : base" in read("Joint.qml")
   and "P.joinInset(jt.host, t, joinSpan), jt.host ? jt.host.hw : 0" in island
   and "rounding: card.joinSpan > 0 && card.t < 0.999" in island,
   "Notch keeps its layout and replaces the host fill with the shared Island contour")
music = read("MusicCardWidget.qml")
ok("running: mc.running && mc.open && mc.wordsState.loading" in music
   and 'readonly property var liveSong: running' in music
   and 'readonly property var liveWords: running && open' in music
   and 'onLiveSongChanged: if (liveSong !== null) song = liveSong' in music,
   "a covered music widget keeps the last frame and pauses its now-playing and lyric bindings")
ok("Look.editHost = null\n        finishEdit.start()" in read("shell.qml")
   and "running: !ed.leaving && Look.editHost !== host" in read("EditorWindow.qml")
   and "parent: w.editorHandoff ? null" in read("WidgetWindow.qml"),
   "widgets leave the editor while its window is still alive")
widget = read("WidgetWindow.qml")
ok(widget.index("id: depthMask") < widget.index("id: holder")
   and "parent: w.contentItem" in widget
   and "layer.enabled: !w.full && item !== null && item.ready" in widget
   and "active: w.full && w.wantsDepth" in widget
   and "w.depthVisible || (depthMask.item && depthMask.item.failed)" in widget,
   "the wallpaper mask lives outside the widget texture and stays in the desktop window during editing")
ok("WlrLayershell.layer: WlrLayer.Bottom" in widget and "visible: w.fk > 0" in widget
   and "interval: 350; onTriggered: w.occluded = w.coveredByWindows" in widget
   and "exposureMask" not in widget,
   "the compositor covers widgets while coverage samples only pause updates after full occlusion")
ok('model: launchP.item && launchP.item.pre ? Quickshell.screens : []' in read("shell.qml")
   and 'else launchP.item.hide()' in read("shell.qml"),
   "a click on another output dismisses the launcher")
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
ok("parent: pw.joined ? pw.bar.cardRoot" in pour and "joinSpan > 0 ? P.islandWidth(t, startW)" in pour
   and "Region { item: hitGame }" in bar
   and "bar.reservedGameRoom = Math.max(bar.reservedGameRoom, room, cardH)" in pour
   and "CardReveal {" in pour,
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
ok("!enabled || quitting || !item ? null" in tm and "if (!item && enabled) close()" in tm
   and tm.index("tmu.close()", tm.index("id: qm")) < tm.index("Qt.callLater", tm.index("id: qm")),
   "the tray releases the remote menu before quitting its owner and closes if the owner disappears")
bar_pop = read("BarPop.qml")
leaf = read("CardLeaf.qml")
ok("barPop.toggle(\"tray\", x, item)" in bar
   and "switchCard(barPop, item" in bar and "id: trayMenu" not in bar
   and "tray: cTray" in leaf and "item: lf.trayItem; enabled: lf.open" in leaf,
   "tray menus share the module card and only its current tray page accepts input")
ok("const sharedSwitch = tray || kind === \"tray\"" in bar_pop
   and "leaf.trayItem === item" in bar_pop and "next.trayItem = tray ? item : null" in bar_pop
   and "was.slide(-dir); next.slide(0)" in bar_pop
   and all("Behavior on " + prop in bar_pop for prop in ("x", "width", "height"))
   and 'if (kind === "tray") l -= 6' not in bar_pop,
   "switching between Tray and modules slides the pages and animates the open card")
ok(all(check in bar for check in (
       "popNext.target !== barPop && (barPop.open || barPop.t > 0)",
       "popNext.target !== isl && isl.cardShown",
       "popNext.target !== gamePanel && gamePanelActive",
       "if (!popNext || cardSwitchBlocked) return",
   )), "cards on separate surfaces wait for the outgoing surface to finish closing")
ok("P.islandPart(width, host.hw, originW)" in bar_pop
   and "startsAtHost ? host.hx + host.hw / 2 - x" in bar_pop
   and "(joinSpan === 0 && !rooted && kind !== \"traylist\") || leaf.ready" in bar_pop
   and "lf.open && (lf.clippedReveal || lf.pop.embeddedInto || lf.kind === \"traylist\")" in read("CardLeaf.qml"),
   "bar panels start from the host and load their contents before the reveal")
ok("interval: 42" in island and "delta * (delta > 0 ? 0.42 : 0.27)" in island
   and "isl.beatSettled(next, target)" in island
   and "mark.heightAt(i, a) !== mark.heightAt(i, b)" in island
   and "height: eq.heightAt(index, eq.levels)" in island,
   "sharp audio changes settle progressively and stop once the displayed heights reach the target")
ok("ListView {" in tm and "menuHeight" in tm and "onItemChanged: {" in tm and "stack = []" in tm
   and "entry.triggered()" in tm and "tmu.close()" in tm,
   "tray rows are virtualized and each app starts at its root menu")

ok(all("SystemTray.items" in read(name) and "model: " + bar_id + ".trayItems" not in read(name)
       for name, bar_id in (("Bar.qml", "bar"), ("VBar.qml", "vb")))
   and "height: tmu.enabled && tmu.cur ? fitHeight : lastOpenHeight" in tm,
   "removing one tray item keeps the other delegates and the closing panel height")

joint = read("Joint.qml")
ok("roundedJoin && host ? Math.min(24" in joint and "(j.sl > 0 ? -r" in joint,
   "a wider island card draws its concave shoulder above the seam")
ok("ShapePath.WindingFill" in joint and "paintPath: merged ? mergedPath : skinPath(skin)" in joint
   and "parent: j.merged ? j.paintRoot : j" in joint and "bar.hostPainted(zone)" in bar,
   "one continuous contour replaces the ordinary host fill while an island panel is open")
ok("isl.togglePanel(k)" in bar and "embeddedInto: panelPage" in island
   and "t: card.t" in island and "parent: pop.embeddedInto || reveal.viewportItem" in bar_pop
   and "if (embeddedInto) return" in bar_pop,
   "center pages reveal inside the actual player card without a second panel animation")
ok("hostWidth + depth * Math.max" in read("pour.js")
   and "P.islandBox" in island and "P.islandBox" in bar_pop
   and "1 + d / base" in joint
   and "Math.max(hostRise, restCorner)" in joint
   and "Math.abs(d) / 2, panelShoulder" in joint
   and "const cornerStart = panelX - out * panelRun" in joint,
   "the center island retains its resting corners until the panel shoulders grow")
ok("cardPath: merged ? joinedPath(true)" in joint
   and "points = d > 0 ? [[mid, 0]]" in joint and "points.push(lower)" in joint
   and "d > hostRun + panelRun" in joint
   and 'return "C" + (reverse ?' in joint and "control(left[i], true)" in joint,
   "one continuous curve joins each side and supplies the same edge to the content clip")
lights = bar[bar.index("        // ---------- Christmas (Fest.qml): lights"):bar.index("active: Fest.caps && bar.on")]
lights_art = read("FairyLights.qml")
caps = bar[bar.index("active: Fest.caps && bar.on"):bar.index("id: barPop")]
ok("lightsPath: merged ? joinedPath(false, true) : paintPath" in joint
   and "pop.lightsPath" in bar and "island.lightsPath" in bar
   and "for (const foot of [footL, footR])" in bar and "path: pop.contour(foot)" in bar
   and "y: bar.atBottom ? 4 - height : body.height - 4" in lights
   and "bar.notch ? modelData.hw : modelData.width" in lights
   and "cuts: bar.lightCovers" in lights and "cutOrigin: Qt.point(strip.x, strip.y)" in lights
   and "ctx.path = cut.path" in lights_art and '"destination-out"' in lights_art
   and "ctx.stroke()" not in lights_art and "up: bar.atBottom" in lights
   and "parent: strip.paintItem" in lights
   and "maskInverted: true" in lights_art and "maskSource: shapeMask.item" in lights_art
   and "model: ga.swags" in lights_art and "width: Math.round((index + 1) * ga.width / ga.swags) - x" in lights_art
   and "opacity: modelData.visible ? 1 : 0" in caps,
   "complete swags attach to the fixed bar edge and are occluded by the panel contour")
ok("frameInterval: 0" in bar_pop and "frameInterval: 0" in pour
   and 'if (frameInterval <= 0) {\n            target[property] = sample' in read("SampledMotion.qml"),
   "bar and game panel reveals follow every Qt animation tick")
ok("visible && !islandTakes ? level : 0" in read("VolumeOsd.qml") and "mt1.go" not in bar,
   "a hidden volume OSD and the music title do not animate in the background")
ok('Player.playing\n        && on("island_hover")' in island and "hoverOpen && Player.playing" in island,
   "hover only opens the island player during playback")
snow = read("SnowPile.qml")
ok("running: sp.visible" in snow and "if (desk && !blind)" in snow
   and "it.visible = !(to && to.wid)" in snow
   and "sp.go && !Look.calm" not in snow and "running: !Look.calm" not in read("DeskMenu.qml"),
   "widget accumulation tracks window occlusion and uses the desktop snowfall")
ok("delete sp.piles[k]" in snow and "SnowCap" not in read("Card.qml"),
   "disabling widget snowfall clears its piles without adding decorative caps")
ok('active: Fest.launcher && Fest.snow !== ""\n' in m3 and 'speed: 0.8; running: ln.visible' in m3
   and 'busy = alive' in snow and 'if (Look.calm) return' in snow.split("busy = alive", 1)[1],
   "launcher snow moves throughout the visible transition and desktop flakes keep moving while pile redraws wait")
shadow = read("Shadow.qml")
ok("sh.radius + spread" in shadow,
   "the bar shadow follows the rounded painted edges")
ok("path: joint.mergedPath" in bar and "path: exactCut.cut ?" in shadow,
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
   and '"/.local/bin/rice-wm", "monitors"' in editor
   and "outputs.find(o => o.name === screen.name)" in editor
   and "sourceSize: stage.layer.textureSize" in editor
   and "root.sw" not in editor and "root.sh" not in editor,
   "portrait preview, dragging and resize use the edited output's logical dimensions")
ok('tall && mode === "desktop" ? ph - 214 - portraitPanelH' in editor
   and 'ph - sideEnd - portraitPanelH' in editor and "maxH: ed.sideHeight" in editor,
   "portrait desktop editing keeps the controls below a bounded preview")
ok("maskSource: previewMask" in editor and "width: stage.width * ed.k; height: stage.height * ed.k" in editor,
   "the editor rounds and outlines the scaled desktop itself")
ok("widePicker ? Math.max(1, pw - 56)" in editor and "Math.floor((width + spacing) / 104)" in read("EditPanel.qml"),
   "the portrait widget picker spans the bottom and adds columns to fit")
ok('active: Fest.snow !== "" && !Fest.calm' in dm and "Desk.outputRects[modelData.name]" in dm,
   "desktop snowfall is enabled and clipped separately on each display")
ok("Behavior on opacity" in read("Snowfall.qml") and "sf.exposed !== null && sf.panes.length > 0" in read("Snowfall.qml"),
   "desktop snowfall fades back in after full occlusion")
fall = read("Snowfall.qml")
ok("horizontalAlignment: Image.AlignLeft" in fall and "verticalAlignment: Image.AlignTop" in fall
   and ", tw) - pane.x" in fall and ", th) - pane.y" in fall
   and "width: sf.width + tw" in fall and "height: sf.height + th" in fall
   and "model: ListModel { id: clipModel }" in fall,
   "snow stays in output coordinates and reuses tiles as exposure changes")
ok("visible: (Fest.onWins || Fest.onWids) && !Look.flat && !Fest.calm && !editing && !Look.locked" in snow,
   "snow accumulation and its window watcher stop while locked")
ok("out * (mid - panelX) > panelRise" in joint,
   "an inset island shoulder preserves the outer cap and rounds into the panel")
ok(reveal.count("layer.textureSize: reveal.textureSize") == 2 and "settledSize.width * dpr / 64" in reveal
   and "settledSize.height * dpr / 64" in reveal
   and all("settledSize: Qt.size(" in read(f) for f in ("BarPop.qml", "DynIsland.qml", "Pour.qml")),
   "the panel content and outline reuse render textures as the surface grows")

# V9.8.1: what keeps redrawing at idle: the clock's seconds dot only while the widget is seen, the bar's seconds and
# song title, the snow and the sky stop behind windows and on the lock screen, the atom also holds still in a calm
for f, need in [
    ("ClockWidget.qml", "running: ck.secs && ck.visible && !Look.covered"),
    ("Bar.qml", "running: bar.visible && bar.shownBar && (bar.on || bar.ghostOnly) && !Look.locked"),
    ("DeskMenu.qml", "Desk.visibleParts(0, 0, width, height, 1, desktop.outputRects)"),
    ("Snowfall.qml", "sf.panes.length > 0 && !Fest.calm"),
    ("AtomMark.qml", "!Look.covered && !Look.calm"),
    ("shell.qml", 'Binding { target: Look; property: "locked"; value: root.locked }'),
]:
    ok(need in read(f), f + " pauses at idle/behind windows/lock")

tray_list = read("TrayList.qml")
ok('width: Math.min(tray.listWidth, parent.width)' in tray_list
   and 'active: !!tray.shownItem' in tray_list
   and 'onOpacityChanged: if (opacity === 0 && !tray.selected) tray.shownItem = null' in tray_list
   and 'wide ? 660 : 400' in bar_pop
   and 'leaf.wide || leaf.trayExpanded' in bar_pop
   and 'panelShoulder: pop.kind === "traylist" ? seamRise' in bar_pop
   and 'model: trayRow.visible ? SystemTray.items : null' in bar,
   "tray actions animate inside the rounded card and menu mode keeps bar icon delegates unloaded")
