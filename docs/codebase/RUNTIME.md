# Runtime and data

## Session and local interfaces

- Hyprland loads [config/hypr/hyprland.lua](../../config/hypr/hyprland.lua), which loads [lua/rice-desktop.lua](../../lua/rice-desktop.lua). [rice-niri](../../bin/rice-niri) and [rice-mango](../../bin/rice-mango) emit equivalent startup commands. All call [rice-desktop start](../../bin/rice-desktop), which starts the installed desktop QML and supervises it.
- [Wm.qml](../../quickshell/rice-desktop/Wm.qml) normalizes windows, workspaces and actions for desktop components. It reads Quickshell's Hyprland objects, niri's JSON event stream, or MangoWM's `mmsg` watches. Compositor writes belong in the helpers and generated configs described in the [architecture guide](../ARCHITECTURE.md#hyprland).
- The [desktop shell](../../quickshell/rice-desktop/shell.qml) starts [rice-watch](../../bin/rice-watch). Its `main()` runs workspace-color, window-rule, and update watchers in threads, and pipes `rice-busy` output back to the shell for desktop visibility and motion decisions. The desktop launcher also starts [clipboard history](../../bin/rice-clip) and can start [instant replay](../../bin/rice-clips).
- The [bar bell](../../quickshell/rice-desktop/Bar.qml) calls [rice-cc toggle](../../bin/rice-cc), whose `main()` writes a timestamped command to `~/.cache/rice/cc-open`. [LazyPanel.qml](../../quickshell/rice-desktop/LazyPanel.qml) loads the panel and [ControlCenter.qml](../../quickshell/rice-desktop/ControlCenter.qml) consumes the same file via [Trigger.qml](../../quickshell/rice-desktop/Trigger.qml). `Trigger` uses watched reads with a periodic fallback. `fresh: true` lets a newly loaded panel accept a recent initial command.

## Settings and persistence

- [DesktopPage.qml](../../quickshell/rice-settings/DesktopPage.qml) calls the [Settings shell](../../quickshell/rice-settings/shell.qml) function `dset("widget", …)`. It updates local state and invokes [desktop-set](../../bin/desktop-set). The helper takes an exclusive lock, merges defaults and migrates legacy widget IDs in `load()`, updates `widgets[ID].enabled`, then atomically replaces `~/.config/rice/desktop.json` in `save()`. The [desktop shell](../../quickshell/rice-desktop/shell.qml) watches the file and applies it in `applyCfg()`. Settings rereads normalized state through `desktop-set state`.
- User settings live under `~/.config/rice/`. `~/.cache/rice/` also holds request files, runtime flags and logs. Usage history is per-day JSON under `~/.local/share/rice/usage/` ([rice-usage](../../bin/rice-usage)). Defaults and migrations live with the owning helpers. The reviewed entry points use local files, command output and OS IPC. No application database, HTTP server or account store was found.
- [sync.sh](../../sync.sh) exports selected settings into [settings/rice/](../../settings/rice/). [install.sh](../../install.sh) seeds missing defaults through `default_settings` from [config/rice/](../../config/rice/). The installer imports snapshots on install or with `--use-saved-settings`. Regular updates preserve local values.
- [UpdatePage.qml](../../quickshell/rice-settings/UpdatePage.qml) calls [rice-update gui](../../bin/rice-update), which locks the update and runs [install.sh](../../install.sh) in the background. The installer copies from the checkout into the installed tree. `copy_tree` stages changed files and swaps `shell.qml` last. [The installer notes](../ARCHITECTURE.md#install-and-update) describe preservation of edited QML.
- [rice-settings](../../bin/rice-settings) preloads a hidden Settings process at login by default. It wakes through `~/.cache/rice/settings-show`. `rice-settings lazy on` opts out of preload and allows the hidden process to exit after one minute.
- [rice-region](../../bin/rice-region) stores the language and publishes it to the user session. [LanguageChoice.qml](../../quickshell/rice-settings/LanguageChoice.qml) previews optional XDG folder renames. Confirmed moves update `user-dirs.dirs` and leave compatibility links at the old paths.

## System integrations

| Boundary | Implementation |
| --- | --- |
| Session lock and login | [rice-lock](../../bin/rice-lock) launches the QML lock and can fall back to hyprlock. The [lock shell](../../quickshell/rice-lockscreen/shell.qml) pairs `WlSessionLock` with PAM. The independent [SDDM login UI](../../sddm/darkshadow-shell/Classic.qml) delegates to `sddm.login`. |
| System operations | [rice-services](../../bin/rice-services) probes or controls NetworkManager, BlueZ, PipeWire/WirePlumber, and systemd through Linux tools. Privileged actions such as enabling the power-profile service defer to polkit. [rice-vpn](../../bin/rice-vpn) delegates credential storage to NetworkManager. |
| Desktop services | [Notifs.qml](../../quickshell/rice-desktop/Notifs.qml) hosts the notification UI and loads the Quickshell server when selected. [rice-cc](../../bin/rice-cc) can switch the provider to swaync. [Player.qml](../../quickshell/rice-desktop/Player.qml) uses MPRIS. |
| Outbound HTTP and Git | [rice-update](../../bin/rice-update) and [rice-theme](../../bin/rice-theme) use GitHub for updates and community themes. [rice-wallnet](../../bin/rice-wallnet), [rice-weather](../../bin/rice-weather), and [rice-lyrics](../../bin/rice-lyrics) handle online wallpapers, weather, and lyrics. |
| Distribution | [install/lib/distro.sh](../../install/lib/distro.sh), [install/gentoo.sh](../../install/gentoo.sh), and [install/native.sh](../../install/native.sh) handle distro packages. [flake.nix](../../flake.nix) exports a NixOS dependency and service module. Per-user files still go through `install.sh`. |

Live compositor, PAM/SDDM, distro provisioning, and outbound service behavior were traced in source and remain unverified in a running Linux session.
