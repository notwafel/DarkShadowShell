# Canvas zoom for Hyprland

Adapted from [hypr-canvas](https://github.com/aaronsb/hypr-canvas/tree/a5f9cdaccb864db094a6a978498bb77c7e90fc53)
under the included MIT license.

This port targets Hyprland 0.56.2 on x86-64. Its camera is limited to one
output. `Super + Ctrl + scroll` uses Hyprland's input manager and scales the
workspace render pass. It never opens an input device or resizes an application.

The installer bundles the source. When Infinite Desktop turns on, the
shell builds it locally if there is no cached build for those sources and
that compositor build. The build needs a C++26 compiler, pkg-config, and
the headers and development dependencies for the running Hyprland.
Build and load errors go to `~/.cache/rice/canvas-plugin.log`.
