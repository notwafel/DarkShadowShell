# AGENTS.md — rules for AI agents working on DarkShadow's Shell

Vibe-coded Hyprland/niri desktop shell. Do not assume clean architecture. **Read the map before you search.**

## Read first (cheap, small)
- `.ai/ARCHITECTURE.md` — entry points + where-to-search + hard invariants.
- `.ai/MODULES.md` — what each folder/script group is.
- `.ai/DATA_FLOW.md` — boot, settings, state, update, security flows.
- `.ai/TECH_DEBT.md` — known bugs; check before re-reporting or touching the same code.
- Canonical human docs: `docs/ARCHITECTURE.md`, `docs/INSTALL.md`, `docs/CUSTOMIZE.md`, `README.md`, `CONTRIBUTING.md`. **Do not duplicate them.**

## Hard invariants — never break
1. **Settings are written only by their `bin/` writer, never by QML.** QML runs the writer (`Quickshell.execDetached([...])`), then watches the file.
2. **Atomic writes**: `FILE.tmp` + rename. `hypr-set` holds `~/.config/rice/.hypr.lock`. (Some writers still violate — fix as `TECH_DEBT #3`, don't copy the broken pattern.)
3. **Never keep a Quickshell object** (Toplevel, DesktopEntry) inside a long-lived JS object — keep its id and look it up (issue #21 crash).
4. **Never bind one QML property twice** — the component fails to load.
5. Edit the **JSON/settings**, never the generated `~/.config/hypr/rice-settings.lua` or `~/.config/niri/config.kdl`.
6. Settings text goes through `I18n.t("…")` (Settings app) / `Tr.t("…")` (desktop shell).
7. `@HOME@` / `@USER@` in shipped files are substituted by the installer — keep them where they are.

## Workflow (token-lean)
1. **Search, don't scan.** `grep`/`glob` for the symbol or filename from `.ai/`; open only the function + ~20 lines around it. Never re-read whole files or the whole repo.
2. **Plan the full reach of a change** first: callers, tests, fixtures, config, exported names. Search each.
3. **Minimal targeted edits** (`edit`/patch), not full-file rewrites. Keep the file's existing comment style (why, in plain words).
4. **Run only the one relevant check** (see `.ai/MODULES.md` → tests). Don't dump big output; filter it.
5. **Update the docs when architecture changes**: add/adjust the one `.ai/*.md` section and `docs/ARCHITECTURE.md` only if the map really changed. No duplicated text.
6. **Don't refactor while fixing.** One thing per change (CONTRIBUTING rule).

## Verify (pick the relevant line, not all)
```bash
bash tests/security.sh      # installer/checksums/archive/update guard
bash tests/dock.sh tests/files.sh tests/gentoo.sh tests/infinite.sh tests/keymap.sh
python3 tests/hotcorner.py
bash tests/qml-syntax.sh    # QML change (needs qmllint)
shellcheck -x install.sh sync.sh install/lib/*.sh
SHADOWS_ALLOW_ROOT=1 ./install.sh --yes --dry-run   # installer change
```
No live Hyprland/Quickshell on this host — QML is verified by `qmllint` only. Say what you could not test.

## Branch / version context
`upstream/main` = upstream V7.0. This checkout may be one `feat/*` branch; the full product is the merged `feat/*` + `install/repo`. `backup-v7.56` is the complete historical tree. `VERSION` is `MAJOR.MINOR`; releases `7.1`, `7.2`, … Do not bump VERSION in a feature PR (CONTRIBUTING). Push needs `export SSH_AUTH_SOCK=$HOME/.bitwarden-ssh-agent.sock`.
