# Runtime and data

## Session and local interfaces

- Hyprland loads [config/hypr/hyprland.lua](../../config/hypr/hyprland.lua), which loads [lua/rice-desktop.lua](../../lua/rice-desktop.lua). [rice-niri](../../bin/rice-niri) and [rice-mango](../../bin/rice-mango) emit equivalent startup commands. All call [rice-desktop start](../../bin/rice-desktop), which starts the installed desktop QML and supervises it.
- [Wm.qml](../../quickshell/rice-desktop/Wm.qml) normalizes windows, workspaces and actions for desktop components. It reads Quickshell's Hyprland objects, niri's JSON event stream, or MangoWM's `mmsg` watches. Compositor writes belong in the helpers and generated configs described in the [architecture guide](../ARCHITECTURE.md#hyprland).
- The [desktop shell](../../quickshell/rice-desktop/shell.qml) starts [rice-watch](../../bin/rice-watch). Its `main()` runs workspace-color, window-rule, and update watchers in threads, and pipes `rice-busy` output back to the shell for desktop visibility and motion decisions. The desktop launcher also starts [clipboard history](../../bin/rice-clip) and can start [instant replay](../../bin/rice-clips).
- The [bar bell](../../quickshell/rice-desktop/Bar.qml) asks the shell to load [ControlCenter.qml](../../quickshell/rice-desktop/ControlCenter.qml) and passes the clicked position. On island bars the bell uses the same card surface as Wi-Fi and Power, which can slide between their pages while the card changes size. The keyboard shortcut still calls [rice-cc](../../bin/rice-cc), whose timestamped request in `~/.cache/rice/cc-open` opens the standalone panel through [Trigger.qml](../../quickshell/rice-desktop/Trigger.qml).
- The [desktop root](../../quickshell/rice-desktop/shell.qml) tracks the open bar card and runs [DeskCatch.qml](../../quickshell/rice-desktop/DeskCatch.qml) on each output. This lets a click on another monitor dismiss the card. Only manually opened cards request keyboard focus.
- [rice-desktop](../../bin/rice-desktop) starts the session's [GIO tray registry](../../bin/rice-trayd) before the desktop. The registry stays on D-Bus as the bar restarts. An already running watcher keeps its name, and the windowless [Quickshell tray](../../quickshell/rice-tray/shell.qml) is the fallback where GIO is unavailable.

## Settings and persistence

