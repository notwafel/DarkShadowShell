# Shell fixes and performance (V9.8.0 range)

Branch `feat/shell-fixes-and-perf`, based on `e7356ba` (V9.7.1), one commit per change:

1. `fix: control center tiles keep their order and one bar card at a time (#100, #101)` — CcGrid.qml, DynIsland.qml.
2. `fix: dragging a window in the task view stays put while it reloads (#103)` — TaskView.qml.
3. `perf: no own blur work on Hyprland, soft wallpaper copies only when shown` — shell.qml, NiriBackdrop.qml, Lock*.qml, EditorWindow.qml, LockDepth.qml, tests/glass.py.
4. `fix: desktop menu card is the see-through panel surface on every compositor` — DeskMenu.qml, LauncherM3.qml (Behaviors gated on `m3.t > 0.99`), tests/perf.py.
5. `perf: live wallpaper pauses behind windows and on the lock screen, dmabuf output at 30 fps` — bin/rice-walls, quickshell/rice-desktop/shell.qml.
6. `fix: update removes files the new version no longer ships, keeps your edits` — install.sh copy_tree cleanup, tests/update.py.
7. `fix: updates keep the language you picked (TUI no longer rewrites it from old settings; English stays English)` — install/tui.py, bin/rice-region, install.sh `--lang=`, tests/lang.py.
8. `feat: config/rice default settings (wallpaper metadata), put in once and never touched by updates` — bin/rice-walls, config/rice/wallpapers-defaults.json, install.sh default_settings, tests/update.py.
9. `docs: update backups in ~/DarkShadow-backups/before-updates, config/rice defaults` — README.md, docs/INSTALL.md, docs/ARCHITECTURE.md, tests/entries.py.

Skipped: GPU idle audit (clock/island/bar timers), mpvpaper replacement (kept mpvpaper, paused + 30 fps), visible-look-change list (ask user first).
