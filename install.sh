#!/usr/bin/env bash
# DarkShadowShell Reimagined installer.
# Works for any user (everything uses $HOME / $USER). Arch-based distros get their packages
# installed; NixOS gets the module to add; everything else gets a list of what to install.
set -Euo pipefail
USER="${USER:-$(id -un 2>/dev/null || echo user)}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RICE_VERSION="$(tr -d ' \r\n' <"$ROOT/VERSION" 2>/dev/null || true)"; RICE_VERSION="${RICE_VERSION#[vV]}"; RICE_VERSION="${RICE_VERSION:-2.02}"
HAVE_VERSION="$(tr -d ' \r\n' 2>/dev/null <"$HOME/.config/rice/version" || true)"; HAVE_VERSION="${HAVE_VERSION#[vV]}"
# how a version is shown: the file says 9.12 for V9.1.2 (every shell before that only reads numbers with one dot, and would
# never hear of the update; bin/rice-update label does the same)
vlabel() {
  case "$1" in
    [1-9][0-9].00) printf '%s' "${1%.00}" ;;
    9.[1-9]0|[1-9][0-9].[1-9]0) printf '%s' "${1%0}" ;;
    9.0[1-9]|9.[1-9][1-9]|[1-9][0-9].0[1-9]|[1-9][0-9].[1-9][1-9]) printf '%s.%s' "${1%?}" "${1#"${1%?}"}" ;;
    *) printf '%s' "$1" ;;
  esac
}
RICE_LABEL="$(vlabel "$RICE_VERSION")"; HAVE_LABEL="$(vlabel "$HAVE_VERSION")"
# shellcheck source=install/lib/ui.sh
. "$ROOT/install/lib/ui.sh"
# shellcheck source=install/lib/distro.sh
. "$ROOT/install/lib/distro.sh"
# shellcheck source=install/lib/secure.sh
. "$ROOT/install/lib/secure.sh"

# pinned releases: the URLs below use these tags, and install/checksums.txt has their hashes
MATUGEN_VERSION="4.2.0"
BIBATA_VERSION="v2.0.7"

T_START=$SECONDS
CLASSIC=0; ASSUME_YES=0; DRY_RUN=0; MODE=install; SKIP_PKGS=0; PULLED=0; TAKE_SETTINGS_ARG=0; WM_ARG=""; AUR_ARG=""; HELPER_ARG=""; DOCTOR=0
usage() {
  cat <<U
DarkShadowShell Reimagined installer V$RICE_LABEL

Usage: ./install.sh [options]
  -y, --yes          install everything, no questions
  -n, --dry-run      show what would happen, change nothing
      --no-packages  skip the package step
      --no-upgrade   Arch: do not update the whole system first (faster; new packages may then need an update later)
      --update       get the newest version and update apps, scripts and packages (keeps your configs)
      --use-saved-settings  take the settings saved in this copy (settings/) even where you changed yours
      --wm=NAME          the window manager to set up: hyprland (default), niri, mango, sway or drift. More than one:
                         --wm=hyprland+mango, --wm=both (Hyprland and niri), --wm=all; you pick one at login
      --add-wm=NAME      this one as well; what you have stays
      --helper=yay|paru   Arch: the AUR helper to use (or build yay); default: the one you have, paru first
      --doctor       check cursor theme, AUR helper and session, print a report to paste and repair the cursor
      --aur          Arch: get yay and every AUR package (without it: only when the shell needs one)
      --no-aur       Arch: never build yay; AUR packages are skipped (the cursor and fonts come from GitHub)
      --restore      put back the files from the newest backup
      --reinstall    install everything again, over your own edits too (they are backed up first)
      --uninstall    take DarkShadowShell Reimagined off this computer (same as: rice-uninstall; --help shows its options)
      --skip=a,b     leave out extras: kitty fish nautilus fastfetch cava calendar pavucontrol mpvpaper
      --minimal      leave out all of those extras
      --classic      the plain installer: questions one after another instead of the full screen
      --lang=CODE    the shell's language (en, pl, de ...), written to its settings; the TUI passes the one you pick
      --all-extras   put the extras you left out before back in
  -h, --help         this help
U
}
# V6.83: --uninstall hands everything to rice-uninstall (it works from ~/.local/bin too, without this folder)
for a in "$@"; do
  if [ "$a" = --uninstall ]; then
    un=(); for b in "$@"; do [ "$b" = --uninstall ] || un+=("$b"); done
    exec bash "$ROOT/bin/rice-uninstall" --repo="$ROOT" ${un[@]+"${un[@]}"}
  fi
done
# wm_set WORDS: "mango+hyprland" -> "hyprland+mango", "hyprland+niri" -> "both" (as older versions wrote it); fails for anything else
wm_set() {
  local w h=0 n=0 m=0 s=0 d=0 o=""
  [ -n "${1:-}" ] || return 1
  for w in ${1//[+,]/ }; do
    case "$w" in hyprland) h=1 ;; niri) n=1 ;; mango|mangowm) m=1 ;; sway|swayfx) s=1 ;; drift|driftwm) d=1 ;; both) h=1; n=1 ;; all) h=1; n=1; m=1; s=1; d=1 ;; *) return 1 ;; esac
  done
  [ "$h$n$m$s$d" = 11000 ] && { echo both; return 0; }
  [ "$h" = 1 ] && o="$o+hyprland"; [ "$n" = 1 ] && o="$o+niri"; [ "$m" = 1 ] && o="$o+mango"; [ "$s" = 1 ] && o="$o+sway"; [ "$d" = 1 ] && o="$o+drift"
  echo "${o#+}"
}
REINSTALL=0; SKIP_ARG=""; SKIP_SET=0; WM_ADD=""; LANG_ARG=""
for a in "$@"; do
  case "$a" in
    -y|--yes) ASSUME_YES=1 ;;
    -n|--dry-run) DRY_RUN=1 ;;
    --no-packages) SKIP_PKGS=1 ;;
    --no-upgrade) NO_UPGRADE=1 ;;
    --restore) MODE=restore ;;
    --update) MODE=update ;;
    --pulled) MODE=update; PULLED=1 ;;
    --use-saved-settings) TAKE_SETTINGS_ARG=1 ;;
    --wm=*|--add-wm=*)
      WM_ARG="$(wm_set "${a#*=}")" || { fail "$a: hyprland, niri, mango, sway, drift, more than one with a + between them, both or all"; exit 2; }
      case "$a" in --add-wm=*) WM_ADD="$WM_ARG"; WM_ARG="" ;; esac ;;
    --aur) AUR_ARG=yes ;;
    --no-aur) AUR_ARG=no ;;
    --helper=yay|--helper=paru) HELPER_ARG="${a#--helper=}" ;;
    --doctor) DOCTOR=1 ;;
    --input-group|--no-input-group) ;;      # older versions had these; nothing needs the group any more
    --reinstall) REINSTALL=1; export RICE_OVERWRITE=1 ;;
    --skip=*) SKIP_ARG="$SKIP_ARG ${a#--skip=}"; SKIP_SET=1 ;;
    --minimal) SKIP_ARG="$SKIP_ARG all"; SKIP_SET=1 ;;
    --all-extras) SKIP_ARG=""; SKIP_SET=2 ;;
    --classic) CLASSIC=1 ;;
    --lang=*) LANG_ARG="${a#--lang=}" ;;
    -h|--help) usage; exit 0 ;;
    *) fail "Unknown option: $a"; usage; exit 2 ;;
  esac
done

if [ "$(id -u)" = 0 ] && [ -z "${SHADOWS_ALLOW_ROOT:-}" ]; then
  fail "Run this as your normal user, not root. It installs into your home folder and asks for sudo when needed."
  exit 1
fi

# V9.00: the installer with a face (install/tui.py) when nothing was asked for on the command line and there is a
# terminal and Python. It gathers your choices and then runs this very script with them (RICE_TUI=1), so what happens
# is the same either way. 97: it could not start here, then the plain one goes on
if [ "$CLASSIC" = 0 ] && [ "${RICE_TUI:-0}" = 0 ] && [ "${RICE_GUI:-0}" = 0 ] && { [ "$#" = 0 ] || { [ "$#" = 1 ] && [ "$DRY_RUN" = 1 ]; }; } && [ "$IS_TTY" = 1 ] \
   && [ "${TERM:-dumb}" != dumb ] && python3 -c 'import sys; sys.exit(sys.version_info < (3, 8))' 2>/dev/null; then
  python3 -B "$ROOT/install/tui.py" "$@"; rc=$?
  [ "$rc" = 97 ] || exit "$rc"
fi

# running as root on purpose (SHADOWS_ALLOW_ROOT: a container, a VM): there is nothing to ask sudo for
if [ "$(id -u)" = 0 ]; then
  sudo() { while [ "${1:-}" = -n ] || [ "${1:-}" = -v ] || [ "${1:-}" = -E ]; do [ "$1" = -v ] && return 0; shift; done; "$@"; }
fi
# find, sort and friends: a minimal system image can lack them
for c in find sort tar; do
  command -v "$c" >/dev/null 2>&1 && continue
  command -v "$c" >/dev/null 2>&1 || [ "$DRY_RUN" = 1 ] || { fail "$c is missing. Install findutils, coreutils and tar, then run ./install.sh again."; exit 1; }
  break
done

STAMP="$(date +%Y%m%d-%H%M%S)"
BK="$HOME/.config/darkshadows-shell-backup-$STAMP"
LOG="${RICE_LOG:-$(mktemp "${TMPDIR:-/tmp}/darkshadows-shell-install-XXXXXX.log")}"
IN_HYPR=0; [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1 && IN_HYPR=1
IN_NIRI=0; [ -n "${NIRI_SOCKET:-}" ] && command -v niri >/dev/null 2>&1 && IN_NIRI=1
IN_MANGO=0; [ "$IN_HYPR$IN_NIRI" = 00 ] && [ -n "${MANGO_INSTANCE_SIGNATURE:-}" ] && command -v mmsg >/dev/null 2>&1 && IN_MANGO=1
IN_DRIFT=0; case "${XDG_CURRENT_DESKTOP:-}" in *driftwm*) [ "$IN_HYPR$IN_NIRI$IN_MANGO" = 000 ] && IN_DRIFT=1 ;; esac
IN_SWAY=0; [ "$IN_HYPR$IN_NIRI$IN_MANGO$IN_DRIFT" = 0000 ] && [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null 2>&1 && IN_SWAY=1
BIN="$HOME/.local/bin"
SUDO_PID=""
cleanup() { [ -n "$SUDO_PID" ] && kill "$SUDO_PID" 2>/dev/null; rm -f "${PKG_SPLIT:-}" "${PRE_LIST:-}"; show_cursor; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# one installer at a time: two of them write the same staging files, checksums and backups.
# A GUI update holds rice-update's lock and passes RICE_UPDATE_LOCK=1, so its child is not stopped by this one.
if [ "$DRY_RUN" != 1 ] && [ "${RICE_UPDATE_LOCK:-0}" != 1 ]; then
  mkdir -p "$HOME/.cache/rice"
  exec 9>"$HOME/.cache/rice/update.lock"
  if ! flock -n 9; then
    # an older installer passed its lock on to the shell it had started, which then held it until the next login: only
    # an installer or an update that really runs counts
    really=0
    for p in /proc/[0-9]*; do
      [ "$p" = "/proc/$$" ] && continue
      find "$p/fd" -lname "$HOME/.cache/rice/update.lock*" 2>/dev/null | grep -q . || continue
      line="$(tr '\0' ' ' <"$p/cmdline" 2>/dev/null)"
      case "$line" in
        *"rice-update watch"*) ;;
        *install.sh*|*rice-update*) really=1 ;;
      esac
    done
    [ "$really" = 0 ] || { fail "Another update is already running. Wait for it to finish."; exit 1; }
    exec 9>&-
    rm -f "$HOME/.cache/rice/update.lock"
    exec 9>"$HOME/.cache/rice/update.lock"
    flock -n 9 || { fail "Another update is already running. Wait for it to finish."; exit 1; }
  fi
fi

