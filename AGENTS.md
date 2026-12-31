# DarkShadowShell

Linux Wayland desktop shell for Hyprland, niri and MangoWM. Qt 6/Quickshell QML handles UI, Python and Bash helpers handle settings and system operations, and Lua configures Hyprland.

- Start with [docs/codebase/INDEX.md](docs/codebase/INDEX.md). Follow the relevant entry, then inspect the implementation and follow local patterns. Keep exploration scoped to the task.
- Use the existing helper to write settings. Keep compositor overrides in the user override files and keep shared QML copies in sync with `tests/same.sh`.
- Run the relevant feature check under `tests/`. Use `bash tests/qml-syntax.sh` for QML syntax and `bash tests/same.sh` for shared files. The index links to the full CI commands.
- Update the relevant architecture docs when an entry point, ownership boundary, or data flow changes.
