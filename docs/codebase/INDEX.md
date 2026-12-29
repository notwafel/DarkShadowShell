# Codebase map

DarkShadowShell provides a bar, dock, widgets, launcher, control center, Settings, lock screen, and bundled apps for Linux Wayland. Separate Quickshell processes render QML. Python and Bash helpers persist state and invoke system tools. Hyprland uses Lua modules, while niri and MangoWM use generated configuration.

## Find the feature

QML paths below are relative to [quickshell/](../../quickshell/). Helper paths are relative to [bin/](../../bin/). Each brace group identifies sibling files.

| Area | Start here |
| --- | --- |
| Session startup, widgets and edit mode | `rice-desktop/shell.qml`, `rice-desktop`, `desktop-set` |
| Bar, tray, dock and launcher | `rice-desktop/{Bar,VBar,BarMenus,TrayMenu,Dock,Launcher}.qml`, `rice-bar`, `rice-launch`, `desktop-set` |
| Settings UI and search | `rice-settings/shell.qml` and the relevant `*Page.qml`. Start Settings with `rice-settings`. |
| Workspaces, windows, monitors and keybinds | `rice-desktop/Wm.qml`, `rice-settings/{ScreenPage,WindowRulesPage,KeybindsPage}.qml`, `hypr-set`, `rice-screens`, `rice-keymap`, and the [compositor configuration map](../ARCHITECTURE.md#hyprland) |
| Notifications, sound, network and power | `rice-desktop/{ControlCenter,Notifs,Vol,Player}.qml`, `rice-cc`, `rice-notify`, `rice-sound`, `rice-services`, `rice-wifi`, `rice-bluetooth` |
| Wallpaper, palette, themes and glass | `rice-settings/{WallpaperPage,ThemesPage,BlurPage}.qml`, `rice-desktop/{Walls,Look}.qml`, `rice-walls`, `rice-colors`, `rice-theme`, `rice-glass` |
| Files, Photos, Music, Videos and Clips | `rice-apps/shell.qml` selects the app, and `rice-app` sets its launch arguments. Helpers include `rice-apps-helper`, `rice-player-mpris`, and `rice-clips`. |
| Lock, login and first run | `rice-lockscreen/shell.qml`, `rice-welcome/shell.qml`, `rice-lock`, `rice-welcome`, and the [SDDM theme](../../sddm/darkshadow-shell/) |
| Install, update, rollback and rescue | [install.sh](../../install.sh), [install/](../../install/), [nix/module.nix](../../nix/module.nix), `rice-settings/UpdatePage.qml`, `rice-update`, `rice-uninstall`, `rice-rescue/shell.qml` |

## Follow the relevant detail

- [Runtime and data](RUNTIME.md) traces startup, widget persistence, panel IPC, updates, and OS service boundaries.
- [Architecture](../ARCHITECTURE.md) maps install paths, setting owners, compositor overrides, and QML lifecycle constraints.
- [Install](../INSTALL.md), [manual install](../MANUAL.md), [customize](../CUSTOMIZE.md), and [community themes](../../community/README.md) cover user-facing behavior.

## Develop and verify

- Run the relevant standalone Bash or Python test under [tests/](../../tests/). For example, `bash tests/dock.sh` and `python3 tests/hotcorner.py` exercise helpers without a desktop. Tests may use temporary homes, fake commands, or direct imports of extensionless helpers.
- Run `bash tests/qml-syntax.sh` with `qmllint` and `bash tests/same.sh` for shared QML and installer cleanup names. Syntax lint skips when `qmllint` is missing and does not resolve Quickshell types. `bash tests/qml-names.sh` is listed in [CONTRIBUTING.md](../../CONTRIBUTING.md).
- [CI](../../.github/workflows/ci.yml) defines the full Ubuntu check list, including ShellCheck, Python compilation, feature checks and `./install.sh --yes --dry-run --no-packages`. On an installed Linux session, use `rice-desktop restart` and inspect `~/.cache/rice/desktop.log`.
- Translate new Settings text with `I18n.t()` and desktop text with `Tr.t()`. Each app reads its own `lang/` catalog. Follow the [QML lifecycle rules](../ARCHITECTURE.md#the-desktop-shell-rice-desktop).