# ------------------------------------------------------------------ helpers
# ver_newer A B: true when version A is newer than B ("2.1" == "2.10" > "2.02")
ver_newer() {
  python3 - "$1" "$2" <<'PY' 2>/dev/null
import sys
def k(v):
    a, _, b = v.strip().lstrip("vV").partition(".")
    try:
        return (int(a or 0), float("0." + (b.replace(".", "") or "0")))
    except ValueError:
        return (0, 0.0)
sys.exit(0 if k(sys.argv[1]) > k(sys.argv[2]) else 1)
PY
}
# ---- your own edits survive updates (V4.32) ----
# The installer remembers what it wrote (~/.config/rice/installed.sums). A Quickshell file (.qml, .js) you changed
# since then is kept as it is on an update, as long as the shell's own version of that file is still the same one.
# V9.2.1: when the new version changes that file too, the new one goes in and yours lies next to it as FILE.rice-mine (the
# summary lists it). Before, yours stayed there: an old Bar.qml among new files, and Quickshell loads all of them or none.
# One changed line, and after the next update there was no bar and no launcher ("NotchShape is not a type").
# Before there was a list, the version the repo had before this update (git) tells if it was changed.
SUMS="$HOME/.config/rice/installed.sums"
# one line per file: appending on every update made this grow without end (and every check below slower)
[ -f "$SUMS" ] && awk 'NF >= 2 { h = $1; sub(/^[^ ]+  */, ""); s[$0] = h } END { for (k in s) print s[k] "  " k }' "$SUMS" >"$SUMS.tmp" && mv "$SUMS.tmp" "$SUMS"
KEPTF="$HOME/.cache/rice/kept-edits"
PREV_REV=""
sum_of() { sha256sum 2>/dev/null | cut -c1-64; }
installed_sum() {
  [ -f "$SUMS" ] || return 0
  RICE_INSTALLED_PATH="$1" awk 'substr($0, 67) == ENVIRON["RICE_INSTALLED_PATH"] { hash = $1 } END { print hash }' "$SUMS" 2>/dev/null
}
rec_sum() { # Record only files that copy_tree actually installed.
  local hash
  [ "$DRY_RUN" = 1 ] && return 0
  case "$1" in "$HOME"/*) ;; *) return 0 ;; esac
  case "$1" in *$'\n'*) return 0 ;; esac
  [ -f "$1" ] && [ ! -L "$1" ] || return 0
  hash="$(sum_of <"$1")"
  [ "${#hash}" = 64 ] || return 1
  mkdir -p "$(dirname "$SUMS")"
  printf '%s  %s\n' "$hash" "${1#"$HOME"/}" >>"$SUMS"
}
user_edited() { # user_edited SRC DST: true when you changed DST after the installer wrote it
  local src="$1" dst="$2" rel cur rec old
  [ "${RICE_OVERWRITE:-0}" = 1 ] && return 1
  case "$dst" in "$HOME"/.config/quickshell/*.qml|"$HOME"/.config/quickshell/*.js) ;; *) return 1 ;; esac
  rel="${dst#"$HOME"/}"
  cur="$(sum_of <"$dst")"
  rec="$(installed_sum "$rel")"
  if [ -n "$rec" ]; then [ "$cur" != "$rec" ]; return; fi
  [ -n "$PREV_REV" ] || return 1
  git -C "$ROOT" cat-file -e "$PREV_REV:${src#"$ROOT"/}" 2>/dev/null || return 1      # not in that version
  old="$(git -C "$ROOT" show "$PREV_REV:${src#"$ROOT"/}" 2>/dev/null | sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" | sum_of)"
  [ -n "$old" ] && [ "$cur" != "$old" ]
}
still_fits() { # still_fits SRC DST NEW: the shell's own file did not change since you changed yours, so yours still fits
  local rel rec new
  new="$(sum_of <"$3")"
  rel="${2#"$HOME"/}"
  rec="$(installed_sum "$rel")"
  if [ -z "$rec" ] && [ -n "$PREV_REV" ]; then
    rec="$(git -C "$ROOT" show "$PREV_REV:${1#"$ROOT"/}" 2>/dev/null | sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" | sum_of)"
  fi
  [ "$rec" = "$new" ]
}
set_aside() { # set_aside DST: yours goes next to it, the new one takes its place
  cp -a "$1" "$1.rice-mine" || return 1
  mkdir -p "$(dirname "$KEPTF")"; printf '%s\n' "${1#"$HOME"/}" >>"$KEPTF"
}

# V6.83: the files you had before this run. Only those go into its backup: a file this run wrote a moment before
# (the Hyprland config, cursor.json) was saved too, so the first backup held the shell's own files as "yours"
PRE_LIST="$(mktemp "${TMPDIR:-/tmp}/darkshadows-shell-pre-XXXXXX")"
if [ "$DRY_RUN" != 1 ]; then
  for d in "$HOME/.config" "$HOME/.icons" "$HOME/.local/bin" "$HOME/.local/share/rice" "$HOME/.local/share/applications"; do
    [ -d "$d" ] && find "$d" -path "$HOME/.config/darkshadows-shell-backup-*" -prune -o \( -type f -o -type l \) -print 2>/dev/null
  done >"$PRE_LIST"
fi
export RICE_PRE="$PRE_LIST"
was_there() { grep -Fxq -- "$1" "$PRE_LIST" 2>/dev/null; }

# put SRC DST: copy one file, fill in @HOME@/@USER@, back up what it replaces
put() {
  local src="$1" dst="$2" rel
  [ "$DRY_RUN" = 1 ] && return 0
  if { [ -e "$dst" ] || [ -L "$dst" ]; } && was_there "$dst"; then
    rel="${dst#"$HOME"/}"
    if [ ! -e "$BK/$rel" ]; then
      mkdir -p "$BK/$(dirname "$rel")"
      cp -aL "$dst" "$BK/$rel" 2>/dev/null || warn "could not back up ~/$rel (it is replaced anyway)"
    fi
  fi
  [ -L "$dst" ] && rm -f "$dst"
  mkdir -p "$(dirname "$dst")"
  if grep -qI . "$src" 2>/dev/null; then
    sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" "$src" >"$dst" || return 1
  else
    cp -f "$src" "$dst" || return 1
  fi
  [ -x "$src" ] && chmod +x "$dst"
  return 0
}
# V6.80: a file the installer changes in place (not replaced with a new one: the GTK settings, btop's config, lines
# added to hyprland.lua, the fixes of fixup.py) gets a copy in this run's backup first, like every replaced file.
# Before, only replaced files were saved, so "every file it changes is backed up" was not true for these
bk_one() { # bk_one FILE
  local f="$1" rel
  [ "$DRY_RUN" = 1 ] && return 0
  [ -f "$f" ] || return 0
  case "$f" in "$HOME"/*) ;; *) return 0 ;; esac
  was_there "$f" || return 0
  rel="${f#"$HOME"/}"
  [ -e "$BK/$rel" ] && return 0
  mkdir -p "$BK/$(dirname "$rel")"
  cp -aL "$f" "$BK/$rel" 2>/dev/null || warn "could not back up ~/$rel"
}
prune_installed_tree() {
  local src="$1" dst="$2" prefix root home_root records record path rel file parent hash
  case "$dst" in "$HOME"/*) ;; *) return 0 ;; esac
  [ -f "$SUMS" ] || return 0
  prefix="${dst#"$HOME"/}/"
  root="$(cd "$dst" && pwd -P)" || return 0
  home_root="$(cd "$HOME" && pwd -P)" || return 0
  [ "$root" = "$home_root/${prefix%/}" ] || return 0
  records="$(cat "$SUMS")" || return 0
  # The manifest is the only evidence of ownership. Walk its entries, not the user directory.
  while IFS= read -r record; do
    path="${record#*  }"
    case "$path" in "$prefix"*) rel="${path#"$prefix"}" ;; *) continue ;; esac
    case "/$rel/" in *'/../'*|*'/./'*|*'//'*|*'.rice-mine/'*) continue ;; esac
    [ ! -e "$src/$rel" ] && [ ! -L "$src/$rel" ] || continue
    file="$dst/$rel"
    [ -f "$file" ] && [ ! -L "$file" ] && [ ! -e "$file.rice-mine" ] || continue
    parent="$(cd "$(dirname "$file")" && pwd -P)" || continue
    # A linked subdirectory can point outside the managed copy.
    [ "$parent" = "$root/$(dirname "$rel")" ] || { [ "$parent" = "$root" ] && [ "$(dirname "$rel")" = . ]; } || continue
    hash="$(installed_sum "$path")"
    [ "${#hash}" = 64 ] && [ "$hash" = "$(sum_of <"$file")" ] || continue
    mkdir -p "$BK/$(dirname "$path")" || continue
    if [ ! -e "$BK/$path" ]; then
      cp -a -- "$file" "$BK/$path" || continue
    fi
    # Forget ownership before removal so a user can reuse this path safely.
    if ! RICE_INSTALLED_PATH="$path" awk 'substr($0, 67) != ENVIRON["RICE_INSTALLED_PATH"]' "$SUMS" >"$SUMS.tmp" ||
       ! mv -f "$SUMS.tmp" "$SUMS"; then
      continue
    fi
    if rm -f -- "$file"; then
      mkdir -p "$(dirname "$KEPTF")"
      printf 'removed %s\n' "$path" >>"$KEPTF.removed"
    fi
  done <<<"$records"
}

copy_tree() { # copy_tree SRC_DIR DST_DIR
  local src="$1" dst="$2" f rel d stage
  local -a kept_files=() staged=()
  [ "$DRY_RUN" != 1 ] && [ -d "$src" ] || return 0
  mkdir -p "$dst" || return 1
  stage="$(mktemp -d "$dst/.rice-stage.XXXXXX")" || return 1
  # Install new files first, stage replacements, then publish shell.qml last.
  while IFS= read -r -d '' f; do
    rel="${f#"$src"/}"
    d="$dst/$rel"
    if [ -e "$d" ] || [ -L "$d" ]; then
      kept_files+=("$f")
    else
      if ! put "$f" "$d" || ! rec_sum "$d"; then
        rm -rf -- "$stage"
        return 1
      fi
    fi
  done < <(find -L "$src" -type f ! -name '*.bak*' ! -name '.gitkeep' ! -name shell.qml -print0)
  [ ! -f "$src/shell.qml" ] || kept_files+=("$src/shell.qml")
  for f in "${kept_files[@]}"; do
    rel="${f#"$src"/}"
    d="$dst/$rel"
    put "$f" "$stage/$rel" || { rm -rf -- "$stage"; return 1; }
    if cmp -s "$stage/$rel" "$d"; then continue; fi
    if [ -f "$d" ] && user_edited "$f" "$d"; then
      if still_fits "$f" "$d" "$stage/$rel"; then continue; fi
      set_aside "$d" || { rm -rf -- "$stage"; return 1; }
    fi
    bk_one "$d"
    staged+=("$rel")
  done
  for rel in "${staged[@]}"; do
    d="$dst/$rel"
    [ ! -L "$d" ] || rm -f -- "$d"
    if ! mv -f -- "$stage/$rel" "$d" || ! rec_sum "$d"; then
      rm -rf -- "$stage"
      return 1
    fi
  done
  rm -rf -- "$stage"
  prune_installed_tree "$src" "$dst"
  return 0
}
missing_cmds() {
  local c out=() PATH="$HOME/.local/bin:$PATH"
  for c in "${NEED_CMDS[@]}"; do
    command -v "$c" >/dev/null 2>&1 && continue
    # (the wallpaper daemon by its older name, and Quickshell by its long one)
    [ "$c" = awww ] && command -v swww >/dev/null 2>&1 && continue
    # (where there is no hypridle and no hyprlock, sway's do it)
    case "$c" in hypridle) command -v swayidle >/dev/null 2>&1 && continue ;; hyprlock) command -v swaylock >/dev/null 2>&1 && continue ;; esac
    out+=("$c")
  done
  echo "${out[*]:-}"
}
# run a tool with a time limit so one stuck program can never freeze the installer
# (9>&-: what is started from here must not keep the installer's lock)
t() { timeout "${T:-25}" "$@" 9>&-; }
# start something in the background, detached from the installer
detach() { setsid -f "$@" >/dev/null 2>&1 </dev/null 9>&- || true; }
# V5.06: the reboot at the end, one way after another: systemd (and with sudo when something blocks it, a program
# holding a "do not reboot" lock or a second user logged in), elogind, then plain sudo. The terminal is there, so
# sudo may ask for the password
reboot_now() {
  sync
  if [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then
    systemctl reboot 2>>"$LOG" && return 0
    sudo systemctl reboot -i 2>>"$LOG" && return 0
  fi
  if command -v loginctl >/dev/null 2>&1; then loginctl reboot 2>>"$LOG" && return 0; fi
  bash "$ROOT/bin/rice-sys" reboot 2>>"$LOG" && return 0
  sudo reboot 2>>"$LOG" && return 0
  return 1
}
config_dirs() { local d; for d in "$ROOT"/config/*/; do [ -d "$d" ] && basename "$d"; done; }
pretty_dir() {
  case "$1" in
    hypr) echo "Hyprland" ;; swaync) echo "Notifications (swaync)" ;;
    rofi) echo "Rofi" ;; matugen) echo "Matugen colors" ;; kitty) echo "Kitty terminal" ;;
    fastfetch) echo "Fastfetch" ;; btop) echo "btop theme (transparent)" ;; fish) echo "Fish shell" ;; *) echo "$1" ;;
  esac
}

# ------------------------------------------------------------------ window manager: Hyprland, niri, MangoWM, sway, DriftWM, or more of them
# what runs now, or what is installed, or what was set up before
wm_guess() {
  # what was set up before says it best, as long as it has the one that runs now
  local saved now=""; saved="$(wm_set "$(cat "$HOME/.config/rice/wm" 2>/dev/null)" 2>/dev/null)"
  [ "$IN_NIRI" = 1 ] && now=niri; [ "$IN_HYPR" = 1 ] && now=hyprland; [ "$IN_MANGO" = 1 ] && now=mango; [ "$IN_SWAY" = 1 ] && now=sway; [ "$IN_DRIFT" = 1 ] && now=drift
  if [ -n "$saved" ] && { [ -z "$now" ] || case "+$saved+" in *"+$now+"*) true ;; *) [ "$saved" = both ] && { [ "$now" = hyprland ] || [ "$now" = niri ]; } ;; esac; }; then echo "$saved"; return; fi
  if [ "$IN_NIRI" = 1 ]; then echo niri; return; fi
  if [ "$IN_HYPR" = 1 ]; then
    if command -v niri >/dev/null 2>&1 && grep -qs "generated by rice-niri" "$HOME/.config/niri/config.kdl"; then echo both; else echo hyprland; fi
    return
  fi
  [ "$IN_MANGO" = 1 ] && { echo mango; return; }
  [ "$IN_SWAY" = 1 ] && { echo sway; return; }
  [ "$IN_DRIFT" = 1 ] && { echo drift; return; }
  if command -v niri >/dev/null 2>&1 && ! command -v Hyprland >/dev/null 2>&1; then echo niri; return; fi
  if command -v mango >/dev/null 2>&1 && ! command -v Hyprland >/dev/null 2>&1; then echo mango; return; fi
  if command -v driftwm >/dev/null 2>&1 && ! command -v Hyprland >/dev/null 2>&1; then echo drift; return; fi
  if command -v sway >/dev/null 2>&1 && ! command -v Hyprland >/dev/null 2>&1; then echo sway; return; fi
  echo hyprland
}
has_hypr() { case "+$WM+" in *+hyprland+*|+both+) return 0 ;; esac; return 1; }
has_niri() { case "+$WM+" in *+niri+*|+both+) return 0 ;; esac; return 1; }
has_mango() { case "+$WM+" in *+mango+*) return 0 ;; esac; return 1; }
has_sway() { case "+$WM+" in *+sway+*) return 0 ;; esac; return 1; }
has_drift() { case "+$WM+" in *+drift+*) return 0 ;; esac; return 1; }
wm_name() {
  local l=() i o; has_hypr && l+=(Hyprland); has_niri && l+=(niri); has_mango && l+=(MangoWM); has_sway && l+=(sway); has_drift && l+=(DriftWM)
  o="${l[0]}"; for ((i = 1; i < ${#l[@]}; i++)); do if [ "$i" = $((${#l[@]} - 1)) ]; then o="$o and ${l[i]}"; else o="$o, ${l[i]}"; fi; done
  echo "$o"
}
# the packages for that choice: those of the others are added; without Hyprland it (and its portal) is left out
wm_packages() {
  local p keep=()
  if has_niri; then
    ARCH_PKGS+=("${PKG_NIRI[@]}"); FEDORA_PKGS+=("${FPKG_NIRI[@]}"); FEDORA_COPRS+=("$FEDORA_NIRI_COPR")
    DEBIAN_PKGS+=("${DPKG_NIRI[@]}"); SUSE_PKGS+=("${SPKG_NIRI[@]}"); VOID_PKGS+=("${VPKG_NIRI[@]}")
    NEED_CMDS+=(niri xwayland-satellite)
  fi
  if has_mango; then
    ARCH_PKGS+=("${PKG_MANGO[@]}"); FEDORA_PKGS+=("${FPKG_MANGO[@]}"); DEBIAN_PKGS+=("${DPKG_MANGO[@]}"); SUSE_PKGS+=("${SPKG_MANGO[@]}"); VOID_PKGS+=("${VPKG_MANGO[@]}")
    NEED_CMDS+=(mango mmsg wlr-randr)
  fi
  if has_sway; then
    # a sway that is here already stays what it is: SwayFX and sway cannot both be installed
    if command -v sway >/dev/null 2>&1; then
      PKG_SWAY=("${PKG_SWAY[@]:1}"); FPKG_SWAY=("${FPKG_SWAY[@]:1}"); DPKG_SWAY=("${DPKG_SWAY[@]:1}"); SPKG_SWAY=("${SPKG_SWAY[@]:1}"); VPKG_SWAY=("${VPKG_SWAY[@]:1}")
    fi
    ARCH_PKGS+=("${PKG_SWAY[@]}"); FEDORA_PKGS+=("${FPKG_SWAY[@]}"); DEBIAN_PKGS+=("${DPKG_SWAY[@]}"); SUSE_PKGS+=("${SPKG_SWAY[@]}"); VOID_PKGS+=("${VPKG_SWAY[@]}")
    NEED_CMDS+=(sway swaymsg)
  fi
  if has_drift; then
    ARCH_PKGS+=("${PKG_DRIFT[@]}"); FEDORA_PKGS+=("${FPKG_DRIFT[@]}"); DEBIAN_PKGS+=("${DPKG_DRIFT[@]}"); SUSE_PKGS+=("${SPKG_DRIFT[@]}"); VOID_PKGS+=("${VPKG_DRIFT[@]}")
    NEED_CMDS+=(driftwm wlr-randr)
  fi
  has_hypr && VOID_PKGS+=("${VPKG_HYPR[@]}")
  if [ "$FAMILY" = void ] && ! has_hypr; then      # (there swayidle and the shell's own lock screen do it)
    for p in "${NEED_CMDS[@]}"; do case "$p" in hyprlock|hypridle) ;; *) keep+=("$p") ;; esac; done; NEED_CMDS=("${keep[@]}" swayidle); keep=()
  fi
  if ! has_hypr; then
    for p in "${ARCH_PKGS[@]}"; do case "$p" in hyprland|xdg-desktop-portal-hyprland) ;; *) keep+=("$p") ;; esac; done
    ARCH_PKGS=("${keep[@]}"); keep=()
    for p in "${FEDORA_PKGS[@]}"; do case "$p" in hyprland|xdg-desktop-portal-hyprland) ;; *) keep+=("$p") ;; esac; done
    FEDORA_PKGS=("${keep[@]}"); keep=()
    for p in "${DEBIAN_PKGS[@]}"; do case "$p" in hyprland|xdg-desktop-portal-hyprland|hyprsunset) ;; *) keep+=("$p") ;; esac; done
    DEBIAN_PKGS=("${keep[@]}"); keep=()
    for p in "${SUSE_PKGS[@]}"; do case "$p" in hyprland|xdg-desktop-portal-hyprland|hyprsunset) ;; *) keep+=("$p") ;; esac; done
    SUSE_PKGS=("${keep[@]}"); keep=()
    for p in "${NEED_CMDS[@]}"; do [ "$p" = Hyprland ] || keep+=("$p"); done
    NEED_CMDS=("${keep[@]}")
  fi
}
remember_wm() { mkdir -p "$HOME/.config/rice"; echo "$WM" >"$HOME/.config/rice/wm"; }

# ------------------------------------------------------------------ steps
sudo_keepalive() {
  [ "$DRY_RUN" = 1 ] && return 0
  info "Some steps need administrator rights (sudo)."
  # (sudo true: some systems ask for a password with -v although none is needed)
  if ! sudo -n true 2>/dev/null && ! sudo -v && ! sudo true; then
    # a first install without its packages would leave a desktop that does not start
    if [ "$MODE" != update ] && ! command -v qs >/dev/null 2>&1 && ! command -v quickshell >/dev/null 2>&1; then
      fail "sudo did not work, and the packages the shell is made of are missing. Nothing was changed: run ./install.sh again."
      exit 1
    fi
    fail "sudo failed, skipping packages"; return 1
  fi
  ( while true; do sudo -n true 2>/dev/null; sleep 50; done ) &
  SUDO_PID=$!
}

PKG_SPLIT="$(mktemp)"
pkg_check() { # writes "repo NAME" / "aur NAME" lines for every package in ARCH_PKGS
  local p
  : >"$PKG_SPLIT"
  for p in "${ARCH_PKGS[@]}"; do
    if pacman -Si "$p" >/dev/null 2>&1; then echo "repo $p"; else echo "aur $p"; fi >>"$PKG_SPLIT"
  done
}
pkg_load() {
  REPO_PKGS=(); AUR_PKGS=()
  local kind p
  while read -r kind p; do
    if [ "$kind" = repo ]; then REPO_PKGS+=("$p"); else AUR_PKGS+=("$p"); fi
  done <"$PKG_SPLIT"
}

# fedora_check: writes the names of the FEDORA_PKGS your repositories have (one per line)
fedora_check() {
  local names=() p
  for p in "${FEDORA_PKGS[@]}"; do IFS='|' read -r -a alts <<<"$p"; names+=("${alts[@]}"); done
  dnf repoquery -q --qf '%{name}\n' "${names[@]}" 2>/dev/null | sort -u >"$PKG_SPLIT"
  return 0
}
# fedora_pick "a|b": the first name your repositories have (nothing when none)
fedora_pick() {
  local a
  IFS='|' read -r -a alts <<<"$1"
  for a in "${alts[@]}"; do grep -qx "$a" "$PKG_SPLIT" 2>/dev/null && { echo "$a"; return 0; }; done
  return 0
}

# matugen from its GitHub releases (Fedora 43 and older have no package): ~/.local/bin/matugen
matugen_download() {
  local arch url d
  arch="$(uname -m)"
  url="https://github.com/InioX/matugen/releases/download/v$MATUGEN_VERSION/matugen-$MATUGEN_VERSION-$arch.tar.gz"
  d="$(mktemp -d)"
  if fetch_verified "$url" "$d/m.tar.gz" "matugen-$MATUGEN_VERSION-$arch.tar.gz" &&
     extract_verified "$d/m.tar.gz" "$d"; then
    local bin; bin="$(find "$d" -type f -name matugen | head -1)"
    # a release asset is a binary, not a script: an ELF for this machine or nothing
    if [ -n "$bin" ] && [ "$(head -c 4 "$bin" | od -An -tx1 | tr -d ' \n')" = "7f454c46" ]; then
      mkdir -p "$HOME/.local/bin"; install -m 755 "$bin" "$HOME/.local/bin/matugen"; rm -rf "$d"; return 0
    fi
  fi
  rm -rf "$d"
  return 1
}

