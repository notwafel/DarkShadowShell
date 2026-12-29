#!/usr/bin/env bash
# Called at the end of an update, with a terminal or from the Update Center.
set -u

account="$(id -un)" || exit 0
groups="$(id -nG "$account" 2>/dev/null)" || exit 0
case " $groups " in *" input "*) ;; *) exit 0 ;; esac

message="Your account belongs to the input group. It allows programs running as you to read the keyboard and mouse directly. Infinite Desktop no longer needs it. Removal also deletes the group if the system and other accounts do not use it. Other tools that read input devices may lose access."
remove="Remove (recommended)"
keep="Keep"
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in
  pl*)
    message="Twoje konto należy do grupy input. Programy uruchamiane na Twoim koncie mogą bezpośrednio odczytywać klawiaturę i mysz. Infinite Desktop już jej nie potrzebuje. Usuniemy też samą grupę, jeśli nie używa jej system ani inne konta. Pozostałe narzędzia odczytujące urządzenia wejściowe mogą stracić dostęp."
    remove="Usuń (rekomendowane)"
    keep="Zostaw" ;;
esac
printf '%s\n' "$message"

if [ -t 0 ]; then
  printf '  1. %s\n  2. %s\n> ' "$remove" "$keep"
  IFS= read -r answer && [ "$answer" = 1 ] || exit 0
elif { [ -n "${WAYLAND_DISPLAY:-}" ] || [ -n "${DISPLAY:-}" ]; } && command -v zenity >/dev/null; then
  zenity --question --title="DarkShadowShell · input" --text="$message" \
    --ok-label="$remove" --cancel-label="$keep" --default-cancel || exit 0
elif { [ -n "${WAYLAND_DISPLAY:-}" ] || [ -n "${DISPLAY:-}" ]; } &&
     [ "${RICE_INPUT_GROUP_TERMINAL:-0}" = 0 ] && [ -x "$HOME/.local/bin/rice-term" ]; then
  RICE_INPUT_GROUP_TERMINAL=1 "$HOME/.local/bin/rice-term" bash "$0" "${1:-}" || true
  exit 0
else
  printf 'To review this choice, run in a terminal: bash %q\n' "$0"
  exit 0
fi

if [ "${1:-}" = nixos ] || [ -e /etc/NIXOS ]; then
  printf 'Remove "input" from users.users.%s.extraGroups and run sudo nixos-rebuild switch.\n' "$account"
  exit 0
fi
if [ "$(id -gn "$account" 2>/dev/null)" = input ]; then
  printf 'input is the primary group for %s. Assign a different primary group before removing it.\n' "$account"
  exit 0
fi

# Run fixed commands as root; the account is a positional argument.
# shellcheck disable=SC2016
change='
gpasswd -d "$1" input || exit 1
remaining=$(id -nG "$1") || exit 1
case " $remaining " in *" input "*) exit 1 ;; esac
entry=$(getent group input) || exit 0
IFS=: read -r _ _ gid members <<EOF
$entry
EOF
# The group can belong to the distribution even when its member list is empty.
accounts=$(getent passwd) || exit 0
if [ -n "$members" ] || ! grep -Fxq "$entry" /etc/group ||
   printf "%s\n" "$accounts" | awk -F: -v gid="$gid" '\''$4 == gid { found=1 } END { exit !found }'\'' ||
   grep -Eq '\''GROUP[[:space:]]*[:=]+[[:space:]]*"input"|^[[:space:]]*g[[:space:]]+input([[:space:]]|$)'\'' \
     /etc/udev/rules.d/*.rules /run/udev/rules.d/*.rules /usr/local/lib/udev/rules.d/*.rules \
     /usr/lib/udev/rules.d/*.rules /lib/udev/rules.d/*.rules /etc/sysusers.d/*.conf \
     /run/sysusers.d/*.conf /usr/local/lib/sysusers.d/*.conf /usr/lib/sysusers.d/*.conf 2>/dev/null ||
   [ -n "$(find /dev -gid "$gid" -print -quit 2>/dev/null)" ]; then
    echo "The input group is still in use or managed by the system."
elif ! groupdel input; then
    echo "Left the input group, but the group could not be deleted."
fi
'
if [ -t 0 ]; then
  admin=(sudo)
elif command -v sudo >/dev/null && sudo -n true 2>/dev/null; then
  admin=(sudo -n)
else
  if [ -x "$HOME/.local/bin/rice-sys" ]; then
    "$HOME/.local/bin/rice-sys" polkit </dev/null >/dev/null 2>&1 || true
  fi
  admin=(pkexec --disable-internal-agent)
fi
if "${admin[@]}" /bin/sh -c "$change" sh "$account"; then
  result="Your account left the input group. Log out and back in to drop the permissions of this session."
else
  result="The input group membership could not be removed."
fi
printf '%s\n' "$result"
if [ ! -t 0 ] && command -v notify-send >/dev/null; then
  notify-send -a DarkShadowShell "DarkShadowShell · input" "$result"
fi
exit 0
