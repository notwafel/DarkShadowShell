# .ai/DATA_FLOW.md — runtime flows

> The canonical "one file, one writer" settings table is in `docs/ARCHITECTURE.md` § Settings.
> Do not repeat it. This file covers the **runtime flows** around it.

## 1. Boot sequence (Hyprland)
`hyprland.lua` autostart → `rice-bar start`, `rice-walls awww`, `rice-notifyd`, `rice-autostart`, `rice-services polkit`, `hypridle`, `border-sync`, `ws-watch`. `rice-bar start` then launches `rice-desktop` (`quickshell/rice-desktop/shell.qml`).
**niri**: `rice-niri` writes `config.kdl` whose spawn list does the same (incl. `rice-desktop start`, `rice-infinite daemon`).
`rice-desktop start` creates request files under `~/.cache/rice/` (`launcher-open`, `dashboard-open`, `*-open`); the QML **watches** these files instead of polling (do not add timers for this).

## 2. A settings change (never QML → JSON directly)
```
QML control --execDetached--> bin writer --atomic write--> ~/.config/rice/<x>.json
     ^                                                          |
     +----- FileView/Trigger (watchChanges) reads the file <----+
```
`hypr-set` regenerates `~/.config/hypr/rice-settings.lua` (or calls `rice-niri apply`); it holds `.hypr.lock`.
After a write the QML often calls the writer's `apply`/`migrate` subcommand and reloads.

## 3. Live system state (polled, shared)
- `rice-services state` = **heavy** aggregator (~10–18 subprocesses, incl. `awake_on()` → `rice-hotcorner state` → `rice-colors`×2). Used by Control Center (**every 4 s while open**) and Settings pages.
- `rice-services bar` = **light** (2 asks). Used by the `BarSvc` singleton (**every 10 s** while a bar/side/dock is shown).
- Shared singletons avoid duplicate work: `BarSvc` (one `rice-services bar` + one `rice-weather` for all bars/widgets), `CavaFeed` (one `rice-cava`, ref-counted by `CavaUser`), `Player`, `Wm`, `Look`, `Vibe`, `Fonts`, `Icons`, `Tr`.
- `rice-weather` caches 30 min in `~/.cache/rice/weather.json`.
See `.ai/TECH_DEBT.md` #4/#5 for the cost of these polls.

## 4. Update flow
`rice-update` (or Settings > Update Center) → **terminal** `install.sh --update` (or `gui()` background, shell files only) → `update_guard` refuses a changed installer without a terminal → `install.sh` steps: packages → files (`put`/`copy_tree`, keeps your edited file and drops the new one as `.rice-update`) → each part runs its `apply`/`migrate` → old parts removed.
- Lock: `~/.cache/rice/update.lock` (flock). Live log: `~/.cache/rice/update*.log`.
- Every replaced/changed file is copied to `~/.config/darkshadows-shell-backup-<ts>/` first.

## 5. Security scan flow
`SecurityPage` → `rice-security scan quick|home|PATH` → `clamscan`; progress in `~/.cache/rice/security/progress.json` (atomic). `stop` sends SIGTERM. `quarantine` moves hits to `~/.local/share/rice/quarantine` (chmod 000 + sidecar `.json`). `baseline`/`integrity` compare SHA-256 in `~/.config/rice/integrity.json`. `hardening on` only *prints* sudo commands (run in a terminal).

## 6. Installer file placement
`config/` → `~/.config/<name>` · `bin/` → `~/.local/bin` · `lua/` → `~/.config/hypr` · `settings/` → `~/.config/rice` + `~/.config/waybar` · `quickshell/` → `~/.config/quickshell/<app>`. `@HOME@`/`@USER@` substituted in `put()`.

## 7. Runtime JSON/files NOT in the docs table (created at run time)
`cc.json` (Control Center: dnd/night), `settings-app.json` (language etc.), `vibe.json`, `infinite.conf` (user keys), `infinite-niri.json`, `color-mode`, `installed.sums` (installer's per-file hashes for keep-edits), `.first-backup`, `hypr.json`/`bar.json`/`desktop.json`/`keys.conf`. Writers are the matching `bin/` tool, same as § Settings in the doc.
