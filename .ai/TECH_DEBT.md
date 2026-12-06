# .ai/TECH_DEBT.md — known debt & bug list

From the 2026-11 / V7.56 audit (`backup-v7.56`). Re-check line numbers before editing — the tree moves.
Status: `[fixed]` = fixed on a branch; `[open]` = still there.

## Must fix
- **#1 Keep awake never turns off; each press leaks an inhibitor** — `bin/rice-hotcorner:206-214,304,360-371`, `bin/rice-sys:84-90`. `rice-sys inhibit` `exec`s `systemd-inhibit…`, so `alive(pid,"rice-sys")` is always 0. Fix: match `inhibit`/`sleep` in `/proc/<pid>/cmdline`. **[fixed on `feat/desktop` as `awake_pid()`; the two-process race also fixed there — `flock` is per open file, so a key press and a bar press never waited for each other]**
- **#2 "Hardening on" from default sysctls** — `bin/rice-security:34-37,393-397,415-416`. `all(… if readable)` is True on a fresh system (defaults already match). Fix: require `SYSCTL` file exists + every key readable & equal. **[fixed on `feat/security`]**
- **#3 Non-atomic JSON writes truncate config on crash** — was 28 sites, e.g. `bin/rice-taskview:92`, `bin/rice-cursor:69,514`, `bin/rice-sound:212`, `bin/rice-security:301`. Fix: `tmp` + `os.replace` (29 other sites already do). **[fixed: the 10 real sites on `feat/security`, `feat/desktop`, `all-optimizations`. Some of the original 28 were writes into an existing handle or `os.replace` already]**

## Should fix
- **#4 Security page re-hashes ~324 files + ~10 commands every 8 s** — `quickshell/rice-settings/SecurityPage.qml:57-58`, `bin/rice-security:114-184,216-228`. Fix: cache integrity 30–60 s / on-demand. **[fixed on `feat/security`: 60 s poll + "Check again" button]**
- **#5 Control Center polls full state every 4 s; `awake` spawns 3 more Python** — `quickshell/rice-desktop/ControlCenter.qml:86-88,124`, `bin/rice-services:89-94,119-147`. Fix: cheap state while open; read awake pid directly. **[fixed on `feat/security` (`rice-services`) and `all-optimizations` (`awake.pid` read directly)]**
- **#6 7z/RAR/ISO archives checked by name only, not link target** (tar/zip are) — `bin/rice-apps-helper:495-533`; no test. Fix: add `bsdtar -tvf` link check (copy `install/lib/secure.sh:46-47`). **[fixed on `feat/files-app`, with a case in `tests/security.sh`]**

## Nice to have
- **#7 Dead helpers (~53 lines)** — `infinite_binds` `bin/rice-niri:366-399` (+ niri still autostarts `rice-infinite daemon` at `:815` though Infinite is Hyprland-only), `pictures_dir` `bin/rice-walls:366-372`, `md_line` `bin/rice-update:690-694`, `bar_on`/`wall_dir` `bin/rice-dashboard:226-231`. **[fixed on `feat/niri`, `all-optimizations`, `feat/desktop` — except `pictures_dir` (`rice-walls`) and `md_line` (`rice-update`), which are live: leave them]**
- **#8 `ver_newer` compares minor as float** — `install.sh:103-115`; `7.10` vs `7.2` breaks once VERSION passes 7.9. Fix: `(int(a), int(b or 0))`. **[fixed on `install/repo` (`b312b84`). The same float was in `bin/rice-update`'s `key()` — the live updater — and is fixed on `install/repo` (`7751225`) and `feat/keymap`]**
- **#9 Weekly scan switch is a silent no-op without systemd** (Artix/Void/Gentoo-OpenRC) — `bin/rice-security:438-455`. Fix: fall back or disable with a message. **[fixed on `feat/security`]**

## Test gaps
- `tests/security.sh` covers tar/zip/7z/RAR/ISO archive safety. **[fixed]**
- `tests/wake.sh` covers sleep→restart and the Keep-Awake inhibit. **[fixed]**
- `tests/hotcorner.py` runs the two Keep-Awake presses as two processes. **[added]**
- `tests/gentoo.sh` cannot run on macOS bash 3.2 (see below), so Gentoo package picking is only checked in CI.

## Open, reported by the user (2026-12-06)
- **#30 A game on the whole screen, Infinite Desktop on: the top-right corner is the shell's, not the game's.** A fullscreen window should get every corner; something of the shell still takes the pointer there (Infinite Desktop's canvas or a corner surface). Needs: the window under the pointer (`hyprctl -j activewindow`/`clients`), whether `rice-wallcanvas` is mapped then (`hyprctl -j layers`), and which of our layers has a `MouseArea` at the top-right. Not reproduced here (no live Hyprland).
- **#31 A Vesktop stream started, then opened, freezes the whole shell** (no mouse, needs a reboot) when several desktops are free with Infinite Desktop off. Suspect the screen capture: `WallCanvas.qml` keeps a whole-screen `PanelWindow` (layer background) and big pictures; a capture path that re-renders it every frame, or a Qt Wayland client crash in `QWaylandWindow::calculateExposure` (already seen once with this surface, NVIDIA), would do it. Needs: which process hung (`ps`/`journalctl --user -b`), the last lines of the shell's log, the GPU, and whether the freeze comes back with Infinite Desktop off entirely. Do not "fix" it blind.

## Process / architectural notes
- ~28 `bin/` scripts each redefine `run`/`save`/`load`; intentional (standalone, copied to `~/.local/bin`) — do **not** "fix" by adding a shared lib without discussing.
- `rice-services state` is the known hotspot behind several "laggy panel" issues (#6, #14 upstream).
- **`tests/gentoo.sh` on macOS**: bash 3.2.57 turns `"${ARR[@]}"` inside `for`/`case` into one literal string, so the fake `portageq` gets no arguments and `install/gentoo.sh:146` dies on an empty array. Not a code bug — verify Gentoo changes in CI or on bash 4+.
