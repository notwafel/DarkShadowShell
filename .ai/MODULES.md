# .ai/MODULES.md — module inventory

One line per area. For exact subcommands, read the script's docstring (most `bin/` tools print usage with no args or `--help`). Do not read whole files to "learn" a module — grep the name here, then open the one function.

## `quickshell/` (QML, 6 apps)
| App | Entry | Notes |
| --- | --- | --- |
| `rice-desktop` | `shell.qml` | Bar, DynIsland, Dock, widgets, ControlCenter, Launcher, menus, notifications. Parts load lazily (`LazyLoader`, `LazyPanel`). Shared singletons: `Look`, `Player`, `Wm`, `BarSvc`, `Vibe`, `Fonts`, `Icons`, `Tr`, `CavaFeed`. |
| `rice-settings` | `shell.qml` | One `<Name>Page.qml` per Settings page. Text via `I18n.t(...)`. |
| `rice-apps` | `shell.qml` | Files/Photos/Music/Videos. Backend is `bin/rice-apps-helper`. |
| `rice-lockscreen` | — | Lock UI; `bin/rice-lock` drives it. |
| `rice-welcome` | — | First-run window; `bin/rice-welcome`. |
| `hyprquickpaper` | `shell.qml` | Old wallpaper picker (`bin/rice-wallpaper` fallback). |

## `bin/` (grouped; 84 `rice-*` + helpers)
| Group | Scripts | Purpose |
| --- | --- | --- |
| Settings writers | `hypr-set`, `rice-niri`, `desktop-set`, `rice-bar`, `rice-keymap` | Own their JSON; generate `rice-settings.lua` / `config.kdl` / `keys.conf`. |
| Appearance | `rice-theme`, `rice-colors`, `rice-cursor`, `rice-fonts`, `rice-effects`, `rice-shadows`, `rice-minimal`, `rice-look`, `border-sync`, `rice-preset`, `rice-vibe` | Theme, cursor, fonts, blur/shadows, presets. |
| Shell launch | `rice-desktop`, `rice-settings`, `rice-bar`, `rice-cc`, `rice-dashboard`, `rice-gamebar`, `rice-welcome` | Start/show surfaces. |
| Launcher / windows | `rice-launch`, `rice-rofi`, `rice-run`, `rice-term`, `rice-taskview`, `rice-rofi` | Launcher, terminal, Alt+Tab (uses `hl.dsp.focus`). |
| System state | `rice-services`, `rice-battery`, `rice-bluetooth`, `rice-wifi`, `wifi-menu`, `mute-state`, `rice-volume`, `rice-media`, `rice-sound`, `rice-eq`, `rice-cava`, `rice-player-mpris`, `rice-nowplaying`, `rice-lyrics`, `rice-weather`, `rice-calendar`, `rice-tray`, `rice-notify`, `rice-notifyd` | Poll/aggregate system; `rice-services state` is the big aggregator. |
| Power / session | `rice-sys`, `rice-power`, `logout`, `rice-doctor`, `rice-report` | inhibit, reboot, diagnose. |
| Security | `rice-security`, `rice-autosecure` | ClamAV scan, integrity baseline, kernel hardening, quarantine. |
| Update / backup | `rice-update`, `rice-backup`, `rice-uninstall`, `sync.sh` | Pull + run `install.sh --update`; backups; uninstall. |
| Wallpaper | `rice-walls`, `rice-wallpaper`, `waybar-*`, `waybar-set`, `waybar-autohide`, `waybar-preset`, `waybar-reload` | awww + Waybar. |
| Infinite Desktop | `rice-infinite`, `rice-canvasd` | Hyprland only (canvasd reads /dev/input). |
| Window mgmt glue | `rice-rules`, `rice-focus`, `rice-running`, `rice-ws-watch`, `ws-go`, `ws-state`, `ws-watch` | Socket-driven workspace/window events. |
| Files / media helpers | `rice-app`, `rice-apps-helper`, `rice-files`, `rice-find`, `rice-region`, `screenshot`, `record`, `rice-sfx` | Files backend, search, screenshot/record. |
| Login / display | `rice-sddm`, `rice-screens`, `rice-account`, `peaclock-live` | SDDM theme, monitors, account. |
| Stats | `rice-stats`, `rice-sysline`, `rice-fps`, `rice-perf`, `rice-busy` | CPU/mem/fps readouts. |

## `lua/` (Hyprland modules → `~/.config/hypr`)
`rice-keys` (keybinds, incl. volume), `rice-guard` (skips options a Hyprland version rejects), `rice-infinite` (Infinite Desktop canvas), `rice-keymap` (fullscreen-safe keymap), `rice-desktop` (autostart).

## `install/`
`install.sh` steps + `lib/ui.sh` (TUI), `lib/distro.sh` (packages per distro), `lib/edits.sh` (`put`/`copy_tree`/keep-user-edits), `lib/secure.sh` (checksums, update guard), `lib/fixup.py` (patch copied Hyprland config), `lib/uninstall_leftovers.py`, `gentoo.sh`, `checksums.txt`.

## `config/` → `~/.config/<name>`
`hypr`, `kitty`, `fish`, `btop`, `swaync`, `matugen`, `rofi`, `waybar`, `waybar-presets`, `fastfetch`.

## `settings/` → `~/.config/rice` (+ `~/.config/waybar`)
Default JSON for a fresh install: `rice/{cursor,lock,effects,hotcorner,notify,dashboard,rofi,desktop}.json`, `rice/color-mode`, `waybar/ui.json`.

## `tests/` (CI: `.github/workflows/ci.yml`, all run on push/PR)
`security.sh` (checksums, update guard, archive safety, border-sync), `dock.sh`, `files.sh`, `gentoo.sh`, `hotcorner.py`, `infinite.sh`+`rice-infinite.lua` (needs lua5.4), `keymap.sh`+`rice-keymap.lua`, `qml-syntax.sh` (needs qmllint), `border.sh`, `icons.sh`, `panels.sh`, `region.sh`, `settings.sh`, `theme.sh`, `wake.sh`. Plus `shellcheck` and `install.sh --dry-run`. Run **only the one** relevant to your change.