- [DesktopPage.qml](../../quickshell/rice-settings/DesktopPage.qml) calls the [Settings shell](../../quickshell/rice-settings/shell.qml) function `dset("widget", …)`. It updates local state and invokes [desktop-set](../../bin/desktop-set). The helper takes an exclusive lock, merges defaults and migrates legacy widget IDs in `load()`, updates `widgets[ID].enabled`, then atomically replaces `~/.config/rice/desktop.json` in `save()`. The [desktop shell](../../quickshell/rice-desktop/shell.qml) watches the file and applies it in `applyCfg()`. Settings rereads normalized state through `desktop-set state`.
- User settings live under `~/.config/rice/`. `~/.cache/rice/` also holds request files, runtime flags and logs. Usage history is per-day JSON under `~/.local/share/rice/usage/` ([rice-usage](../../bin/rice-usage)). Defaults and migrations live with the owning helpers. The reviewed entry points use local files, command output and OS IPC. No application database, HTTP server or account store was found.
- [sync.sh](../../sync.sh) exports selected settings into [settings/rice/](../../settings/rice/). [install.sh](../../install.sh) seeds missing defaults through `default_settings` from [config/rice/](../../config/rice/). The installer imports snapshots on install or with `--use-saved-settings`. Regular updates preserve local values.
- [UpdatePage.qml](../../quickshell/rice-settings/UpdatePage.qml) calls [rice-update gui](../../bin/rice-update), which locks the update and runs [install.sh](../../install.sh) in the background. The installer copies from the checkout into the installed tree. `copy_tree` stages changed files and swaps `shell.qml` last. [The installer notes](../ARCHITECTURE.md#install-and-update) describe preservation of edited QML.
- [rice-settings](../../bin/rice-settings) starts Settings on demand. The window loads Home asynchronously and exits when closed after pending page work finishes. `rice-settings lazy off` opts into preload and keeps the window ready to receive requests through `~/.cache/rice/settings-show`.
- On Hyprland, `rice-watch --rects` provides window rectangles on the widget output. [Desk.qml](../../quickshell/rice-desktop/Desk.qml) subtracts those rectangles from each widget, and [WidgetWindow.qml](../../quickshell/rice-desktop/WidgetWindow.qml) masks the covered areas. The widget surface stays mapped while fully covered. Geometry polling tracks both tiled and floating windows. A single exposed strip uses a rectangular clip. Several disjoint strips use the texture mask. The same client snapshot also drives the dock’s window-aware mode on the main output.
- [hypr-set blur-profile](../../bin/hypr-set) migrates the four Hyprland blur tuning values once during installation or update. Later changes made in Settings are saved in `hypr.json` and written to `rice-blur-profile.lua`, which loads after `user.lua`.
- [rice-region](../../bin/rice-region) stores the language and publishes it to the user session. [LanguageChoice.qml](../../quickshell/rice-settings/LanguageChoice.qml) previews optional XDG folder renames. Confirmed moves update `user-dirs.dirs` and leave compatibility links at the old paths.
- [DeskMenu.qml](../../quickshell/rice-desktop/DeskMenu.qml) uses one desktop input layer per output, also used to draw wallpaper effects. A single menu window follows the output where the request originated.
- [rice-walls](../../bin/rice-walls) identifies its mpvpaper processes by playback tags or the older shell playback options. Shell startup and the static-image path reconcile those players with the active selections and the pictures reported by awww or swww.
- [Bar.qml](../../quickshell/rice-desktop/Bar.qml) keeps the bar and its cards on a shared surface in Dynamic, Islands and Pills. In grouped styles [Joint.qml](../../quickshell/rice-desktop/Joint.qml) draws the host, shoulders, and card with one translucent fill behind the bar contents. The growing viewport reveals content laid out at its final size. The volume face updates its level on input. The playback wave runs only while the island player card is visible. The shadow mask uses the visible panel skin and reuses its delegates as the shoulder contours appear. The [island](../../quickshell/rice-desktop/DynIsland.qml) uses MPRIS playback state and one shared [Pulse.qml](../../quickshell/rice-desktop/Pulse.qml) clock for the open player wave. The idle playback bars use their own tiny Wayland surface. The [beat helper](../../bin/rice-island-beat) compares the active MPRIS player’s playback streams and sends four quantized levels from the loudest one at up to 75 updates per second. The `rice-bar set island_audio_wave off` switch isolates the audio effects in a GPU comparison. The optional spectrum module samples and compares pixel heights separately from panel animation.

#[SampledMotion.qml](../../quickshell/rice-desktop/SampledMotion.qml) limits visual updates from the main panel, dock and launcher transitions to about 90 per second. It samples the existing Qt animation clock and publishes every tick when the clock is slower.

## GPU diagnosis on Wayland

Use the same audio and windows while collecting `nvidia-smi pmon -s u -d 1 -c 20`, first idle and then during playback. `nvidia-smi dmon -s puc -d 1 -c 20` adds device power and clocks, so a change in the utilization percentage can be compared at the same clock.

To identify which Quickshell layer sends buffers, run the desktop temporarily in the foreground:

```fish
rice-desktop stop
env WAYLAND_DEBUG=client qs -n -p "$HOME/.config/quickshell/rice-desktop" 2>&1 | rice-render-trace
```

Compare `draws/s` before and during playback. The filter reports buffer or damage commits per layer and separates state-only commits. It discards the raw protocol log. These counters measure client submissions, while NVIDIA reports process GPU utilization. Press Ctrl+C, then run `rice-desktop restart` to restore the normal supervisor.

The optional spectrum widgets track the default output independently of MPRIS. The island animates when an MPRIS player reports playback, so playing an audio file using `pw-play` does not start the island wave by itself.

## System integrations

| Boundary | Implementation |
| --- | --- |
| Session lock and login | [rice-lock](../../bin/rice-lock) launches the QML lock and can fall back to hyprlock. The [lock shell](../../quickshell/rice-lockscreen/shell.qml) pairs `WlSessionLock` with PAM. The independent [SDDM login UI](../../sddm/darkshadow-shell/Classic.qml) delegates to `sddm.login`. |
| System operations | [rice-services](../../bin/rice-services) probes or controls NetworkManager, BlueZ, PipeWire/WirePlumber, and systemd through Linux tools. Privileged actions such as enabling the power-profile service defer to polkit. [rice-vpn](../../bin/rice-vpn) delegates credential storage to NetworkManager. |
| Desktop services | [Notifs.qml](../../quickshell/rice-desktop/Notifs.qml) hosts the notification UI and loads the Quickshell server when selected. The focused output presents island notifications when it has a bar. Otherwise the main bar presents them. An open center card uses an indicator on the island. [rice-cc](../../bin/rice-cc) can switch the provider to swaync. [Player.qml](../../quickshell/rice-desktop/Player.qml) uses MPRIS. |
| Outbound HTTP and Git | [rice-update](../../bin/rice-update) and [rice-theme](../../bin/rice-theme) use GitHub for updates and community themes. [rice-wallnet](../../bin/rice-wallnet), [rice-weather](../../bin/rice-weather), and [rice-lyrics](../../bin/rice-lyrics) handle online wallpapers, weather, and lyrics. |
| Distribution | [install/lib/distro.sh](../../install/lib/distro.sh), [install/gentoo.sh](../../install/gentoo.sh), and [install/native.sh](../../install/native.sh) handle distro packages. [flake.nix](../../flake.nix) exports a NixOS dependency and service module. Per-user files still go through `install.sh`. |

Live compositor, PAM/SDDM, distro provisioning, and outbound service behavior were traced in source and remain unverified in a running Linux session.