# the installed Hyprland is older than the Lua config needs: prints its version, nothing when it is fine or missing
hypr_too_old() {
  command -v Hyprland >/dev/null 2>&1 || return 0
  local v maj min
  v="$(timeout 10 Hyprland --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)"
  [ -n "$v" ] || return 0
  maj="${v%%.*}"; min="${v#*.}"
  if [ "$maj" -lt "$HYPR_MIN_MAJOR" ] || { [ "$maj" -eq "$HYPR_MIN_MAJOR" ] && [ "$min" -lt "$HYPR_MIN_MINOR" ]; }; then echo "$v"; fi
  return 0
}

# what is special about this flavour of the family (shown once at the start)
flavor_notes() {
  case "$DISTRO_FLAVOR" in
    cachyos)     note "CachyOS: its own repositories are used, and paru (which CachyOS ships) installs the AUR packages." ;;
    endeavouros) note "EndeavourOS: plain Arch with yay or paru, everything is installed from the Arch repositories and the AUR." ;;
    garuda)      note "Garuda: Arch based, paru is used for the AUR packages." ;;
    ubuntu|debian|linuxmint|pop|zorin|neon|kali|elementary|tuxedo)
                 note "apt: what your release does not have comes from the Dux Labs repository (Quickshell, niri) or is built here (install/native.sh)." ;;
    opensuse*)   note "zypper: Quickshell and matugen come from the Dux Labs repository, the rest from openSUSE (install/native.sh)." ;;
    manjaro)     warn "Manjaro holds packages back for weeks. Hyprland may be older than 0.55 (the Lua config needs 0.55): CachyOS or EndeavourOS work better." ;;
    nobara)      note "Nobara: Fedora based, the Fedora steps below are used." ;;
    gentoo|funtoo|calculate|redcore)
                 note "Gentoo: the GURU and hyproverlay repositories are turned on and everything is emerged (install/gentoo.sh). The first time compiles for an hour or more." ;;
    void)        note "Void: everything comes from Void's own repositories, services are turned on with runit. Hyprland is the exception: a community repository has it (install/void.sh)." ;;
    artix)       note "Artix ($INIT_SYS, no systemd): Arch's repositories are turned on when Hyprland is not in Artix's own, services are turned on with $INIT_SYS, and a login session with its own D-Bus is added." ;;
  esac
}

aur_helper() {
  if [ -n "$HELPER_ARG" ]; then command -v "$HELPER_ARG" >/dev/null 2>&1 && echo "$HELPER_ARG"; return 0; fi
  command -v paru >/dev/null 2>&1 && { echo paru; return; }; command -v yay >/dev/null 2>&1 && echo yay; return 0
}
# paru from the AUR the same way yay is built
install_paru() {
  local d rc
  d="$(mktemp -d)"
  sudo pacman -S --needed --noconfirm git base-devel rust &&
  timeout 120 git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$d/paru-bin" &&
  (cd "$d/paru-bin" && makepkg -si --noconfirm --needed)
  rc=$?
  rm -rf "$d"
  return $rc
}

install_yay() {
  local d
  d="$(mktemp -d)"
  sudo pacman -S --needed --noconfirm git base-devel &&
  timeout 120 git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$d/yay-bin" &&
  (cd "$d/yay-bin" && makepkg -si --noconfirm --needed)
  local rc=$?
  rm -rf "$d"
  return $rc
}

# ---- without systemd (Artix: OpenRC, runit, s6, dinit) ----
# svc_on LABEL SYSTEMD_NAME OTHER_NAMES: turn a service on now and at boot, with this computer's init
svc_on() {
  if [ "$INIT_SYS" = systemd ]; then task "$1" sudo systemctl enable --now "$2.service"
  else task "$1" sudo "$ROOT/bin/rice-sys" service-enable "$3"; fi
}
# Artix: Hyprland and most of the desktop are in Arch's repositories ([extra]). Artix's way to use them is
# artix-archlinux-support plus an [extra] section in pacman.conf (Artix wiki: "Repositories")
artix_repos() {
  [ "$DISTRO_ID" = artix ] || return 0
  grep -qE '^[[:space:]]*\[extra\]' /etc/pacman.conf 2>/dev/null && return 0
  pacman -Si hyprland >/dev/null 2>&1 && return 0
  note "Hyprland is not in Artix's own repositories: turning on Arch's [extra] repository (artix-archlinux-support)"
  task "Arch repository support (artix-archlinux-support)" sudo pacman -Sy --needed --noconfirm artix-archlinux-support || {
    warn "artix-archlinux-support could not be installed: Hyprland may be missing. See the Artix wiki, \"Repositories\""; return 0; }
  task "Adding [extra] to /etc/pacman.conf (a copy stays as pacman.conf.bak-darkshadow)" sudo sh -c '
    [ -e /etc/pacman.conf.bak-darkshadow ] || cp /etc/pacman.conf /etc/pacman.conf.bak-darkshadow
    grep -qE "^[[:space:]]*\[extra\]" /etc/pacman.conf ||
      printf "\n# Arch Linux repositories, after the Artix ones (added by DarkShadow'"'"'s Shell)\n[extra]\nInclude = /etc/pacman.d/mirrorlist-arch\n" >>/etc/pacman.conf'
  task "Arch's signing keys" sudo pacman-key --populate archlinux
  task "Reading the package lists" sudo pacman -Sy
}
# what systemd would do, done with the init this computer has: Artix's service scripts (NAME-openrc ...),
# D-Bus, elogind (the seat Hyprland and niri need) and NetworkManager turned on, and a login session with D-Bus
nosystemd_setup() {
  [ "$INIT_SYS" = systemd ] && return 0
  [ "$FAMILY" = arch ] || return 0
  if [ "$DISTRO_ID" = artix ] && [ "$INIT_SYS" != other ]; then
    local svcp=() p
    for p in "${ARTIX_SVC_PKGS[@]}" sddm; do
      case "$p" in elogind|dbus) : ;; *) pacman -Qi "$p" >/dev/null 2>&1 || continue ;; esac
      pacman -Qi "$p-$INIT_SYS" >/dev/null 2>&1 && continue
      pacman -Si "$p-$INIT_SYS" >/dev/null 2>&1 && svcp+=("$p-$INIT_SYS")
    done
    if [ "${#svcp[@]}" -gt 0 ]; then
      task "Service scripts for $INIT_SYS: ${svcp[*]}" sudo pacman -S --needed --noconfirm "${svcp[@]}" ||
        warn "Some service scripts could not be installed: ${svcp[*]}"
    fi
  fi
  local s
  for s in "${ARTIX_SERVICES[@]}"; do
    if [ "$s" = NetworkManager ] && pgrep -x connmand >/dev/null 2>&1; then
      warn "ConnMan runs your network: NetworkManager is not turned on (two of them fight). The Wi-Fi menu needs NetworkManager:"
      note "  turn ConnMan off and NetworkManager on with $INIT_SYS, then reboot"
      continue
    fi
    [ -n "$("$ROOT/bin/rice-sys" service-has "$s")" ] || continue
    svc_on "Turning on ${s%%|*} ($INIT_SYS)" "${s%%|*}" "$s"
  done
  if ! pgrep -x elogind-daemon >/dev/null 2>&1 && ! pgrep -x elogind >/dev/null 2>&1 && ! pgrep -x seatd >/dev/null 2>&1; then
    warn "Neither elogind nor seatd is running: Hyprland and niri need one of them to start. Reboot once; if it stays, turn elogind on with $INIT_SYS"
  fi
  task "Login sessions with their own D-Bus (no systemd)" nosystemd_sessions
}
# a display manager starts Hyprland without a D-Bus session when there is no systemd: notifications, the tray,
# portals and the Bluetooth menu then do not work. These sessions start it inside dbus-run-session
nosystemd_sessions() {
  # (DriftWM's own session script brings a bus where there is none)
  command -v dbus-daemon >/dev/null 2>&1 || { echo "dbus-daemon not found (the dbus package)"; return 0; }
  # dbus-run-session makes a bus with an "abstract" address; Flatpak (Spotify, Discord ...) and the portals cannot use
  # that ("Unknown or unsupported transport disabled"). This starts the bus at $XDG_RUNTIME_DIR/bus, where systemd
  # would have put it, and stops it with the session
  local w=/usr/local/bin/rice-session d=/usr/share/wayland-sessions h
  sudo mkdir -p "$d" /usr/local/bin || return 1
  sudo tee "$w" >/dev/null <<'SESSION' || return 1
#!/bin/sh
# rice-session CMD...: runs CMD (Hyprland, niri) with a D-Bus session bus at $XDG_RUNTIME_DIR/bus (DarkShadow's Shell, no systemd)
rt="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
sock="$rt/bus"
[ -d "$rt" ] && [ -w "$rt" ] || exec dbus-run-session "$@"
alive() { [ -S "$sock" ] && dbus-send --bus="unix:path=$sock" --dest=org.freedesktop.DBus --print-reply /org/freedesktop/DBus org.freedesktop.DBus.GetId >/dev/null 2>&1; }
if alive; then
  export DBUS_SESSION_BUS_ADDRESS="unix:path=$sock"
  exec "$@"
fi
rm -f "$sock"
pid="$(dbus-daemon --session --address="unix:path=$sock" --fork --print-pid)" || exec dbus-run-session "$@"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$sock"
"$@"; rc=$?
kill "$pid" 2>/dev/null
exit "$rc"
SESSION
  sudo chmod 755 "$w" || return 1
  if command -v Hyprland >/dev/null 2>&1; then
    h=Hyprland; command -v start-hyprland >/dev/null 2>&1 && h=start-hyprland
    printf '[Desktop Entry]\nName=Hyprland (DarkShadow)\nComment=Hyprland with its own D-Bus session, for systems without systemd\nExec=%s %s\nType=Application\nDesktopNames=Hyprland\n' "$w" "$h" |
      sudo tee "$d/darkshadow-hyprland.desktop" >/dev/null || return 1
    echo "Hyprland (DarkShadow)"
  fi
  if command -v niri >/dev/null 2>&1; then
    printf '[Desktop Entry]\nName=niri (DarkShadow)\nComment=niri with its own D-Bus session, for systems without systemd\nExec=%s niri --session\nType=Application\nDesktopNames=niri\n' "$w" |
      sudo tee "$d/darkshadow-niri.desktop" >/dev/null || return 1
    echo "niri (DarkShadow)"
  fi
  local n c
  for c in "mango MangoWM mango;wlroots" "sway sway sway" "driftwm DriftWM driftwm"; do
    read -r c n h <<<"$c"
    command -v "$c" >/dev/null 2>&1 || continue
    printf '[Desktop Entry]\nName=%s (DarkShadow)\nComment=%s with its own D-Bus session, for systems without systemd\nExec=%s %s\nType=Application\nDesktopNames=%s\n' "$n" "$n" "$w" "$c" "$h" |
      sudo tee "$d/darkshadow-$c.desktop" >/dev/null || return 1
    echo "$n (DarkShadow)"
  done
  return 0
}

step_packages() {
  case "$FAMILY" in
    arch)
      sudo_keepalive || return 0
      if [ "$DRY_RUN" = 1 ]; then
        info "would install ${#ARCH_PKGS[@]} packages: ${ARCH_PKGS[*]}"; return 0
      fi
      # a stuck pacman is almost always another pacman, or its lock file left behind
      if pgrep -x pacman >/dev/null 2>&1; then
        warn "Another pacman is running right now (a software center, another terminal?). Wait for it, or this waits too."
      elif [ -e /var/lib/pacman/db.lck ]; then
        warn "pacman's lock file is left behind from an update that was stopped: sudo rm /var/lib/pacman/db.lck"
      fi
      artix_repos
      if [ "${NO_UPGRADE:-0}" = 1 ]; then
        note "Skipping the system update (--no-upgrade): if a package then fails to download, run: sudo pacman -Syu"
      else
        note "A full system update can take long on a slow connection or an old system. Skip it with ./install.sh --no-upgrade"
        # Artix with Arch's [extra]: Artix's own build of a package replaces Arch's, and the old one's split-off part
        # has to go ("geocode-glib-2 -> world/geocode-glib: remove geocode-glib-common?"). --noconfirm says no to
        # that and the update fails; --ask=4 says yes to removing the conflicting package (Artix's wiki does the same)
        ask=(); [ "$DISTRO_ID" = artix ] && ask=(--ask=4)
        live "Updating your system first (Arch needs this before new packages)" sudo pacman -Syu --noconfirm "${ask[@]}" ||
          { [ "$DISTRO_ID" = artix ] && warn "On Artix a package from Arch can clash with Artix's own one: run  sudo pacman -Syu  and answer Y to replacing it and y to removing the old part, then run the installer again."; }
      fi
      task "Checking where each package comes from" pkg_check
      pkg_load
      note "${#REPO_PKGS[@]} from the official repositories, ${#AUR_PKGS[@]} from the AUR"
      if ! live "Installing ${#REPO_PKGS[@]} packages: desktop, shell, tools and fonts" \
           sudo pacman -S --needed --noconfirm "${REPO_PKGS[@]}"; then
        # one package (a conflict, a typo upstream) must not stop all the others
        warn "Installing them together failed, trying one by one"
        local p failed=()
        for p in "${REPO_PKGS[@]}"; do
          pacman -Qi "$p" >/dev/null 2>&1 && continue
          task "  $p" sudo pacman -S --needed --noconfirm "$p" || failed+=("$p")
        done
        [ "${#failed[@]}" -gt 0 ] && warn "Could not install: ${failed[*]} (see $LOG)"
      fi
      if [ "${#AUR_PKGS[@]}" -gt 0 ]; then
        local helper; helper="$(aur_helper)"
        # yay is optional and nothing asks about it: paru or yay are used when you have one; otherwise yay is
        # built only when the shell itself needs an AUR package (the cursor and the fonts have other ways in),
        # or when you ask for it (--aur). --no-aur: never.
        if [ -z "$helper" ]; then
          local p need=()
          for p in "${AUR_PKGS[@]}"; do
            case " ${AUR_NEEDED[*]} " in *" $p "*) need+=("$p") ;; esac
          done
          if [ "$AUR_ARG" = yes ] || [ -n "$HELPER_ARG" ] || { [ "$AUR_ARG" != no ] && [ "${#need[@]}" -gt 0 ]; }; then
            local want="${HELPER_ARG:-yay}"
            [ "${#need[@]}" -gt 0 ] && note "The shell needs these from the AUR: ${need[*]}, so $want is set up for them"
            info "Building $want (AUR helper). Its output is shown below."
            if "install_$want"; then ok "$want is installed"; helper=$want; else fail "$want could not be built"; fi
          else
            note "No AUR helper: skipping ${AUR_PKGS[*]} (not needed; ./install.sh --aur gets them)"
            AUR_PKGS=()
          fi
        fi
        if [ -n "$helper" ]; then
          local extra=(--needed --noconfirm --sudoloop)
          [ "$helper" = paru ] && extra+=(--skipreview)
          info "Installing ${#AUR_PKGS[@]} AUR packages with $helper: ${AUR_PKGS[*]}"
          note "AUR packages are built on your computer; their output is shown so nothing waits invisibly."
          if "$helper" -S "${extra[@]}" "${AUR_PKGS[@]}"; then ok "AUR packages installed"
          else warn "Some AUR packages failed. Try later: $helper -S ${AUR_PKGS[*]}"; fi
        elif [ "${#AUR_PKGS[@]}" -gt 0 ]; then
          warn "Skipped AUR packages. Install them later: ${AUR_PKGS[*]}"
        fi
      fi
      # power modes in the notification center (not when TLP or auto-cpufreq already manage power)
      # without systemd: service scripts, D-Bus, elogind, NetworkManager, the login sessions (first: the two below need them)
      nosystemd_setup
      if pacman -Qi power-profiles-daemon >/dev/null 2>&1 && ! pacman -Qi tlp >/dev/null 2>&1 && ! pacman -Qi auto-cpufreq >/dev/null 2>&1; then
        svc_on "Turning on power modes (power-profiles-daemon)" power-profiles-daemon power-profiles-daemon
      fi
      if pacman -Qi bluez >/dev/null 2>&1; then
        svc_on "Turning on the Bluetooth service" bluetooth "bluetoothd|bluetooth"
      fi
      ;;
    fedora)
      if [ "$FEDORA_ATOMIC" = 1 ]; then
        warn "$DISTRO_NAME is an atomic (image based) Fedora: packages are layered with rpm-ostree."
        note "Run these, reboot, then ./install.sh again:"
        local c; for c in "${FEDORA_COPRS[@]}"; do note "  sudo wget -P /etc/yum.repos.d/ https://copr.fedorainfracloud.org/coprs/$c/repo/fedora-\$(rpm -E %fedora)/${c%%/*}-${c##*/}-fedora-\$(rpm -E %fedora).repo"; done
        local first=() p; for p in "${FEDORA_PKGS[@]}"; do first+=("${p%%|*}"); done
        note "  rpm-ostree install ${first[*]}"
        return 0
      fi
      sudo_keepalive || return 0
      if [ "$DRY_RUN" = 1 ]; then
        info "would enable COPR ${FEDORA_COPRS[*]} and install ${#FEDORA_PKGS[@]} packages: ${FEDORA_PKGS[*]//|/ or }"; return 0
      fi
      task "COPR support for dnf" sudo dnf install -y 'dnf-command(copr)'
      local c
      for c in "${FEDORA_COPRS[@]}"; do task "Enabling COPR $c" fedora_copr "$c"; done
      task "Checking which packages your Fedora has" fedora_check
      local have=() absent=() p n
      for p in "${FEDORA_PKGS[@]}"; do
        n="$(fedora_pick "$p")"
        if [ -n "$n" ]; then have+=("$n"); else absent+=("${p//|/ or }"); fi
      done
      # repoquery did not work at all: just try everything (first names)
      if [ "${#have[@]}" = 0 ]; then have=(); for p in "${FEDORA_PKGS[@]}"; do have+=("${p%%|*}"); done; absent=(); fi
      note "${#have[@]} packages to install${absent[0]:+, not in your repositories: ${absent[*]}}"
      if ! live "Installing ${#have[@]} packages: desktop, shell, tools and fonts" sudo dnf install -y --skip-unavailable "${have[@]}"; then
        warn "Installing them together failed, trying one by one"
        local failed=()
        for p in "${have[@]}"; do
          rpm -q "$p" >/dev/null 2>&1 && continue
          task "  $p" sudo dnf install -y "$p" || failed+=("$p")
        done
        [ "${#failed[@]}" -gt 0 ] && warn "Could not install: ${failed[*]} (see $LOG)"
      fi
      if ! command -v matugen >/dev/null 2>&1; then
        if task "matugen (theme colors) from its GitHub releases" matugen_download; then ok "matugen is in ~/.local/bin"
        else warn "matugen could not be installed: colors from the wallpaper will not change (cargo install matugen works too)"; fi
      fi
      # power modes, unless TLP or auto-cpufreq already manage power
      if rpm -q power-profiles-daemon >/dev/null 2>&1 && ! rpm -q tlp >/dev/null 2>&1 && ! rpm -q auto-cpufreq >/dev/null 2>&1; then
        task "Turning on power modes (power-profiles-daemon)" sudo systemctl enable --now power-profiles-daemon.service
      fi
      rpm -q bluez >/dev/null 2>&1 && task "Turning on the Bluetooth service" sudo systemctl enable --now bluetooth.service
      ;;
    gentoo)
      # V6.70: Portage, in its own file (it also runs alone: bash install/gentoo.sh)
      # shellcheck source=install/gentoo.sh
      GENTOO_SOURCED=1 . "$ROOT/install/gentoo.sh"
      gentoo_packages
      ;;
    debian|suse)
      # V9.7.1: apt and zypper, in their own file (install/native.sh, sourced where the window manager is settled)
      native_packages
      [ "${NATIVE_STOP:-0}" = 1 ] && exit 1
      ;;
    void)
      # V10: xbps, in its own file (install/void.sh, sourced where the window manager is settled)
      void_packages
      [ "${NATIVE_STOP:-0}" = 1 ] && exit 1
      ;;
    nixos)
      info "NixOS installs packages from your system configuration, not from this script."
      note "Add this line to /etc/nixos/configuration.nix:"
      printf '\n        %simports = [ %s/nix/module.nix ];%s\n\n' "$CW" "$ROOT" "$C0"
      note "or with flakes:  inputs.darkshadows-shell.url = \"github:shadowww-dev/DarkShadowShell\";"
      note "then run:  sudo nixos-rebuild switch"
      ;;
    *)
      warn "$DISTRO_NAME: this script cannot install the packages here (it can on Arch, Artix, CachyOS, Fedora, Debian, Ubuntu, openSUSE, Void, Gentoo, and NixOS with the module)."
      note "The shell needs Hyprland $HYPR_MIN_MAJOR.$HYPR_MIN_MINOR+ or niri 25.05+ (or MangoWM, sway 1.10+, DriftWM), and Quickshell 0.3+ built with Qt 6."
      case " $DISTRO_ID $DISTRO_LIKE " in
        *" chimera "*)
          note "Chimera has Quickshell, niri, awww, kitty and cava (apk add), and no matugen, Hyprland, hypridle or fish. Its commands are"
          note "FreeBSD's (sed, stat, date), and the shell's scripts are written for GNU's: they do not run there yet." ;;
        *" freebsd "*)
          note "FreeBSD has the window managers and Quickshell as ports, but the shell reads its battery, sound, network and"
          note "sessions the Linux way (/sys, logind, NetworkManager): it does not run there yet." ;;
      esac
      note "These programs have to be there; then run ./install.sh again (it copies the shell and says what is still missing):"
      note "${NEED_CMDS[*]}"
      ;;
  esac
}
# V10: mmsg is how the shell speaks with MangoWM. Fedora can have it in a package of its own
mango_talks() {
  has_mango || return 0
  [ "$FAMILY" = fedora ] && [ "$DRY_RUN" != 1 ] && [ "$FEDORA_ATOMIC" != 1 ] && command -v mango >/dev/null 2>&1 && ! command -v mmsg >/dev/null 2>&1 || return 0
  task "mmsg (the shell speaks with MangoWM through it)" sudo dnf install -y /usr/bin/mmsg ||
    warn "This MangoWM comes without mmsg, and the shell needs it to hear about workspaces and windows: take Hyprland, niri, sway or DriftWM for now"
}
# V10: DriftWM has no package on Fedora, Void and Gentoo: built from its pinned source (install/build.sh); on Arch only when the AUR did not give it
drift_from_source() {
  has_drift || return 0
  case "$FAMILY" in fedora|void|gentoo|arch) ;; *) return 0 ;; esac
  if [ "$DRY_RUN" = 1 ]; then info "would build DriftWM from its source (install/build.sh drift)"; return 0; fi
  # shellcheck source=install/build.sh
  . "$ROOT/install/build.sh"
  if command -v driftwm >/dev/null 2>&1; then { [ -e "$DRIFT_PREFIX/version" ] && ! drift_built; } || return 0; fi
  if [ "$FEDORA_ATOMIC" = 1 ]; then warn "DriftWM cannot be built into an atomic system: it is in the Terra repository (rpm-ostree install driftwm)"; return 0; fi
  note "DriftWM has no package here: it is built from its source (three to ten minutes)."
  case "$FAMILY" in
    fedora) live "Getting what the build needs" sudo dnf install -y "${BUILD_DRIFT_DNF[@]}" ;;
    void) live "Getting what the build needs" sudo xbps-install -y "${BUILD_DRIFT_XBPS[@]}" ;;
    arch) live "Getting what the build needs" sudo pacman -S --needed --noconfirm "${BUILD_DRIFT_PACMAN[@]}" ;;
  esac
  live "Building DriftWM $DRIFT_VER" build_drift || warn "DriftWM could not be built (see $LOG). Try again later:  bash install/build.sh drift"
}

