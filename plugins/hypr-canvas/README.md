# Canvas zoom for Hyprland

Adapted from [hypr-canvas](https://github.com/aaronsb/hypr-canvas/tree/a5f9cdaccb864db094a6a978498bb77c7e90fc53)
under the included MIT license.

This port supports Hyprland 0.56.2 through 0.57.2 on x86-64. All outputs share a zoom level. Each output scales its windows around its center. `Super + Ctrl + scroll` uses Hyprland's input manager and scales only application windows. It never opens an input device or resizes an application.

The updater builds the bundled source when there is no cached build for those
sources and the running Hyprland. If Infinite Desktop is active, it pauses
during compilation and resumes once the plugin loads. If it is off, the
updater only builds the library. First activation can still build when the
updater had no running Hyprland session to build against. The build needs a
C++26 compiler, pkg-config, and matching Hyprland development headers.
The installer logs its builds, and activation logs go to
`~/.cache/rice/canvas-plugin.log`.

The terminal updater uses the distribution's package sources when package
updates are enabled. The graphical updater can run the package step when
administrator access is already available without a terminal. Restart Hyprland after upgrading it so that the session
and the development headers match. Each library also checks its ABI hash
before installing any compositor hooks.
