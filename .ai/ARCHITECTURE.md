# .ai/ARCHITECTURE.md — agent quick map

> Canonical human doc: **`docs/ARCHITECTURE.md`**. Read that for the full picture.
> This file only adds what an agent needs to search fast. Do not duplicate the doc.

## Three parts
1. **QML** (`quickshell/`) draws everything.
2. **`bin/`** programs do the work and own the settings (bash + Python, ~100 scripts).
3. **Window manager config**: Hyprland Lua (`config/hypr/hyprland.lua` + `lua/`), or niri (`rice-niri` writes `config.kdl`).

## Entry points
| What | File |
| --- | --- |
| Installer / updater | `install.sh` (+ `install/lib/*.sh`, `install/lib/fixup.py`) |
| Desktop shell (bar, island, dock, widgets) | `bin/rice-desktop` → `quickshell/rice-desktop/shell.qml` |
| Settings app (`SUPER+U`) | `bin/rice-settings` → `quickshell/rice-settings/shell.qml` |
| Files/Photos/Music/Videos apps | `quickshell/rice-apps/shell.qml` → backend `bin/rice-apps-helper` |
| Hyprland config | `config/hypr/hyprland.lua` → `pcall(require, "rice-guard"/"rice-keys"/"rice-infinite"/"rice-desktop"/"rice-keymap")` |
| niri config | `bin/rice-niri` |
| Login screen | `sddm/darkshadow-shell/`, `bin/rice-sddm` |
| NixOS | `nix/module.nix`, `flake.nix` |

## Where to search (by task)
| Task | Look in |
| --- | --- |
| A setting's value/behaviour | the **writer** in `bin/` (see `.ai/DATA_FLOW.md`), then `~/.config/rice/<x>.json` |
| A Settings page | `quickshell/rice-settings/<Name>Page.qml` |
| A bar/island/widget | `quickshell/rice-desktop/<Name>.qml` |
| A keybind | `lua/rice-keys.lua`, `lua/rice-keymap.lua`, `config/hypr/hyprland.lua` |
| Install/packages | `install/lib/distro.sh`, `install/gentoo.sh`, `install.sh` steps |
| Tests | `tests/` (see `.ai/MODULES.md`) |
| Downloads / checksums | `install/lib/secure.sh`, `install/checksums.txt` |

## Hard invariants (from docs + audit; do not break)
- **Settings are written only by their `bin/` writer, never by QML.** QML runs the writer via `Quickshell.execDetached`, then watches the file.
- **Writes are atomic**: `FILE.tmp` + rename. `hypr-set` also holds `~/.config/rice/.hypr.lock`. (Some writers still violate this — see `.ai/TECH_DEBT.md` #3.)
- **Never keep a Quickshell object** (Toplevel, DesktopEntry) inside a long-lived JS object; keep its id and look it up (issue #21 crash).
- **Never bind one property twice** in a QML object; it fails to load. `tests/qml-syntax.sh` catches it.
- `@HOME@` / `@USER@` in shipped files are substituted by the installer.
- `rice-settings.lua` and `~/.config/niri/config.kdl` are **generated**; edit the JSON/settings, not the generated file.

## Branch reality
This checkout may be **one feature branch**. The full product = merge of `feat/*` + `install/repo` onto `upstream/main`, with `backup-v7.56` as the complete historical V7.56 tree. Version lives in `VERSION` (`MAJOR.MINOR`); releases: `7.1`, `7.2`, …