open_folders() {
  # folders: our Files, unless you chose another file manager (every update used to put Nautilus back here)
  if command -v xdg-mime >/dev/null 2>&1; then
    local fm="" now; read -r fm 2>/dev/null <"$HOME/.config/rice/files"
    now="$(xdg-mime query default inode/directory 2>/dev/null)"
    case "$fm:$now" in
      darkshadow:darkshadow-files.desktop) ;;
      darkshadow:|darkshadow:org.gnome.Nautilus.desktop|:|:org.gnome.Nautilus.desktop)
        [ -f "$HOME/.local/share/applications/darkshadow-files.desktop" ] && xdg-mime default darkshadow-files.desktop inode/directory ;;
    esac
  fi
  return 0
}
set_look() {
  local theme=Bibata-Modern-Ice icons=Papirus-Dark gtk=adw-gtk3-dark f
  [ -d /usr/share/themes/adw-gtk3-dark ] || gtk=Adwaita-dark
  mkdir -p "$HOME/.icons/default" "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"
  bk_one "$HOME/.icons/default/index.theme"
  printf '[Icon Theme]\nName=Default\nInherits=%s\n' "$theme" >"$HOME/.icons/default/index.theme"
  for f in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
    [ -f "$f" ] && cp -n "$f" "$f.bak-darkshadows" 2>/dev/null
    bk_one "$f"
    printf '[Settings]\ngtk-application-prefer-dark-theme=1\ngtk-theme-name=%s\ngtk-icon-theme-name=%s\ngtk-cursor-theme-name=%s\ngtk-cursor-theme-size=24\ngtk-font-name=Inter 11\n' \
      "$gtk" "$icons" "$theme" >"$f"
  done
  if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme prefer-dark || true
    gsettings set org.gnome.desktop.interface gtk-theme "$gtk" || true
    gsettings set org.gnome.desktop.interface icon-theme "$icons" || true
    gsettings set org.gnome.desktop.interface cursor-theme "$theme" || true
    gsettings set org.gnome.desktop.interface cursor-size 24 || true
  fi
  # Bibata is not packaged everywhere (Fedora): download it for this user when it is missing
  if [ ! -d "/usr/share/icons/$theme" ] && [ ! -d "$HOME/.local/share/icons/$theme" ] && [ ! -d "$HOME/.icons/$theme" ]; then
    local arc; arc="$(mktemp "${TMPDIR:-/tmp}/rice-bibata.XXXXXX.tar.xz")"
    if fetch_verified "https://github.com/ful1e5/Bibata_Cursor/releases/download/$BIBATA_VERSION/$theme.tar.xz" \
       "$arc" "$theme.tar.xz" && extract_verified "$arc" "$HOME/.local/share/icons"; then :;
    else echo "could not download the $theme cursor"; fi
    rm -f "$arc"
  fi
  # a theme folder that has no cursors inside (a broken package) is no theme: rice-cursor gets a working one
  [ -f "$HOME/.config/rice/cursor.json" ] || { mkdir -p "$HOME/.config/rice"; echo '{"theme": "Bibata-Modern-Ice", "size": 24}' >"$HOME/.config/rice/cursor.json"; }
  [ -x "$ROOT/bin/rice-cursor" ] && T=120 t "$ROOT/bin/rice-cursor" restore
  return 0
}
put_wallpapers() {
  local dir f n=0
  dir="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")/Wallpapers"
  [ "$dir" = "/Wallpapers" ] && dir="$HOME/Pictures/Wallpapers"
  mkdir -p "$dir"
  # wallpapers we replaced: remove the old ones (only a file that is exactly the old picture, never yours)
  if [ -f "$ROOT/install/retired-wallpapers.txt" ]; then
    local sum name
    while read -r sum name; do
      case "$sum" in ''|'#'*) continue ;; esac
      [ -f "$dir/$name" ] && [ "$(md5sum "$dir/$name" | cut -d' ' -f1)" = "$sum" ] && rm -f "$dir/$name" && echo "removed the old wallpaper $name"
    done <"$ROOT/install/retired-wallpapers.txt"
  fi
  for f in "$ROOT"/wallpapers/*; do
    [ -f "$f" ] || continue
    [ -e "$dir/$(basename "$f")" ] || { cp "$f" "$dir/"; n=$((n + 1)); }
  done
  # first start (or the wallpaper you had is gone): one of ours, picked at random (V5.06)
  f="$(cat "$HOME/.cache/hyprquickpaper-current" 2>/dev/null)"
  if [ -z "$f" ] || [ ! -f "$f" ]; then
    mkdir -p "$HOME/.cache"
    local ours=() w
    for w in "$ROOT"/wallpapers/*; do [ -f "$dir/$(basename "$w")" ] && ours+=("$dir/$(basename "$w")"); done
    if [ "${#ours[@]}" -gt 0 ]; then f="${ours[RANDOM % ${#ours[@]}]}"
    else f="$(find "$dir" -maxdepth 1 -type f \( -name '*.jpg' -o -name '*.png' \) | sort | head -n1)"; fi
    [ -n "$f" ] && echo "$f" >"$HOME/.cache/hyprquickpaper-current"
  fi
  # in a running desktop with no wallpaper yet: put it on now, with its colors (at the next login rice-walls
  # start does the same)
  if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -x "$HOME/.local/bin/rice-walls" ]; then
    setsid -f "$HOME/.local/bin/rice-walls" start >/dev/null 2>&1 </dev/null
  fi
  echo "$n new wallpapers in $dir"
}
quiet_fish() {
  mkdir -p "$HOME/.config/fish/conf.d"
  printf '# DarkShadow'"'"'s Shell: no "Welcome to fish" message\nset -g fish_greeting\n' >"$HOME/.config/fish/conf.d/darkshadows.fish"
}
step_fonts() {
  task "Fonts: Google Sans Flex & Code, Inter, Rubik, Nerd Font icons, clock fonts" timeout 400 "$ROOT/bin/rice-fonts"
  command -v fc-cache >/dev/null 2>&1 && task "Refreshing the font cache" timeout 120 fc-cache -f
  task "Google Sans Flex as the interface font" t "$ROOT/bin/font-set" migrate
  task "Dark theme for apps, Papirus icons, Bibata cursor" set_look
  # (not grep -q: it stops at the first line, fc-list then ends with an error, and pipefail made that "missing")
  if [ "$(fc-list 2>/dev/null | grep -ci "JetBrainsMono Nerd")" -gt 0 ]; then ok "JetBrains Mono Nerd Font (icons) is installed"
  else warn "JetBrains Mono Nerd Font is missing: icons will show as boxes"; fi
}

# ~/.config/hypr/user.lua: your own Hyprland settings, loaded last; no update ever writes over it
make_user_lua() {
  local f="$HOME/.config/hypr/user.lua"
  [ "$DRY_RUN" = 1 ] || [ -e "$f" ] && return 0
  mkdir -p "$HOME/.config/hypr"
  cat >"$f" <<'LUA'
-- Your own Hyprland settings. DarkShadow's Shell never changes this file (updates leave it alone).
-- It is loaded last, so whatever you set here wins over the shell's config. Put your changes here instead of
-- hyprland.lua (an update brings a new hyprland.lua; your old one is in ~/.config/darkshadows-shell-backup-*).
-- Docs: https://wiki.hypr.land
--
-- Examples:
-- hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"))
-- hl.config({ input = { repeat_delay = 300, repeat_rate = 40 } })
-- hl.config({ general = { gaps_in = 4, gaps_out = 8 } })
-- hl.on("hyprland.start", function() hl.exec_cmd("discord") end)
LUA
}

# btop: the transparent theme is used unless you picked a theme of your own
set_btop() {
  [ "$DRY_RUN" = 1 ] && return 0
  command -v btop >/dev/null 2>&1 || return 0
  local f="$HOME/.config/btop/btop.conf" th cur
  th=darkshadow; [ -f "$HOME/.config/btop/themes/matugen.theme" ] && th=matugen
  mkdir -p "$HOME/.config/btop"
  [ -f "$f" ] || printf 'color_theme = "Default"\ntheme_background = True\n' >"$f"
  cur="$(sed -n 's/^color_theme *= *"\(.*\)".*/\1/p' "$f" | head -1)"
  case "$cur" in
    ""|Default|TTY|darkshadow|matugen)
      bk_one "$f"
      grep -q '^color_theme' "$f" && sed -i "s|^color_theme *=.*|color_theme = \"$th\"|" "$f" || echo "color_theme = \"$th\"" >>"$f"
      grep -q '^theme_background' "$f" && sed -i 's|^theme_background *=.*|theme_background = False|' "$f" || echo "theme_background = False" >>"$f" ;;
  esac
}

step_configs() {
  local d n
  n="$(config_dirs | wc -l)"
  if [ "$n" = 0 ]; then warn "This copy has no config files (config/ is empty)"; return 0; fi
  # the keyboard layout you use now is kept (an update used to put it back to US)
  has_hypr && task "Keeping your keyboard layout" python3 "$ROOT/bin/hypr-set" kbd-remember
  for d in $(config_dirs); do
    if skip_conf "$d"; then note "$(pretty_dir "$d"): left out"; continue; fi
    # Runtime settings are seeded separately, never pruned by copy_tree.
    # These two are not installed by the shell: their look only comes when you have them
    case "$d" in rice) continue ;; btop|swaync) command -v "$d" >/dev/null 2>&1 || continue ;; esac
    task "$(pretty_dir "$d")  ->  ~/.config/$d" copy_tree "$ROOT/config/$d" "$HOME/.config/$d"
  done
  # your Settings for Hyprland (layout, gaps, keys ...) are written again over the file the update brought
  has_hypr && task "Your Hyprland settings" python3 "$ROOT/bin/hypr-set" regen
  has_hypr && make_user_lua
  has_hypr && task "Your window rules" t "$ROOT/bin/rice-rules" apply
  skip_conf btop || task "btop: transparent theme" set_btop
  task "Hyprland add-ons (keybinds, gaming mode)" copy_lua
  [ -d "$ROOT/wallpapers" ] && task "Wallpapers  ->  ~/Pictures/Wallpapers" put_wallpapers
  skip_conf fish || task "Fish: no welcome message" quiet_fish
  if [ -d "$ROOT/config/fish" ] && ! skip_conf fish && command -v fish >/dev/null 2>&1 && [ "$(basename "${SHELL:-}")" != fish ]; then
    if [ "$ASSUME_YES" != 1 ] && confirm "Make fish your default shell? (the configs are made for it)"; then
      # chsh asks for your password, so it runs in the open (not behind a spinner)
      if [ "$DRY_RUN" = 1 ] || chsh -s "$(command -v fish)"; then ok "Default shell is now fish (from your next login)"
      else warn "Could not change the shell. Run later: chsh -s $(command -v fish)"; fi
    fi
  fi
}
# V10: is this file one of the shell's own, from any version up to now? (install/lua.sums, written by tests/luasums.py)
# An update knew only the files it had noted down itself or could look up in git: with neither (you got the shell as a .tar.gz)
# an old rice-keymap.lua counted as yours and stayed for good, and no key of a newer version ever worked
own_lua() { # own_lua NAME SHA256
  [ -n "$2" ] && [ -f "$ROOT/install/lua.sums" ] && grep -Fxq -- "$2  $1" "$ROOT/install/lua.sums"
}
copy_lua() {
  local f d rel prior current shipped
  for f in "$ROOT"/lua/*.lua; do
    [ -f "$f" ] || continue
    rel=".config/hypr/${f##*/}"
    d="$HOME/$rel"
    if [ "$MODE" = update ] && { [ -e "$d" ] || [ -L "$d" ]; }; then
      [ -f "$d" ] && [ ! -L "$d" ] || continue
      current="$(sum_of <"$d")"
      prior="$(installed_sum "$rel")"
      if [ -z "$prior" ] && [ -n "$PREV_REV" ]; then
        prior="$(git -C "$ROOT" show "$PREV_REV:lua/${f##*/}" 2>/dev/null |
          sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" | sum_of)" || prior=""
      fi
      # Locally edited add-ons stay active. Untracked files only count as ours if
      # they already match the shipped file.
      shipped="$(sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" "$f" | sum_of)"
      if [ "$current" = "$shipped" ]; then
        [ "$prior" = "$current" ] || rec_sum "$d" || return 1
        continue
      fi
      if [ "$current" != "$prior" ] && ! own_lua "${f##*/}" "$current"; then
        # Your own keys are in keys.conf, not in rice-keymap.lua: the new one goes in, yours lies next to it
        if [ "${f##*/}" = rice-keymap.lua ]; then
          [ "$prior" = "$shipped" ] && continue
          set_aside "$d" || return 1
        else
          mkdir -p "$(dirname "$KEPTF")"; printf '%s\n' "$rel" >>"$KEPTF.lua"
          continue
        fi
      fi
    fi
    put "$f" "$d" && rec_sum "$d" || return 1
  done
  return 0
}

