#!/usr/bin/env bash
# DarkShadowShell Reimagined, with one command:
#   curl -fsSL https://raw.githubusercontent.com/shadowww-dev/DarkShadowShell/main/install/get.sh | bash
# It only downloads the project (git clone, so updates work later) and opens its installer. Nothing else is changed
# before you say so there. Options go on to install.sh:   ... | bash -s -- --classic
# Where it goes: ~/.local/share/darkshadowshell, or RICE_DIR=/some/folder. A copy you have already is used again.
# shellcheck disable=SC2024  # /dev/tty is yours to read: sudo and the package manager get your keyboard
set -euo pipefail

main() {
  local url="${RICE_REPO:-https://github.com/shadowww-dev/DarkShadowShell.git}" branch="${RICE_BRANCH:-main}"
  local dir="${RICE_DIR:-}" b="" g="" r="" c old
  if [ -t 2 ]; then b=$'\e[1m'; g=$'\e[38;5;115m'; r=$'\e[0m'; fi
  say() { printf '  %s●%s %s\n' "$g" "$r" "$*" >&2; }
  die() { printf '\n  %s\n\n' "$*" >&2; exit 1; }

  [ "$(id -u)" != 0 ] || [ -n "${SHADOWS_ALLOW_ROOT:-}" ] || die "Run this as your normal user, not as root. It asks for your password when it needs it."
  [ "$(uname -s)" = Linux ] || die "This is a desktop for Linux."
  printf '\n  %sDarkShadowShell Reimagined%s\n\n' "$b" "$r" >&2

  if ! command -v git >/dev/null 2>&1; then
    say "git is needed to get it (your password, please)"
    if command -v pacman >/dev/null 2>&1; then { sudo pacman -S --needed --noconfirm git </dev/tty || sudo pacman -Syu --needed --noconfirm git </dev/tty; }
    elif command -v dnf >/dev/null 2>&1; then sudo dnf install -y git </dev/tty
    elif command -v apt-get >/dev/null 2>&1; then { sudo apt-get install -y git </dev/tty || { sudo apt-get update </dev/tty && sudo apt-get install -y git </dev/tty; }; }
    elif command -v zypper >/dev/null 2>&1; then sudo zypper --non-interactive install git </dev/tty
    elif command -v xbps-install >/dev/null 2>&1; then { sudo xbps-install -Sy git </dev/tty || { sudo xbps-install -Syu xbps </dev/tty && sudo xbps-install -Sy git </dev/tty; }; }
    elif command -v emerge >/dev/null 2>&1; then sudo emerge --noreplace dev-vcs/git </dev/tty
    else die "Install git first, then run this again."; fi
  fi

  # the copy the shell was installed from, when there is one
  if [ -z "$dir" ]; then
    old="$(cat "$HOME/.config/rice/repo" 2>/dev/null || true)"
    if [ -n "$old" ] && [ -d "$old/.git" ] && [ -f "$old/install.sh" ]; then dir="$old"; else dir="$HOME/.local/share/darkshadowshell"; fi
  fi
  if [ -d "$dir/.git" ]; then
    say "Getting the newest version into ${dir/#$HOME/\~}"
    # changes of your own in that folder: it stays as it is, the installer's Update keeps them aside and goes on
    GIT_TERMINAL_PROMPT=0 git -C "$dir" pull --ff-only --quiet || say "It could not be brought up to date by itself, so this copy is used as it is"
  elif [ -e "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null)" ]; then
    die "$dir is there already and is not a copy of the shell. Pick another folder: RICE_DIR=~/shell"
  else
    say "Downloading into ${dir/#$HOME/\~}"
    mkdir -p "$(dirname "$dir")"
    # only the newest state, and quick: the history is not needed (rice-update gets on with that)
    GIT_TERMINAL_PROMPT=0 git clone --quiet --depth 1 --branch "$branch" "$url" "$dir.new" || { rm -rf "$dir.new"; die "It could not be downloaded. Are you online?"; }
    rmdir "$dir" 2>/dev/null || true
    mv "$dir.new" "$dir"
  fi
  [ -f "$dir/install.sh" ] || die "The download is not complete. Remove $dir and run this again."
  c="$dir/install.sh"
  # curl | bash has the script on its input: the installer gets your keyboard back
  if [ -r /dev/tty ] && : 2>/dev/null </dev/tty; then exec bash "$c" "$@" </dev/tty; fi
  exec bash "$c" "$@"
}
# the whole file is read before anything runs: a download that breaks off in the middle does nothing
main "$@"