# ------------------------------------------------------------------ your saved settings
# settings/ holds what you chose in Settings on the computer that ran ./sync.sh:
# widgets, notifications, lock screen, rofi, fonts, cursor, effects.
# A file is put in place when you do not have it yet, or when you did not change it since the
# installer put it there last time. Files you changed on this computer are kept, unless you said
# "use the saved settings" (then yours are backed up first, like every other file).
SET_STATE="$HOME/.config/rice/.settings-applied"
TAKE_SETTINGS=0
settings_dst() {
  local rel="${1#"$ROOT/settings/"}"
  case "$rel" in
    rice/*) echo "$HOME/.config/rice/${rel#rice/}" ;;
  esac
}
settings_sum() { sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" "$1" | sha256sum | cut -c1-16; }
have_settings() { [ -n "$(find "$ROOT/settings" -type f ! -name '.gitkeep' 2>/dev/null | head -n1)" ]; }
# V9.8.0: default settings from config/rice/*.json (desktop, look, bar ...) are put in only where the file is not there
# yet: they are the starting point for a fresh install, never written over or removed on an update (your settings)
default_settings() {
  local src="$ROOT/config/rice" f rel dst
  [ -d "$src" ] || return 0
  mkdir -p "$HOME/.config/rice"
  while IFS= read -r -d '' f; do
    rel="${f#"$src"/}"; dst="$HOME/.config/rice/$rel"
    { [ -e "$dst" ] || [ -L "$dst" ]; } && continue
    mkdir -p "$(dirname "$dst")"
    if grep -qI . "$f" 2>/dev/null; then
      sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" "$f" >"$dst"
    else
      cp -f "$f" "$dst"
    fi
  done < <(find "$src" -type f -name '*.json' ! -name '.gitkeep' -print0 2>/dev/null)
}
apply_settings() { # apply_settings RES: puts the saved settings in place, writes what it did to RES
  local res="$1" f rel dst new have last key
  : >"$res"
  mkdir -p "$SET_STATE"
  while IFS= read -r -d '' f; do
    rel="${f#"$ROOT/settings/"}"; dst="$(settings_dst "$f")"
    [ -n "$dst" ] || continue
    key="$SET_STATE/${rel//\//_}"
    new="$(settings_sum "$f")"
    last="$(cat "$key" 2>/dev/null || true)"
    if [ -f "$dst" ]; then
      have="$(sha256sum <"$dst" | cut -c1-16)"
      if [ "$have" = "$new" ]; then echo "$new" >"$key"; continue; fi
      if [ "$have" != "$last" ] && [ "$TAKE_SETTINGS" != 1 ]; then echo "kept $rel" >>"$res"; continue; fi
    fi
    put "$f" "$dst"
    echo "$new" >"$key"
    echo "set $rel" >>"$res"
  done < <(find "$ROOT/settings" -type f ! -name '.gitkeep' -print0 2>/dev/null)
  # the widget editor never comes back open
  [ -f "$HOME/.config/rice/desktop.json" ] && python3 - "$HOME/.config/rice/desktop.json" <<'PY' 2>/dev/null
import json, sys
p = sys.argv[1]
c = json.load(open(p))
if c.get("editing"):
    c["editing"] = False
    json.dump(c, open(p, "w"))
PY
  return 0
}
step_settings() {
  local sf; sf="$(mktemp)"
  task "Your saved settings: bar, widgets, lock screen..." apply_settings "$sf"
  local n_set n_kept
  n_set="$(grep -c '^set ' "$sf" 2>/dev/null || true)"; n_kept="$(grep -c '^kept ' "$sf" 2>/dev/null || true)"
  [ "${n_set:-0}" -gt 0 ] && note "$n_set settings files updated"
  if [ "${n_kept:-0}" -gt 0 ]; then
    note "Kept your own (changed on this computer): $(sed -n 's/^kept //p' "$sf" | xargs -n1 basename | tr '\n' ' ')"
    note "To take the saved ones too:  ./install.sh --update --use-saved-settings"
  fi
  if [ "${n_set:-0}" -gt 0 ] && [ "$DRY_RUN" != 1 ]; then
    [ -x "$BIN/rice-cursor" ] && task "Cursor" t "$BIN/rice-cursor" restore
  fi
  rm -f "$sf"
}

retire_canvas() {
  local hook="$HOME/.config/hypr/rice-canvas.lua" rice="$HOME/.config/rice"
  # Remember activation before the old helper removes its hook or clears its state.
  if [ -f "$hook" ] || { [ -x "$BIN/rice-infinite" ] && grep -qx 'on=1' "$rice/infinite.state" 2>/dev/null; }; then
    mkdir -p "$rice" && touch "$rice/infinite-migrate" || return 1
  fi
  if [ "$IN_HYPR" = 1 ] && [ -x "$BIN/rice-infinite" ]; then T=6 t "$BIN/rice-infinite" off || return 1; fi
  if [ -x "$BIN/rice-canvasd" ]; then
    pkill -u "$(id -u)" -f "[.]local/bin/rice-canvasd" 2>/dev/null || true
  fi
  if [ -f "$hook" ]; then
    bk_one "$hook"
    if [ -x "$BIN/rice-canvas" ]; then T=15 t "$BIN/rice-canvas" off || return 1; fi
    rm -f -- "$hook" || return 1
  fi
}

# V8.00: turned off with their own old programs while those are still here
# an install, or an update from before V8.50: what those versions left behind is cleaned up. A newer one has nothing of it,
# and its files stay as they are
with_old_parts() { [ "$MODE" != update ] || ver_newer 8.50 "${HAVE_VERSION:-2.01}"; }
retire_first() {
  [ "$DRY_RUN" = 1 ] && return 0
  # the weekly virus scan
  if [ -x "$BIN/rice-security" ]; then
    systemctl --user disable --now rice-security-scan.timer
    rm -f "$HOME/.config/systemd/user/rice-security-scan.service" "$HOME/.config/systemd/user/rice-security-scan.timer"
    systemctl --user daemon-reload
  fi
  # Waybar, when it was the bar
  if [ -x "$BIN/waybar-set" ]; then pkill -f "\.local/bin/waybar-autohide"; pkill -f "\.local/bin/ws-watch"; grep -q '"enabled": *false' "$HOME/.config/rice/bar.json" 2>/dev/null && { pkill -x waybar; pkill -x .waybar-wrapped; }; fi
  return 0
}
# the modes (Work, Game, Movie, Night) of the first V10 copies: the one that is on ends (it gives back what it changed), then they go
retire_modes() {
  [ "$DRY_RUN" = 1 ] && return 0
  [ -e "$HOME/.config/rice/mode-now.json" ] && T=30 t "$BIN/rice-modes" off
  rm -f "$BIN/rice-modes" "$HOME/.config/quickshell/rice-desktop/Modes.qml" "$HOME/.config/quickshell/rice-desktop/ModeSvc.qml" "$HOME/.config/quickshell/rice-settings/ModesPage.qml" \
    "$HOME/.config/rice/modes.json" "$HOME/.config/rice/mode-now.json" "$HOME/.config/rice/mode-look.json" "$HOME/.cache/rice/modes-open"
  return 0
}
# the accent color of your wallpaper has a file of its own now (it was in Waybar's folder), and matugen writes there
accent_home() {
  [ "$DRY_RUN" = 1 ] && return 0
  local c="$HOME/.config/rice/colors.css" m="$HOME/.config/matugen/config.toml"
  mkdir -p "$HOME/.config/rice"
  if [ ! -s "$c" ]; then
    if grep -qs '@define-color accent' "$HOME/.config/waybar/colors.css"; then cp -L "$HOME/.config/waybar/colors.css" "$c"
    else cp "$ROOT/install/colors.css" "$c"; fi
  fi
  with_old_parts || return 0
  if [ -f "$m" ] && ! grep -q 'rice/colors.css' "$m"; then
    bk_one "$m"
    put "$ROOT/config/matugen/templates/colors.css" "$HOME/.config/matugen/templates/colors.css"
    python3 - "$m" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
s = re.sub(r"^\[templates\.(waybar|peaclock)\]\n(?:(?!\[).*\n?)*", "", s, flags=re.M)
s = s.rstrip("\n") + """

[templates.colors]
input_path = '~/.config/matugen/templates/colors.css'
output_path = '~/.config/rice/colors.css'
"""
open(p, "w").write(s)
PY
    rm -f "$HOME/.config/matugen/templates/waybar.css" "$HOME/.config/matugen/templates/peaclock"
  fi
  [ -f "$HOME/.config/swaync/style.css" ] && sed -i 's|\.config/waybar/colors\.css|.config/rice/colors.css|' "$HOME/.config/swaync/style.css"
  return 0
}

step_apps() {
  local d n
  with_old_parts && task "Turning off what is gone" retire_first
  # (a .tar.gz unpacked over an older copy leaves the files there that this version no longer has)
  if [ "$DRY_RUN" != 1 ] && [ ! -e "$ROOT/.git" ]; then
    rm -f "$ROOT/bin/rice-modes" "$ROOT/quickshell/rice-desktop/Modes.qml" "$ROOT/quickshell/rice-desktop/ModeSvc.qml" "$ROOT/quickshell/rice-settings/ModesPage.qml"
  fi
  [ -e "$BIN/rice-modes" ] && task "Taking out the modes (Work, Game, Movie, Night)" retire_modes
  task "The accent color of your wallpaper" accent_home
  n="$(find "$ROOT/bin" -maxdepth 1 -type f | wc -l)"
  task "Helper scripts ($n)  ->  ~/.local/bin" copy_bins
  [ -d "$ROOT/sounds" ] && task "Notification sounds  ->  ~/.local/share/rice/sounds" copy_tree "$ROOT/sounds" "$HOME/.local/share/rice/sounds"
  [ -f "$ROOT/assets/icon.png" ] && task "App icon  ->  ~/.local/share/rice/icon.png" put "$ROOT/assets/icon.png" "$HOME/.local/share/rice/icon.png"
  # the pinned hashes for downloads, for the scripts that fetch things after the install (rice-cursor)
  [ -f "$ROOT/install/checksums.txt" ] && task "Pinned download hashes  ->  ~/.local/share/rice/checksums.txt" put "$ROOT/install/checksums.txt" "$HOME/.local/share/rice/checksums.txt"
  # Install the session tray before stopping the running desktop for its QML update.
  [ -d "$ROOT/quickshell/rice-tray" ] && task "Session tray watcher" copy_tree "$ROOT/quickshell/rice-tray" "$HOME/.config/quickshell/rice-tray"
  for d in "$ROOT"/quickshell/*/; do
    [ -d "$d" ] || continue
    d="$(basename "$d")"
    case "$d" in
      rice-tray) continue ;;
      rice-settings) n="Settings app" ;; rice-desktop) n="Desktop widgets and dock" ;;
      rice-welcome) n="Welcome screen" ;; rice-rescue) n="The window that helps when the shell does not start" ;; hyprquickpaper) n="Wallpaper picker" ;; rice-lockscreen) n="Lock screen" ;;
      rice-apps) n="Files, Photos, Music and Videos (our apps)" ;; *) n="$d" ;;
    esac
    # the running shell reloads on its own at the first changed file, so it saw half of the new version ("Config
    # reload failed: Pill is not a type"): it stops for the moment its files are copied, then starts again
    local was_on=0
    if [ "$d" = rice-desktop ] && [ "$DRY_RUN" != 1 ] && [ -x "$BIN/rice-desktop" ] && "$BIN/rice-desktop" status >/dev/null 2>&1; then
      was_on=1
      T=10 t "$BIN/rice-desktop" tray
      T=10 t "$BIN/rice-desktop" stop
    fi
    # A CLI update can retire the old Settings process before swapping its QML.
    # The GUI updater keeps its progress window alive and reloads Settings after installation.
    if [ "$d" = rice-settings ] && [ "$MODE" = update ] && [ "$DRY_RUN" != 1 ] &&
      [ -z "${RICE_GUI:-}" ] && [ -x "$BIN/rice-settings" ]; then
      task "Reloading Settings for the update" t "$BIN/rice-settings" park
    fi
    task "$n  ->  ~/.config/quickshell/$d" copy_tree "$ROOT/quickshell/$d" "$HOME/.config/quickshell/$d"
    [ "$was_on" = 1 ] && T=10 t "$BIN/rice-desktop" restart
  done
  if with_old_parts && [ "$DRY_RUN" != 1 ]; then
    local old
    for old in Dashboard DashAbout DashControl DashGrid DashHome DashPerf DashTasks DashWalls DCard DRing DSlide WallPreview; do
      rm -f "$HOME/.config/quickshell/rice-desktop/$old.qml"
    done
    rm -f "$HOME/.config/quickshell/rice-settings/DashboardPage.qml" "$HOME/.config/quickshell/rice-settings/DashMini.qml"
  fi
  # V4.85: our own apps in the app menu (Files, Photos, Music, Videos), their icons in the wallpaper's colors
  [ "$DRY_RUN" = 1 ] || { [ -x "$BIN/rice-app" ] && task "Files, Photos, Music and Videos in the app menu" "$BIN/rice-app" install
    # our Files is the file manager (picked, or nothing picked yet): the old one leaves the app menu
    case "$(cat "$HOME/.config/rice/files" 2>/dev/null)" in ""|darkshadow) "$BIN/rice-app" hide-old on >/dev/null 2>&1 ;; esac
    task "Folders open in your file manager" open_folders; }
  # (Debian and Ubuntu: your .profile adds it at the next login, as soon as the folder is there)
  if ! printf '%s' ":$PATH:" | grep -q ":$HOME/.local/bin:" && ! { [ "$FAMILY" = debian ] && grep -qs "HOME/.local/bin" "$HOME/.profile"; }; then
    warn "\$HOME/.local/bin is not in your PATH. Add it in your shell config (fish: fish_add_path \$HOME/.local/bin)"
  fi
}
copy_bins() { local f; for f in "$ROOT"/bin/*; do [ -f "$f" ] && put "$f" "$BIN/$(basename "$f")"; done
  # V10: Settings in Rust (a test): one ready-made program for each kind of processor
  f="$ROOT/rust/bin/rice-settings-rs-$(uname -m)"; [ -f "$f" ] && put "$f" "$BIN/rice-settings-rs"; return 0; }

# NVIDIA: keep Hyprland cursor handling automatic on current drivers. Nothing else is set:
# V3.43 also set LIBVA_DRIVER_NAME=nvidia, __GLX_VENDOR_LIBRARY_NAME=nvidia and NVD_BACKEND=direct, and those broke
# video in Chromium, Brave and Discord (sound but a black picture, GIFs that never play), above all on laptops
# with Intel or AMD graphics next to the NVIDIA card. This file is written again on every update without them.
write_gpu() {
  local f="$HOME/.config/hypr/rice-gpu.lua" gpus nv=0 other=0
  if [ -f "$f" ] && ! grep -Eq 'written by DarkShadow.s Shell|LIBVA_DRIVER_NAME' "$f"; then
    return 0
  fi
  # the old file set the video variables: take them out of the session's services now (apps started by
  # Hyprland keep them until you log out once; the summary says so)
  if grep -qs 'LIBVA_DRIVER_NAME' "$f"; then
    systemctl --user unset-environment LIBVA_DRIVER_NAME __GLX_VENDOR_LIBRARY_NAME NVD_BACKEND 2>/dev/null || true
    mkdir -p "$HOME/.cache/rice"; : >"$HOME/.cache/rice/gpu-env-fixed"
  fi
  gpus="$(lspci 2>/dev/null | grep -iE 'vga|3d|display' || true)"
  if [ -e /proc/driver/nvidia/version ] || printf '%s\n' "$gpus" | grep -qi nvidia; then nv=1; fi
  if printf '%s\n' "$gpus" | grep -vi nvidia | grep -qiE 'intel|amd|ati |advanced micro|radeon'; then other=1; fi
  # which card drives the connected screens: a desktop PC with the screen on the NVIDIA card and the CPU's
  # graphics turned on as well needs the software cursor too (without it: no cursor at all)
  local c b drv nvscreen=0
  for c in /sys/class/drm/card[0-9]*-*; do
    [ "$(cat "$c/status" 2>/dev/null)" = connected ] || continue
    b="${c##*/}"
    drv="$(basename "$(readlink -f "/sys/class/drm/${b%%-*}/device/driver" 2>/dev/null)" 2>/dev/null)"
    case "$drv" in nvidia*) nvscreen=1 ;; esac
  done
  # Keep the software fallback on known legacy drivers. On current drivers, the compositor
  # can use a cursor plane and avoid redrawing the scene just to move the pointer.
  local driver_major
  driver_major="$(cut -d. -f1 /sys/module/nvidia/version 2>/dev/null || true)"
  if [ "$nv" = 1 ] && { [ "$other" = 0 ] || [ "$nvscreen" = 1 ]; }; then
    mkdir -p "$HOME/.config/hypr"
    local cursor_mode=0
    case "$driver_major" in
      ''|*[!0-9]*) cursor_mode=2 ;;
      *) [ "$driver_major" -lt 555 ] && cursor_mode=1 ;;
    esac
    cat >"$f" <<LUA
-- written by DarkShadow's Shell for NVIDIA graphics (install.sh)
hl.config({ cursor = { no_hardware_cursors = $cursor_mode } })
LUA
    echo "NVIDIA drives the screen: cursor mode $cursor_mode"
  elif [ "$nv" = 1 ]; then
    rm -f "$f"; echo "hybrid graphics (NVIDIA + Intel/AMD): nothing to change"
  else
    rm -f "$f"; echo "no NVIDIA card"
  fi
}
# power modes (Performance / Balanced / Power saver in the island, the control center and Home): power-profiles-daemon.
# Packages only come with a full install; this also runs on updates, so it is there for everyone. Not when TLP,
# auto-cpufreq or tuned (Fedora's tuned-ppd gives the same thing) already manage power.
# Fedora: a COPR that has no build for this (new) release yet: the one or two releases before it
fedora_copr() {
  local c="$1" n arch k
  sudo dnf copr enable -y "$c" && return 0
  n="$(rpm -E %fedora 2>/dev/null)"; arch="$(uname -m)"
  case "$n" in ''|*[!0-9]*) return 1 ;; esac
  for k in 1 2; do
    sudo dnf copr enable -y "$c" "fedora-$((n - k))-$arch" && { echo "COPR $c: using the build for Fedora $((n - k))"; return 0; }
  done
  return 1
}
ensure_power_modes() {
  [ "$DRY_RUN" = 1 ] && return 0
  local other=0
  for p in tlp auto-cpufreq; do command -v "$p" >/dev/null 2>&1 && other=1; done
  if [ "$other" = 1 ]; then echo "TLP or auto-cpufreq manage power: left alone"; return 0; fi
  if ! command -v powerprofilesctl >/dev/null 2>&1; then
    case "$FAMILY" in
      arch)   sudo -n true 2>/dev/null || { echo "power-profiles-daemon: needs sudo, skipped"; return 0; }
              sudo -n pacman -S --needed --noconfirm power-profiles-daemon || return 0 ;;
      fedora) sudo -n true 2>/dev/null || { echo "power-profiles-daemon: needs sudo, skipped"; return 0; }
              rpm -q tuned-ppd >/dev/null 2>&1 || sudo -n dnf install -y power-profiles-daemon || return 0 ;;
      gentoo) sudo -n true 2>/dev/null || { echo "power-profiles-daemon: needs sudo, skipped"; return 0; }
              sudo -n emerge --noreplace --quiet-build=y sys-power/power-profiles-daemon || return 0 ;;
      debian) sudo -n true 2>/dev/null || { echo "power-profiles-daemon: needs sudo, skipped"; return 0; }
              sudo -n env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends power-profiles-daemon || return 0 ;;
      suse)   sudo -n true 2>/dev/null || { echo "power-profiles-daemon: needs sudo, skipped"; return 0; }
              sudo -n zypper --non-interactive install --no-recommends power-profiles-daemon || return 0 ;;
      void)   sudo -n true 2>/dev/null || { echo "power-profiles-daemon: needs sudo, skipped"; return 0; }
              sudo -n xbps-install -y power-profiles-daemon || return 0 ;;
      *) echo "power-profiles-daemon: install it with your package manager"; return 0 ;;
    esac
  fi
  if [ "$INIT_SYS" = systemd ]; then
    if systemctl list-unit-files power-profiles-daemon.service >/dev/null 2>&1 &&
       ! systemctl is-enabled power-profiles-daemon.service >/dev/null 2>&1; then
      sudo -n systemctl enable --now power-profiles-daemon.service || true
    fi
  elif sudo -n true 2>/dev/null; then
    # Artix: the service script for this init, then on with it
    [ "$DISTRO_ID" = artix ] && ! pacman -Qi "power-profiles-daemon-$INIT_SYS" >/dev/null 2>&1 &&
      sudo -n pacman -S --needed --noconfirm "power-profiles-daemon-$INIT_SYS" >/dev/null 2>&1
    sudo -n "$ROOT/bin/rice-sys" service-enable power-profiles-daemon >/dev/null 2>&1 || true
  fi
  echo "power modes: on"
}
wire_hypr() {
  local lua="$HOME/.config/hypr/hyprland.lua" m
  [ -f "$lua" ] || return 0
  bk_one "$lua"
  # settings this Hyprland does not know are skipped instead of stopping the whole config
  if [ -f "$HOME/.config/hypr/rice-guard.lua" ] && ! grep -q 'rice-guard' "$lua"; then
    printf '%s\n%s\n\n' "-- DarkShadow's Shell: settings this Hyprland does not know are skipped instead of stopping the config" 'pcall(require, "rice-guard")' | cat - "$lua" >"$lua.rice-new" && mv -f "$lua.rice-new" "$lua"
  fi
  if [ -f "$HOME/.config/hypr/rice-gpu.lua" ] && ! grep -q 'rice-gpu' "$lua"; then printf '\npcall(require, "rice-gpu")\n' >>"$lua"; fi
  # your own keys for the shell's actions (Settings > System > Keybinds): loaded after everything else
  if [ -f "$HOME/.config/hypr/rice-keymap.lua" ] && ! grep -q 'rice-keymap' "$lua"; then printf '\npcall(require, "rice-keymap")\n' >>"$lua"; fi
  for m in rice-settings rice-desktop rice-keys; do
    if [ -f "$HOME/.config/hypr/$m.lua" ] && ! grep -q "^[[:space:]]*require(\"$m\")" "$lua"; then
      printf '\nrequire("%s")\n' "$m" >>"$lua"
    fi
  done
  return 0
}
patch_colors() {
  local c="$HOME/.config/quickshell/hyprquickpaper/commands.sh"
  [ -f "$c" ] || { echo "no hyprquickpaper, skipped"; return 0; }
  python3 "$ROOT/install/patches/colors-commands.py" "$c"
}
fixup() { [ "$DRY_RUN" = 1 ] && return 0; RICE_BK="$BK" python3 "$ROOT/install/lib/fixup.py" "$(with_old_parts && echo all || echo "$MODE")" >"$1"; }
# extra cursor themes from GitHub into ~/.local/share/icons (skips the ones you have; offline is fine)
cursor_packs() { t "$BIN/rice-cursor" get all --missing >"$1" 2>&1; }
remember_repo() { mkdir -p "$HOME/.config/rice"; echo "$ROOT" >"$HOME/.config/rice/repo"; rm -f "$HOME/.config/rice/private-copy"; }
# --lang=CODE: the installer's own language choice becomes the shell's (settings-app.json, Settings > System > Languages)
remember_lang() {
  [ -n "${LANG_ARG:-}" ] || return 0
  case "$LANG_ARG" in [a-zA-Z]|[a-zA-Z][a-zA-Z]|[a-zA-Z][a-zA-Z]-[a-zA-Z][a-zA-Z]) ;; *) return 0 ;; esac
  mkdir -p "$HOME/.config/rice"
  python3 - "$HOME/.config/rice/settings-app.json" "$LANG_ARG" <<'PY' 2>/dev/null || true
import json, os, sys
p, code = sys.argv[1], sys.argv[2]
try:
    j = json.load(open(p))
except Exception:
    j = {}
if j.get("lang") != code:
    j["lang"] = code
    open(p + ".tmp", "w").write(json.dumps(j))
    os.replace(p + ".tmp", p)
PY
}
remember_version() {
  mkdir -p "$HOME/.config/rice"
  # the one before this, for "rice-update back" (V9.2.1)
  [ -z "$HAVE_VERSION" ] || [ "$HAVE_VERSION" = "$RICE_VERSION" ] || echo "$HAVE_VERSION" >"$HOME/.config/rice/version-before"
  echo "$RICE_VERSION" >"$HOME/.config/rice/version"
}
first_backup() { mkdir -p "$HOME/.config/rice" "$HOME/.cache/rice"; [ -f "$HOME/.config/rice/.first-backup" ] || echo "$BK" >"$HOME/.config/rice/.first-backup"; }

# old backups pile up with every update (a slow, big ~/.config): keep the first one and the newest two
prune_backups() {
  [ "$DRY_RUN" = 1 ] && return 0
  local first old d
  first="$(cat "$HOME/.config/rice/.first-backup" 2>/dev/null)"
  old="$(find "$HOME/.config" -maxdepth 1 -type d -name 'darkshadows-shell-backup-*' 2>/dev/null | sort | head -n -2)"
  [ -n "$old" ] || return 0
  while IFS= read -r d; do
    [ "$d" = "$first" ] && continue
    rm -rf "$d"
  done <<<"$old"
  return 0
}
retire_scene() {
  [ "$DRY_RUN" = 1 ] && return 0
  local x
  # moving wallpapers: the still picture of the one that was on stays as your wallpaper
  pkill -f "quickshell/rice-scene" 2>/dev/null
  x="$(cat "$HOME/.cache/hyprquickpaper-current" 2>/dev/null)"
  case "$x" in
    "$HOME/.config/quickshell/rice-scene/"*)
      if [ -f "$x" ]; then
        mkdir -p "$HOME/Pictures/Wallpapers" && cp "$x" "$HOME/Pictures/Wallpapers/scene-${x##*/}" &&
          T=60 t "$BIN/rice-walls" set "$HOME/Pictures/Wallpapers/scene-${x##*/}"
      fi ;;
  esac
  return 0
}
# REIMAGINED (V8.00): what is gone goes from your computer too. Your own data stays (to-do list, notes, profiles).
reimagined_cleanup() {
  local x
  [ -x "$BIN/desktop-set" ] && t "$BIN/desktop-set" migrate
  # settings nobody could reach any more: the equalizer off, Light mode off (rice-effects apply does the rest)
  [ -x "$BIN/rice-eq" ] && grep -qvx off "$HOME/.config/rice/eq" 2>/dev/null && t "$BIN/rice-eq" off
  grep -q '"profile": "light"' "$HOME/.config/rice/performance.json" 2>/dev/null && t "$BIN/rice-performance" set balanced
  pkill -f "\.local/bin/rice-screentime watch" 2>/dev/null
  # the cursor packs older versions downloaded by themselves (Rose Pine, Catppuccin, Phinger)
  [ -x "$BIN/rice-cursor" ] && t "$BIN/rice-cursor" drop-packs
  # the black hole logo in the terminal: the atom took its place
  [ -x "$BIN/rice-look" ] && grep -q '"logo": *"blackhole"' "$HOME/.config/rice/look.json" 2>/dev/null && t "$BIN/rice-look" fetch logo atom
  retire_scene
  rm -rf "$HOME/.config/quickshell/rice-scene"
  rm -f "$HOME/.config/rice/scene" "$HOME/.cache/rice/slideshow-last" "$HOME/.cache/rice/cava-small.conf" "$HOME/.cache/rice/cava-small.log"
  pkill -f "\.local/bin/rice-walls daemon" 2>/dev/null
  # the window borders may still have a song's colors
  [ -e "$HOME/.cache/rice/vibe-border" ] && [ -x "$BIN/border-sync" ] && t "$BIN/border-sync"
  rm -f "$HOME/.cache/rice/lite" "$HOME/.cache/rice/vibe-border" "$HOME/.cache/rice/vibe-try" "$HOME/.config/rice/vibe.json" \
    "$HOME/.cache/rice/update.json"
  # Desktop mode was in V10 for a day: who had it on gets the tiles and the window buttons back
  [ -x "$BIN/rice-deskmode" ] && T=30 t "$BIN/rice-deskmode" off >/dev/null 2>&1
  rm -f "$BIN/rice-deskmode" "$HOME/.cache/rice/deskmode.json" "$HOME/.cache/rice/.deskmode.lock" "$HOME/.config/quickshell/rice-desktop/DeskMode.qml" "$HOME/.config/quickshell/rice-desktop/DeskWindows.qml" \
    "$HOME/.config/quickshell/rice-settings/DeskModePage.qml"
  for x in rice-eq rice-screentime rice-account rice-profile rice-explore rice-vibe rice-todo rice-infinite rice-canvasd rice-security \
    waybar-set waybar-preset waybar-reload waybar-autohide ws-watch ws-state peaclock-live; do rm -f "$BIN/$x"; done
  # Remove the retired dashboard and Waybar settings.
  rm -f "$HOME/.config/hypr/rice-dashboard.lua" "$HOME/.config/rice/no-input-group" "$HOME/.config/rice/.settings-applied/waybar_ui.json" \
    "$HOME/.config/rice/dashboard.json" "$HOME/.config/rice/.dashboard.lock" "$HOME/.config/fish/conf.d/peaclock.fish" "$HOME/.cache/rice/dashboard-open" \
    "$HOME/.config/quickshell/rice-desktop/Infinite.qml" "$HOME/.config/quickshell/rice-desktop/WallLum.qml" "$HOME/.config/quickshell/rice-desktop/WallCanvas.qml"
  rm -rf "$HOME/.cache/rice/security"
  # the shell's Waybar folders (ui.json is ours) go into this run's backup, never away for good
  if [ -f "$HOME/.config/waybar/ui.json" ]; then
    for x in waybar waybar-presets; do
      [ -d "$HOME/.config/$x" ] && mkdir -p "$BK/.config" && rm -rf "$BK/.config/$x" && mv "$HOME/.config/$x" "$BK/.config/$x"
    done
  fi
  for x in Services Colors Components Account Presets Explore Vibe Profiles ScreenTime Equalizer BarStyles BarLayout Security Infinite System Idle; do
    rm -f "$HOME/.config/quickshell/rice-settings/${x}Page.qml"
  done
  for x in I18nData StarField PresetPreview PresetScene LiquidWave PassField WavyRing ShapeImage AutostartPage NcMini PanelMock PopupMock ZoneCard; do rm -f "$HOME/.config/quickshell/rice-settings/$x.qml"; done
  for x in WeatherWidget CalendarWidget UserCard NotesWidget NowRingWidget PlayPillWidget LyricsWidget GaugeWidget \
    ProgressWidget WeatherPillsWidget TodoWidget Vibe VibeCover VibeEdge VibeWeather VibeLyrics VibeUser VizStrip \
    Garland Snow HugShape Strings LiquidRing ScreenFrame BlackHoleMark NotchShape MusicPop VolumeMenu BatteryMenu WifiMenu BluetoothMenu PowerMenu BarFar RustSide FrontFar FrontSays rust-panels; do
    rm -f "$HOME/.config/quickshell/rice-desktop/$x.qml"
  done
  # V9.4.0: the glowing strings of the visualizer and the Focus module of the bar with its program (the Focus widget stays)
  rm -f "$HOME/.config/quickshell/rice-desktop/strings.frag" "$HOME/.config/quickshell/rice-desktop/strings.frag.qsb" "$HOME/.config/quickshell/rice-lockscreen/strings.frag.qsb" \
    "$HOME/.local/bin/rice-focus" "$HOME/.cache/rice/focus.json"
  # V9.6.1: the big panel with the day and the Shadow Monitor (the cards of the bar show both)
  rm -f "$HOME/.config/quickshell/rice-desktop/Hub.qml" "$HOME/.cache/rice/hub-open"
  rm -f "$HOME/.config/quickshell/rice-desktop/HubControls.qml" "$HOME/.config/rice/quick-place" "$HOME/.config/quickshell/rice-settings/MoonLogo.qml" "$HOME/.config/quickshell/rice-welcome/MoonLogo.qml"
  for x in LockBeat CavaFeed CavaUser LiquidWave LiquidRing Strings; do rm -f "$HOME/.config/quickshell/rice-lockscreen/$x.qml"; done
  return 0
}
# V4.52 removed the hot corner panel: take its files out
remove_old_parts() {
  [ "$DRY_RUN" = 1 ] && return 0
  reimagined_cleanup
  # V4.92: the toolbox (SUPER + X) is gone: its program, its panels, its Settings page and its settings (the chat's
  # address and key in ai.json; tools.json belongs to the tools of V10 now, and an update must not touch it). The launcher's file search and currency rates moved to rice-find
  rm -f "$HOME/.config/rice/ai.json" \
    "$HOME/.config/quickshell/rice-settings/ToolboxPage.qml"
  local tq
  for tq in Tools ToolBtn ToolChat ToolConvert ToolField ToolNote ToolSystem ToolTasks ToolTimer; do
    rm -f "$HOME/.config/quickshell/rice-desktop/$tq.qml"
  done
  rm -f "$HOME/.config/hypr/rice-hotcorner.lua" "$HOME/.config/quickshell/rice-desktop/HotCorner.qml" "$HOME/.config/quickshell/rice-desktop/HotCornerPanel.qml" \
    "$HOME/.config/quickshell/rice-settings/HotCornersPage.qml" "$HOME/.config/quickshell/rice-settings/HotCornerPanel.qml"
  return 0
}
# the quiet version of those tasks, for updates
refresh_look() {
  [ -x "$BIN/desktop-set" ] && t "$BIN/desktop-set" state
  [ -x "$BIN/rice-cc" ] && t "$BIN/rice-cc" migrate
  t "$BIN/rice-notify" apply
  command -v hyprlock >/dev/null 2>&1 && t "$BIN/rice-lock" apply
  t "$BIN/rice-rofi" apply
  if with_old_parts; then
    [ -x "$BIN/rice-bar" ] && t "$BIN/rice-bar" migrate
    [ -x "$BIN/hypr-set" ] && t "$BIN/hypr-set" gaps-once
    t "$BIN/rice-hotcorner" apply
    remove_old_parts
  fi
  retire_scene
  [ -x "$BIN/desktop-set" ] && t "$BIN/desktop-set" dock-blur
  return 0
}
step_finish() {
  local T=25
  task "Remembering your backup folder" first_backup
  task "Removing old backups (keeps the first and the newest two)" prune_backups
  task "Remembering where this copy lives (for updates)" remember_repo
  task "Version V$RICE_LABEL" remember_version
  task "Shell language" remember_lang
  task "Default settings (kept if you have yours)" default_settings
  case "$FAMILY" in arch|fedora|gentoo|debian|suse|void) true ;; *) false ;; esac && task "Power modes (power-profiles-daemon)" ensure_power_modes
  task "Window manager: $(wm_name)" remember_wm
  task "Graphics card (NVIDIA cursor)" write_gpu
  with_old_parts && task "Loading the shell's modules in Hyprland" wire_hypr
  local fx; fx="$(mktemp)"
  task "Fitting the config to this computer" fixup "$fx"
  grep -v '^nothing to fix$' "$fx" 2>/dev/null | while IFS= read -r line; do note "$line"; done
  rm -f "$fx"
  [ "${WANT[4]:-0}" = 1 ] && have_settings && step_settings
  [ -x "$BIN/rice-region" ] && task "Session language" t "$BIN/rice-region" write-env
  if has_hypr; then
    bk_one "$HOME/.config/rice/hypr.json"
    task "Hyprland blur profile" python3 "$BIN/hypr-set" blur-profile
  fi
  if [ "$MODE" = update ]; then
    # V7.0: your Hyprland settings written again by this version (V6.x wrote touchpad tap-to-click with a name
    # Hyprland's Lua does not know: the setting did nothing and every reload showed an error)
    has_hypr && task "Your Hyprland settings" python3 "$BIN/hypr-set" regen
    # an update re-applies your settings quietly: one line instead of ten
    task "Refreshing your settings (bar, dock, blur, notifications, lock screen)" refresh_look
    [ -x "$BIN/rice-extras" ] && task "Password prompts in the shell style" t "$BIN/rice-extras" migrate-askpass
  else
    [ -x "$BIN/desktop-set" ] && task "Desktop widgets settings" t "$BIN/desktop-set" state
    [ -x "$BIN/rice-cc" ] && task "Notifications shown by the shell (Google-style pop-ups and control center)" t "$BIN/rice-cc" migrate
    task "Notifications style and blur" t "$BIN/rice-notify" apply
    command -v hyprlock >/dev/null 2>&1 && task "Lock screen and idle timers" t "$BIN/rice-lock" apply
    task "Launcher and bar blur" t "$BIN/rice-rofi" apply
    [ -x "$BIN/rice-bar" ] && task "The bar" t "$BIN/rice-bar" migrate
    [ -x "$BIN/hypr-set" ] && t "$BIN/hypr-set" gaps-once
    task "Remove the old hot corner rule" t "$BIN/rice-hotcorner" apply
    remove_old_parts
    [ -x "$BIN/desktop-set" ] && task "Dock and widget blur" t "$BIN/desktop-set" dock-blur
  fi
  task "Theme colors for the wallpaper picker" patch_colors
  # last: it must stay the last module Hyprland loads
  [ -x "$BIN/rice-effects" ] && task "Blur, transparency and gaming mode" t "$BIN/rice-effects" apply --no-reload
  [ -x "$BIN/rice-minimal" ] && task "Minimal mode" t "$BIN/rice-minimal" apply --no-reload
  [ -x "$BIN/rice-fonts" ] && T=400 task "Fonts: Google Sans Flex & Code, Material Symbols, Nerd Font icons (skips what you have)" t "$BIN/rice-fonts"
  if [ "$MODE" != update ] && [ -x "$BIN/font-set" ]; then
    task "Google Sans Flex as the interface font" t "$BIN/font-set" migrate
  fi
  [ -x "$BIN/rice-look" ] && task "Look & Feel: your shell, terminal and fastfetch" t "$BIN/rice-look" apply
  # niri: its config from your settings (after the cursor, blur and gaming mode above, which it reads)
  if grep -qs "generated by rice-niri" "$HOME/.config/niri/config.kdl" ||
     { has_niri && { [ "$MODE" != update ] || [ ! -e "$HOME/.config/niri/config.kdl" ]; }; }; then
    if command -v niri >/dev/null 2>&1 || [ "$DRY_RUN" = 1 ]; then
      task "niri: keys, borders, corners, animations and blur" t "$BIN/rice-niri" apply
    else
      task "niri config (written again for your niri when it first starts)" t "$BIN/rice-niri" apply
    fi
  fi
  # MangoWM: the same
  if grep -qs "generated by rice-mango" "$HOME/.config/mango/config.conf" ||
     { has_mango && { [ "$MODE" != update ] || [ ! -e "$HOME/.config/mango/config.conf" ]; }; }; then
    task "MangoWM: keys, borders, corners, animations and blur" t "$BIN/rice-mango" apply --force
  fi
  # sway and DriftWM (V10): the same
  if grep -qs "generated by rice-sway" "$HOME/.config/sway/config" || { has_sway && { [ "$MODE" != update ] || [ ! -e "$HOME/.config/sway/config" ]; }; }; then
    task "sway: keys, borders, gaps and colors" t "$BIN/rice-sway" apply --force
  fi
  if grep -qs "generated by rice-drift" "$HOME/.config/driftwm/config.toml" || { has_drift && { [ "$MODE" != update ] || [ ! -e "$HOME/.config/driftwm/config.toml" ]; }; }; then
    task "DriftWM: keys, places, borders and blur" t "$BIN/rice-drift" apply --force
  fi
  # the login screen (SDDM): it follows your wallpaper; a fresh install asks whether to use it
  if [ -x "$BIN/rice-sddm" ] && [ "$DRY_RUN" != 1 ]; then
    if [ -w /usr/share/sddm/themes/darkshadow-shell/user ]; then
      # V6.85 (from notwafel's #44): an update with a newer login screen puts it in. It lives in /usr/share, so
      # this needs the password: only in a terminal (an update from Settings leaves it to Settings' own card)
      if [ -t 0 ] && "$BIN/rice-sddm" state 2>/dev/null | grep -q '"outdated": true'; then
        info "The login screen has a new version: putting it in (it asks for your password)"
        "$BIN/rice-sddm" install >/dev/null || warn "The new login screen was not put in (Settings > Lock & login can do it)"
      fi
      task "Login screen (SDDM): your wallpaper and colors" t "$BIN/rice-sddm" sync
    elif [ "$MODE" != update ] && [ "$ASSUME_YES" != 1 ] && command -v sddm >/dev/null 2>&1 && [ ! -e /etc/NIXOS ] \
         && confirm "Use the shell's login screen for SDDM? (it asks for your password)"; then
      "$BIN/rice-sddm" install || warn "The login screen was not put in (Settings > Lock & login can do it later)"
    fi
  fi
  # the boot animation (Plymouth): only when you say yes, never by itself. It tells what it changes and leaves other systems alone
  if [ -x "$BIN/rice-boot" ] && [ "$DRY_RUN" != 1 ] && [ "$MODE" != update ] && [ "$ASSUME_YES" != 1 ] && [ -t 0 ] && [ ! -e /etc/NIXOS ] \
     && [ ! -e /var/lib/darkshadow-boot/state.json ] && ! "$BIN/rice-boot" plan 2>/dev/null | grep -q "nothing is changed"; then
    info "The boot animation: an atom while the computer starts (Plymouth). It would:"
    "$BIN/rice-boot" plan 2>/dev/null | sed 's/^/      /'
    if confirm_yes "Put it in? (it asks for your password)"; then
      "$BIN/rice-boot" on atom || warn "The boot animation was not put in, everything is as it was (Settings > Lock & login > Boot animation)"
    fi
  fi
  offer_depth
  if [ "$IN_HYPR" = 1 ] && [ "$DRY_RUN" != 1 ]; then
    task "Reloading Hyprland" t hyprctl reload
    task "Restarting the bar and the desktop widgets" restart_shell
  elif [ "$IN_NIRI$IN_MANGO$IN_SWAY$IN_DRIFT" != 0000 ] && [ "$DRY_RUN" != 1 ]; then
    # they load their new config by themselves
    task "Restarting the bar and the desktop widgets" restart_shell
  else
    note "Nothing was reloaded. From your next login on: $(wm_name), and everything that comes with it."
  fi
  if [ "$INIT_SYS" != systemd ] && { [ "$FAMILY" = arch ] || [ "$FAMILY" = gentoo ] || [ "$FAMILY" = void ]; }; then
    note "No systemd ($INIT_SYS): on the login screen pick the entry that ends in \"(DarkShadow)\" (it brings D-Bus)."
    note "From a text console:  rice-session Hyprland   (or niri --session, mango, sway, driftwm)"
  fi
}
# V8.10: the depth of the lock screen (rice-depth: two small models and onnxruntime, about 300 MB). Only when you say yes
# here (or in Settings); it downloads in the background, so the install does not wait for it
offer_depth() {
  [ "$DRY_RUN" = 1 ] || [ "$ASSUME_YES" = 1 ] || [ ! -t 0 ] || [ ! -x "$BIN/rice-depth" ] && return 0
  "$BIN/rice-depth" state 2>/dev/null | grep -q '"ready": true' && return 0
  [ -e "$HOME/.config/rice/no-depth" ] && return 0
  if confirm "Depth for the lock screen: the clock behind the person in your wallpaper? (300 MB, in the background)"; then
    mkdir -p "$HOME/.cache/rice"
    setsid -f "$BIN/rice-depth" setup >"$HOME/.cache/rice/depth-setup.log" 2>&1 9>&- </dev/null || true
    note "Depth is downloading. The lock screen has it once it is there (its log: ~/.cache/rice/depth-setup.log)."
  else
    mkdir -p "$HOME/.config/rice"; : > "$HOME/.config/rice/no-depth"
    note "No depth. You can get it any time: Settings > Lock & login."
  fi
  return 0
}
restart_shell() {
  [ -x "$BIN/rice-desktop" ] || return 0
  T=10 t "$BIN/rice-desktop" restart
  # V9.2.1: and it is really there. If not, rice-desktop repairs it by itself, or opens a window with the way back
  T=40 t "$BIN/rice-desktop" healthy
}

do_restore() {
  local last
  last="$(find "$HOME/.config" -maxdepth 1 -type d -name 'darkshadows-shell-backup-*' 2>/dev/null | sort | tail -n1 || true)"
  [ -n "$last" ] || { fail "No backup found."; exit 1; }
  title "Restore"
  kv "Backup" "$last"
  confirm "Put these files back over your current ones?" || { warn "Cancelled."; exit 0; }
  if [ "$DRY_RUN" != 1 ]; then
    # a restore overwrites what is here now: keep it, or the changes made since the backup are gone for good
    local f rel
    while IFS= read -r -d '' f; do
      rel="${f#"$last"/}"
      [ -e "$HOME/$rel" ] || [ -L "$HOME/$rel" ] || continue
      mkdir -p "$BK/$(dirname "$rel")"
      cp -aL "$HOME/$rel" "$BK/$rel" 2>/dev/null || warn "could not back up ~/$rel"
    done < <(find "$last" \( -type f -o -type l \) -print0)
    cp -a "$last"/. "$HOME"/
    info "Your current files are saved in ${BK/#$HOME/~}"
  fi
  ok "Restored. Files that did not exist before the install were left in place."
  exit 0
}

# ------------------------------------------------------------------ main
banner
title "Your system"
kv "You" "$USER  ($HOME)"
kv "System" "$DISTRO_NAME"
flavor_notes
if [ "$IN_HYPR" = 1 ]; then kv "Session" "Hyprland is running (changes apply right away)"
elif [ "$IN_NIRI" = 1 ]; then kv "Session" "niri is running (changes apply right away)"
elif [ "$IN_MANGO" = 1 ]; then kv "Session" "MangoWM is running (changes apply right away)"
elif [ "$IN_SWAY" = 1 ]; then kv "Session" "sway is running (changes apply right away)"
elif [ "$IN_DRIFT" = 1 ]; then kv "Session" "DriftWM is running (changes apply right away)"
else kv "Session" "none of the window managers runs here (changes apply at next login)"; fi
if [ "$FAMILY" = gentoo ]; then kv "Portage" "$(eselect profile show 2>/dev/null | tail -1 | tr -d ' ' || echo '?')"; fi
if [ "$FAMILY" = arch ]; then h="$(aur_helper)"; kv "AUR" "${h:-no yay or paru yet (one can be installed for you: --helper=yay or --helper=paru)}"; fi
[ "$DRY_RUN" = 1 ] && warn "Dry run: nothing will be changed."
if [ "$DOCTOR" = 1 ]; then
  title "Check"
  kv "Hyprland" "$(command -v Hyprland || echo not found)"; kv "niri" "$(command -v niri || echo not found)"; kv "MangoWM" "$(command -v mango || echo not found)"
  kv "sway" "$(command -v sway || echo not found)"; kv "DriftWM" "$(command -v driftwm || echo not found)"
  for h in paru yay; do kv "$h" "$(command -v $h || echo not installed)"; done
  [ -n "$HELPER_ARG" ] && kv "Chosen helper" "$HELPER_ARG"
  if [ -x "$ROOT/bin/rice-cursor" ]; then "$ROOT/bin/rice-cursor" doctor; elif command -v rice-cursor >/dev/null 2>&1; then rice-cursor doctor; fi
  exit 0
fi
[ "$MODE" = restore ] && do_restore

if [ "$MODE" = update ]; then
  title "Update"
  if [ "$PULLED" = 1 ]; then ok "Got the newest version"
  elif [ -d "$ROOT/.git" ] && command -v git >/dev/null 2>&1; then
    old="$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo ?)"
    export RICE_PREV_REV="${RICE_PREV_REV:-$(git -C "$ROOT" rev-parse HEAD 2>/dev/null)}"
    if [ "$DRY_RUN" = 1 ]; then info "would run: git pull"
    elif ! { u="$(git -C "$ROOT" remote get-url origin 2>/dev/null)"
             # the project's old name first (GitHub sends it on), then: only this project or a fork of it
             case "$u" in *shadowww-dev/shadows-shell*) git -C "$ROOT" remote set-url origin https://github.com/shadowww-dev/DarkShadowShell.git ;; esac
             update_remote_ok; }; then
      fail "The update remote is not this project: $(git -C "$ROOT" remote get-url origin 2>/dev/null). Not updating."
      exit 1
    elif ! update_precheck; then
      exit 1
    elif GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git -c credential.helper= -C "$ROOT" pull --ff-only >>"$LOG" 2>&1; then
      new="$(git -C "$ROOT" rev-parse --short HEAD)"
      if [ "$old" != "$new" ]; then
        # new files from GitHub, maybe a new installer too (asked about before the pull): start the new one
        exec "$ROOT/install.sh" --update --pulled "$@"
      fi
    else
      # the pull did not go (files changed in the repo, or its history went another way). It used to carry on with
      # the old files and say it was done, so the version never moved (Settings > Update Center looked like it
      # updated and nothing changed). Now: what you changed is kept (a stash and a branch), and the repo is set to
      # GitHub's newest version
      info "git pull did not go through; keeping your changes aside and taking GitHub's version"
      gq() { GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git -c credential.helper= -C "$ROOT" "$@" >>"$LOG" 2>&1; }
      up="$(git -C "$ROOT" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || echo origin/main)"
      if gq fetch origin; then
        prev="$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)"
        target="$(git -C "$ROOT" rev-parse "$up" 2>/dev/null || true)"
        # asked already before the pull, unless GitHub moved on since
        [ "$target" = "${GUARD_CHECKED:-}" ] || update_guard "$prev" "$target" || exit 1
        stamp="$(date +%Y%m%d-%H%M%S)"
        gq branch "rice-before-update-$stamp" HEAD || true
        # only reset when the stash really kept the changes (a failed stash + reset --hard would lose them)
        if gq stash push -u -m "rice: your changes before the update of $stamp" && gq reset --hard "$up"; then
          ok "Took the newest version (your old state: branch rice-before-update-$stamp, and git stash list)"
          exec "$ROOT/install.sh" --update --pulled "$@"
        fi
      fi
      if [ -n "${RICE_GUI:-}" ]; then
        fail "Could not get the newest version from GitHub (offline?). Nothing was changed."
        exit 1
      fi
      warn "Could not get the newest version from GitHub (offline, or your changes could not be set aside). Continuing with the files you have."
    fi
  else
    # a ZIP from a GitHub release: no .git, so nothing to pull; it reinstalled the same old version again and again
    warn "This folder is not a git copy (a ZIP download?), so it cannot get new versions. Run  rice-update  in a terminal: it turns it into one."
  fi
fi

# the version you have, as the repo had it (its tag, or the commit before the pull): your edits are told apart from it
if [ "$MODE" = update ] && [ -d "$ROOT/.git" ] && command -v git >/dev/null 2>&1; then
  PREV_REV="$(git -C "$ROOT" rev-parse -q --verify "v${HAVE_VERSION:-0}^{commit}" 2>/dev/null || git -C "$ROOT" rev-parse -q --verify "v${HAVE_LABEL:-0}^{commit}" 2>/dev/null || true)"
  [ -n "$PREV_REV" ] || PREV_REV="${RICE_PREV_REV:-}"
fi
rm -f "$KEPTF" "$KEPTF.removed" "$KEPTF.lua"

if [ "$MODE" = update ]; then
  if ver_newer "$RICE_VERSION" "${HAVE_VERSION:-2.01}"; then
    ok "Update V$RICE_LABEL  (you have V${HAVE_LABEL:-2.01})"
  else
    ok "You already have the newest version: V$RICE_LABEL"
  fi
fi

if [ "$MODE" = update ]; then
  WANT=(1 0 0 1 "$TAKE_SETTINGS_ARG")
  [ "$SKIP_PKGS" = 1 ] && WANT[0]=0
  # Gentoo: an update emerges only what is missing (nothing to compile when all is installed)
  case "$FAMILY" in arch|fedora|gentoo|debian|suse|void) ;; *) WANT[0]=0 ;; esac
  # Import snapshots only on install or when the user requests --use-saved-settings.
  MENU_CHOICE=99
else
if [ -n "$HAVE_VERSION" ]; then
  if ver_newer "$RICE_VERSION" "$HAVE_VERSION"; then UPD_HINT="V$HAVE_LABEL  ->  V$RICE_LABEL, keeps your configs"
  else UPD_HINT="you have V$HAVE_LABEL, gets the newest from GitHub"; fi
else UPD_HINT="get the newest version, keeps your configs"; fi
if [ "$REINSTALL" = 1 ]; then MENU_CHOICE=0; info "Reinstall: every file is written again, your own edits too (they go to the backup)"
else
menu_select "What would you like to do?" \
  "Install everything|recommended" \
  "Update|$UPD_HINT" \
  "Choose what to install|" \
  "Restore my previous files|from the last backup" \
  "Quit|"
fi
case "$MENU_CHOICE" in 1) exec "$ROOT/install.sh" --update "$@" ;; 3) do_restore ;; 4) exit 0 ;; esac
WANT=(1 1 1 1 1)
[ "$SKIP_PKGS" = 1 ] && WANT[0]=0
TAKE_SETTINGS=1     # a fresh install takes the saved settings (yours are backed up)
fi
[ "$TAKE_SETTINGS_ARG" = 1 ] && TAKE_SETTINGS=1
# Hyprland by default (what runs now, or what was set up before, is kept); --wm=niri or --wm=both for others
WM="${WM_ARG:-$(wm_guess)}"
[ -n "$WM_ADD" ] && WM="$(wm_set "$WM+$WM_ADD")"
if [ "$FAMILY" = debian ] || [ "$FAMILY" = suse ]; then
  # shellcheck source=install/native.sh
  NATIVE_SOURCED=1 . "$ROOT/install/native.sh"
  if [ "${WANT[0]}" = 1 ]; then native_ready || exit 1; fi
elif [ "$FAMILY" = void ]; then
  # shellcheck source=install/void.sh
  VOID_SOURCED=1 . "$ROOT/install/void.sh"
  if [ "${WANT[0]}" = 1 ]; then void_ready || exit 1; fi
fi
wm_packages
# the terminal and the browser picked in install/tui.py
if [ -n "${RICE_ADD_PKGS:-}" ]; then
  read -r -a add_pkgs <<<"$RICE_ADD_PKGS"
  ARCH_PKGS+=("${add_pkgs[@]}"); FEDORA_PKGS+=("${add_pkgs[@]}"); DEBIAN_PKGS+=("${add_pkgs[@]}"); SUSE_PKGS+=("${add_pkgs[@]}"); VOID_PKGS+=("${add_pkgs[@]}")
fi
# V6.83: the extras you left out: --skip= / --minimal now, or what you chose before (~/.config/rice/skip)
SKIP_FILE="$HOME/.config/rice/skip"
case "$SKIP_SET" in
  0) SKIP_NOW=""; [ -f "$SKIP_FILE" ] && SKIP_NOW="$(tr '\n' ' ' <"$SKIP_FILE")" ;;
  2) SKIP_NOW="" ;;
  *) SKIP_NOW=""
     for x in ${SKIP_ARG//,/ }; do
       if [ "$x" = all ]; then for e in "${EXTRAS[@]}"; do SKIP_NOW="$SKIP_NOW $(extra_field "$e" 0)"; done; continue; fi
       ok_x=0; for e in "${EXTRAS[@]}"; do [ "$(extra_field "$e" 0)" = "$x" ] && ok_x=1; done
       if [ "$ok_x" = 1 ]; then SKIP_NOW="$SKIP_NOW $x"; else warn "--skip: no extra called $x (see --help)"; fi
     done ;;
esac
if [ "$MENU_CHOICE" = 2 ]; then
  menu_multi "Choose what to install" \
    "Packages|$(wm_name), Quickshell and tools|${WANT[0]}" \
    "Fonts|Inter, Rubik, Nerd Font icons and clock fonts|1" \
    "Config files|Hyprland, bar, notifications, launcher|1" \
    "Apps and scripts|Settings app, widgets, dock|1" \
    "Your settings|bar, widgets, lock screen (settings/)|1"
  WANT=("${MENU_SEL[@]}")
  # V6.83: the extras, one by one (what you leave out stays out on updates too)
  if [ "${WANT[0]}" = 1 ] || [ "${WANT[2]}" = 1 ]; then
    ex_items=()
    for e in "${EXTRAS[@]}"; do
      en="$(extra_field "$e" 0)"; on=1
      for x in $SKIP_NOW; do [ "$x" = "$en" ] && on=0; done
      ex_items+=("$(extra_field "$e" 1)|$(extra_field "$e" 2)|$on")
    done
    menu_multi "Extras (the shell runs without them; space turns one off)" "${ex_items[@]}"
    SKIP_NOW=""; i=0
    for e in "${EXTRAS[@]}"; do [ "${MENU_SEL[i]}" = 1 ] || SKIP_NOW="$SKIP_NOW $(extra_field "$e" 0)"; i=$((i + 1)); done
    SKIP_SET=1
  fi
fi
# shellcheck disable=SC2086
drop_extras $SKIP_NOW
read -r -a skip_list <<<"$SKIP_NOW"
SKIP_NOW="${skip_list[*]}"
[ -n "$SKIP_NOW" ] && info "Left out: $SKIP_NOW  (bring them back: ./install.sh --all-extras)"
if [ "$SKIP_SET" != 0 ] && [ "$DRY_RUN" != 1 ]; then
  mkdir -p "$HOME/.config/rice"
  if [ -n "$SKIP_NOW" ]; then printf '%s\n' "${skip_list[@]}" >"$SKIP_FILE"; else rm -f "$SKIP_FILE"; fi
fi

if [ "$MODE" != update ]; then
title "Plan"
info "Window manager: $(wm_name)"
[ "${WANT[0]}" = 1 ] && info "Install packages for $DISTRO_NAME"
[ "${WANT[1]}" = 1 ] && info "Install fonts"
[ "${WANT[2]}" = 1 ] && info "Copy config files into ~/.config"
[ "${WANT[3]}" = 1 ] && info "Install the Settings app, widgets and helper scripts"
[ "${WANT[4]:-0}" = 1 ] && have_settings && info "Use your saved settings (bar, widgets, lock screen...)"
info "Finish setup (theme, lock screen, notifications)"
note "Files that get replaced are saved in ${BK/#$HOME/~}"
confirm "Start?" || { warn "Cancelled."; exit 0; }
fi

STEP_TOTAL=$(( WANT[0] + WANT[1] + WANT[2] + WANT[3] + 1 ))
n=0
if [ "${WANT[0]}" = 1 ]; then n=$((n + 1)); step "$n" "Packages" "Everything the desktop needs, from your package manager"; step_packages; mango_talks; drift_from_source; fi
if [ "${WANT[1]}" = 1 ]; then n=$((n + 1)); step "$n" "Fonts" "So text and icons look right"; step_fonts || warn "fonts skipped (run rice-fonts later)"; fi
if [ "${WANT[3]}" = 1 ] && { [ -f "$HOME/.config/hypr/rice-canvas.lua" ] || [ -x "$BIN/rice-infinite" ] || [ -x "$BIN/rice-canvasd" ]; }; then
  task "Retiring the old Infinite Desktop input reader" retire_canvas || exit 1
fi
if [ "${WANT[2]}" = 1 ]; then n=$((n + 1)); step "$n" "Config files" "Your old files are backed up first"; step_configs; fi
if [ "${WANT[3]}" = 1 ]; then n=$((n + 1)); step "$n" "Apps and scripts" "Settings app, desktop widgets and the commands behind them"; step_apps
  [ "${WANT[2]}" = 1 ] || task "Hyprland add-ons (keybinds)" copy_lua
fi
n=$((n + 1)); if [ "$MODE" = update ]; then step "$n" "Finishing" "Refreshing and cleaning up"; else step "$n" "Finishing" "Theme, lock screen and notifications"; fi; step_finish

# ------------------------------------------------------------------ summary
miss="$(missing_cmds)"
took=$((SECONDS - T_START)); took_s="$((took % 60))s"; [ "$took" -ge 60 ] && took_s="$((took / 60)) min $took_s"
if [ "$DRY_RUN" = 1 ]; then card "Dry run finished" "Nothing was changed."
elif [ "$MODE" = update ] && ver_newer "$RICE_VERSION" "${HAVE_VERSION:-2.01}"; then card "Updated to V$RICE_LABEL" "was V${HAVE_LABEL:-2.01}  ·  $took_s"
elif [ "$MODE" = update ]; then card "V$RICE_LABEL, refreshed" "this is the newest version  ·  $took_s"
else card "V$RICE_LABEL is installed" "in $took_s"; fi
if [ -n "$miss" ]; then warn "Still missing: $miss"; else ok "All needed programs are installed"; fi
# packages older versions brought: never taken away by itself, you may use them
old_there=()
for x in "${OLD_PKGS[@]}"; do
  case "$FAMILY" in
    arch) pacman -Qq "$x" >/dev/null 2>&1 && old_there+=("$x") ;;
    fedora) rpm -q "$x" >/dev/null 2>&1 && old_there+=("$x") ;;
    gentoo) compgen -G "/var/db/pkg/$x-[0-9]*" >/dev/null && old_there+=("$x") ;;
    suse) rpm -q "$x" >/dev/null 2>&1 && old_there+=("$x") ;;
    void) xbps-query "$x" >/dev/null 2>&1 && old_there+=("$x") ;;
    debian) dpkg-query -W -f '${Status}' "$x" 2>/dev/null | grep -q "ok installed" && old_there+=("$x") ;;
  esac
done
if [ "${#old_there[@]}" -gt 0 ] && [ "$DRY_RUN" != 1 ]; then
  info "The shell does not use these any more: ${old_there[*]}"
  case "$FAMILY" in
    arch) note "If you do not either:  sudo pacman -Rns ${old_there[*]}" ;;
    fedora) note "If you do not either:  sudo dnf remove ${old_there[*]}" ;;
    debian) note "If you do not either:  sudo apt remove ${old_there[*]}" ;;
    void) note "If you do not either:  sudo xbps-remove -R ${old_there[*]}" ;;
    suse) note "If you do not either:  sudo zypper remove ${old_there[*]}" ;;
    gentoo) note "If you do not either:  sudo emerge --ask --depclean ${old_there[*]}" ;;
  esac
fi
if [ -s "$KEPTF.removed" ] && [ "$DRY_RUN" != 1 ]; then
  note "Files of an older version that this one no longer ships were removed ($(wc -l <"$KEPTF.removed" | tr -d ' ')):"
  sed 's/^removed //' "$KEPTF.removed" | head -10 | sed 's/^/        /'
  [ "$(wc -l <"$KEPTF.removed")" -gt 10 ] && note "and more in the log"
fi
if [ -s "$KEPTF" ] && [ "$DRY_RUN" != 1 ]; then
  warn "You had changed these files, and this version changes them too. The new ones are in; yours are next to them (.rice-mine):"
  sed 's/^/        ~\//' "$KEPTF" | head -20
  note "To have your change again, copy it from FILE.rice-mine into FILE."
fi
if [ -s "$KEPTF.lua" ] && [ "$DRY_RUN" != 1 ]; then
  warn "You changed these files, so they stay as they are. What this version adds to them is missing until you take its own:"
  sort -u "$KEPTF.lua" | sed 's/^/        ~\//'
  note "To take the shell's own: move yours away (mv FILE FILE.mine) and run ./install.sh --update again."
fi
if [ -f "$HOME/.cache/rice/gpu-env-fixed" ] && [ "$DRY_RUN" != 1 ]; then
  warn "Log out and back in once: videos in Brave, Chrome and Discord (and GIFs) play again after that."
  note "An older version set NVIDIA video variables that broke them; they are gone now."
  command -v notify-send >/dev/null 2>&1 && notify-send -a "DarkShadowShell Reimagined" "Log out and back in once" "Videos and GIFs in Brave, Chrome and Discord play again after that."
  rm -f "$HOME/.cache/rice/gpu-env-fixed"
fi
old_hypr="$(hypr_too_old)"
if has_hypr && [ -n "$old_hypr" ] && [ "$DRY_RUN" != 1 ]; then
  warn "Hyprland $old_hypr is older than 0.55. The config is written in Lua and needs 0.55 or newer."
  case "$FAMILY" in
    arch)   note "Update it: sudo pacman -Syu hyprland (Manjaro: the new version can take a while to arrive)" ;;
    fedora) note "Update it: sudo dnf upgrade --refresh hyprland (the nett00n/hyprland COPR carries the newest)" ;;
    debian|suse) note "Your release has no newer one: niri or MangoWM run the shell too (./install.sh --add-wm=mango)" ;;
    void)   note "Update it: sudo xbps-install -Su hyprland (the community repository carries the newest)" ;;
    gentoo) note "Update it: sudo emaint sync -r hyproverlay && sudo emerge -1u gui-wm/hyprland (hyproverlay carries the newest)" ;;
  esac
fi
if [ "$IN_HYPR" = 1 ] && [ "$DRY_RUN" != 1 ]; then
  errs="$(t hyprctl configerrors 2>/dev/null | grep -v '^\s*$' | head -5 || true)"
  if [ -n "$errs" ]; then warn "Hyprland reports config errors:"; printf '%s\n' "$errs" | sed 's/^/        /'; fi
fi
if has_niri && [ "$IN_NIRI" = 1 ] && [ "$DRY_RUN" != 1 ]; then
  nerr="$(t niri validate 2>&1 | grep -iE 'error|fail' | head -3 || true)"
  if [ -n "$nerr" ]; then warn "niri reports config errors:"; printf '%s\n' "$nerr" | sed 's/^/        /'; fi
fi
if has_mango && [ "$IN_MANGO" = 1 ] && [ "$DRY_RUN" != 1 ] && ! t mango -c "$HOME/.config/mango/config.conf" -p >/dev/null 2>&1; then
  warn "MangoWM reports mistakes in its config:"; t mango -c "$HOME/.config/mango/config.conf" -p 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | head -4 | sed 's/^/        /'
fi
for w in sway drift; do
  if { [ "$w" = sway ] && has_sway && [ "$IN_SWAY" = 1 ]; } || { [ "$w" = drift ] && has_drift && [ "$IN_DRIFT" = 1 ]; }; then
    [ "$DRY_RUN" = 1 ] || t "$BIN/rice-$w" check >/dev/null 2>&1 || { warn "There are mistakes in the config of $w:"; t "$BIN/rice-$w" check 2>&1 | head -4 | sed 's/^/        /'; }
  fi
done
if [ "$MODE" != update ]; then
title "Next"
if [ "$IN_HYPR$IN_NIRI$IN_MANGO$IN_SWAY$IN_DRIFT" != 00000 ]; then info "Press SUPER + U to open Settings"
else
  case "$WM" in
    niri) info "Log out and pick niri on the login screen (or type niri-session on a TTY)" ;;
    mango) info "Log out and pick Mango on the login screen (or type mango on a TTY)" ;;
    sway) info "Log out and pick Sway on the login screen (or type sway on a TTY)" ;;
    drift) info "Log out and pick driftwm on the login screen (or type driftwm-session on a TTY)" ;;
    *+*|both) info "Log out and pick $(wm_name | sed 's/ and / or /') on the login screen$(has_mango && echo ' (MangoWM is called Mango there)')" ;;
    *)    info "Log out and pick Hyprland on the login screen (or type Hyprland on a TTY)" ;;
  esac
  info "Then press SUPER + U to open Settings"
fi
has_mango && info "MangoWM: SUPER + Tab shows every workspace, SUPER + K changes the layout, SUPER + / lists the keys"
has_sway && info "sway: SUPER + Tab shows every workspace, SUPER + / lists the keys. Blur and rounded corners need SwayFX (a sway with effects); the shell notices it by itself"
has_drift && info "DriftWM: SUPER + 1 to 9 fly to nine places of the canvas, SUPER + O shows every window, SUPER + / lists the keys"
has_niri && info "niri: SUPER + Tab or the top-left corner shows the overview, SUPER + Shift + / lists the keys"
if [ -d "$BK" ]; then
  info "Your old files are in ${BK/#$HOME/~} (every file this run replaced or changed)"
  info "Undo everything:  ./install.sh --restore"
else
  info "No file of yours was replaced or changed, so there was nothing to back up"
fi
fi
note "Full log: $LOG"
printf '\n'
if [ "${WANT[3]}" = 1 ] && [ "$DRY_RUN" != 1 ]; then
  if [ -f "$HOME/.config/rice/infinite-migrate" ]; then
    info "Infinite Desktop will turn back on when you start a new Hyprland session (0.56 or newer)."
  fi
  bash "$ROOT/install/lib/input-group.sh" "$FAMILY"
fi
# the welcome intro (once): night falls, the moon draws itself in, then Settings opens with a short tour.
# After a new install it plays at the next login (Hyprland starts it), so offer a reboot.
intro_pending=0
[ -x "$BIN/rice-welcome" ] && [ ! -f "$HOME/.config/rice/welcome-seen" ] && [ ! -f "$HOME/.config/rice/welcome-off" ] && intro_pending=1
if [ "$DRY_RUN" != 1 ]; then
  if [ "$MODE" = update ] && [ "$intro_pending" = 1 ]; then
    mkdir -p "$HOME/.config/rice"
    : >"$HOME/.config/rice/welcome-seen"
  elif [ "$MODE" != update ]; then
    [ "$intro_pending" = 1 ] && info "The welcome intro and a short tour of Settings start when you log in."
    if [ "$ASSUME_YES" != 1 ] && [ "$IS_TTY" = 1 ] && confirm_no "Reboot now?"; then
      info "Rebooting..."
      sleep 1
      reboot_now || warn "Could not reboot. Reboot yourself to finish (sudo reboot)."
    else
      note "Reboot (or log out and back in) when you are ready."
    fi
  fi
fi
