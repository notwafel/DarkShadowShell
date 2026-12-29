# shellcheck shell=bash
# shellcheck disable=SC2034
# Small terminal UI: colors, banner, steps, spinner, arrow-key menus. No dependencies.

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C0=$'\e[0m'; CB=$'\e[1m'; CD=$'\e[2m'; CI=$'\e[3m'
  CR=$'\e[38;5;210m'; CG=$'\e[38;5;115m'; CY=$'\e[38;5;222m'; CBL=$'\e[38;5;116m'
  CW=$'\e[38;5;255m'; CG1=$'\e[38;5;252m'; CG2=$'\e[38;5;247m'; CG3=$'\e[38;5;241m'
  # the accent: a soft mint for lines and chips, and the warm color of the nucleus
  CA=$'\e[38;5;115m'; CN=$'\e[38;5;216m'; CHIP=$'\e[48;5;115m\e[38;5;234m'; ROW=$'\e[48;5;237m'
else
  C0=; CB=; CD=; CI=; CR=; CG=; CY=; CBL=; CW=; CG1=; CG2=; CG3=; CA=; CN=; CHIP=; ROW=
fi

IS_TTY=0; [ -t 0 ] && [ -t 1 ] && IS_TTY=1
hide_cursor() { [ "$IS_TTY" = 1 ] && printf '\e[?25l'; return 0; }
show_cursor() { [ "$IS_TTY" = 1 ] && printf '\e[?25h'; return 0; }
trap 'show_cursor' EXIT

# as wide as the terminal, within reason
W="$(tput cols 2>/dev/null || echo 80)"; case "$W" in ''|*[!0-9]*) W=80 ;; esac
[ "$W" -gt 92 ] && W=92; [ "$W" -lt 50 ] && W=50; W=$((W - 6))   # inner width of cards
rep() { local s; printf -v s '%*s' "$2" ''; printf '%s' "${s// /$1}"; }   # rep CHAR N

hr() { printf '  %s%s%s\n' "$CG3" "$(rep ─ $((W + 2)))" "$C0"; }

# the atom, next to what this is
# shellcheck disable=SC2016
ATOM=(
  '        $1⣀⣄⡀'
  '      $1⢀⡞⠁ $3⠿⣇'
  ' $1⣀⣀⣀⣀⣀⡼    ⠸⣄⣀⣀⣀⣀⡀'
  '$1⢸⠁   ⢈⡏⢓⣲⢴⣒⠋⣏    ⢹'
  '$1⠈⢧⡀ ⢀⣸⠖⠉$2⢀⣀$1⠈⠑⢾⣀  ⣠⠏'
  '  $1⢙⣶⡋⢸ $2⢰⣿⣿⣷ $1⢸⠈⣳⣞⠁'
  ' $1⡴⠋ ⠙⢺⣄ $2⠙⠛⠁$1⢀⣼⠚⠁⠈⠳⡄'
  '$1⢸⠁   ⠘⡆⣙⣲⢴⣚⡁⡞    ⢹'
  '$1⠈⠓$3⠿⠗$1⠒⠚⢯⠁   ⢩⠟⠒⠒⠒$3⠿⠏'
  '      $1⠘⣆  ⢀⡞'
  '       $1⠈⠓⠖⠋'
)
banner() {
  if [ "$IS_TTY" != 1 ]; then printf '\n  DarkShadowShell Reimagined  V%s\n\n' "${RICE_LABEL:-}"; return 0; fi
  local i l plain pad side
  side=("" "" "" "${CB}${CW}DarkShadowShell${C0}" "${CA}Reimagined${C0} ${CG3}V${RICE_LABEL:-}${C0}" ""
        "${CG2}Hyprland and niri, drawn with Quickshell${C0}" "" "" "" "" "" "")
  printf '\n'
  for i in "${!ATOM[@]}"; do
    l="${ATOM[i]}"; plain="${l//\$[123]/}"; pad=$((24 - ${#plain}))
    l="${l//\$1/$CA}"; l="${l//\$2/$CN}"; l="${l//\$3/$CW}"
    printf '   %s%s%*s%s\n' "$l" "$C0" "$pad" "" "${side[i]:-}"
  done
  printf '\n'
}
# card "Title" "what": the box at the end
card() {
  local top; top="$(rep ─ "$W")"
  printf '\n  %s╭%s╮%s\n' "$CA" "$top" "$C0"
  printf '  %s│%s  %s✔%s  %s%s%-*s%s%s│%s\n' "$CA" "$C0" "$CA" "$C0" "$CB" "$CW" "$((W - 5))" "DarkShadowShell Reimagined  $1" "$C0" "$CA" "$C0"
  # (printf pads bytes, not letters: the text here may have a "·")
  local pad=$((W - 5 - ${#2})); [ "$pad" -lt 0 ] && pad=0
  printf '  %s│%s     %s%s%*s%s%s│%s\n' "$CA" "$C0" "$CG2" "$2" "$pad" "" "$C0" "$CA" "$C0"
  printf '  %s╰%s╯%s\n\n' "$CA" "$top" "$C0"
}

info()  { printf '    %s•%s %s\n' "$CG2" "$C0" "$*"; }
ok()    { printf '    %s✔%s %s\n' "$CG" "$C0" "$*"; }
warn()  { printf '    %s!%s %s\n' "$CY" "$C0" "$*"; }
fail()  { printf '    %s✘%s %s\n' "$CR" "$C0" "$*" >&2; }
note()  { printf '      %s%s%s\n' "$CG3" "$*" "$C0"; }
title() { if [ "$IS_TTY" = 1 ]; then printf '\n  %s●%s %s%s%s\n' "$CA" "$C0" "$CB" "$*" "$C0"; else printf '\n  %s\n' "$*"; fi; }
kv()    { printf '    %s%-10s%s %s\n' "$CG2" "$1" "$C0" "$2"; }

# step N "Title" "what happens"
STEP_TOTAL=0
step() {
  if [ "$IS_TTY" != 1 ]; then
    printf '\n  [%s/%s] %s\n' "$1" "$STEP_TOTAL" "$2"; [ -n "${3:-}" ] && printf '        %s\n' "$3"; return 0
  fi
  # a chip with the number, the name, and how far the whole install is
  local bar=18 on; on=$((bar * ($1 - 1) / (STEP_TOTAL > 0 ? STEP_TOTAL : 1)))
  local gap=$((W - 9 - ${#2} - bar - 4)); [ "$gap" -lt 2 ] && gap=2
  printf '\n  %s %s %s  %s%s%s%*s%s%s%s%s %s%s/%s%s\n' "$CHIP$CB" "$1" "$C0" "$CB$CW" "$2" "$C0" "$gap" "" \
    "$CA" "$(rep ━ "$on")" "$CG3" "$(rep ━ $((bar - on)))" "$CG2" "$1" "$STEP_TOTAL" "$C0"
  [ -n "${3:-}" ] && printf '       %s%s%s\n' "$CG2" "$3" "$C0"
  return 0
}

# Run pacman in the foreground group. It handles Ctrl+C and releases its own database lock.
is_pacman() {
  if [ "${1:-}" = sudo ]; then
    shift
    while [[ "${1:-}" == -[nE] ]]; do shift; done
  fi
  local exe="${1:-}"
  [ "${exe##*/}" = pacman ]
}

exit_if_interrupted() {
  case "$1" in 130|143) exit "$1" ;; esac
}

# task "message" cmd args...  -> spinner, output to $LOG, never blocks on a terminal prompt
task() {
  local msg="$1"; shift
  if [ "${DRY_RUN:-0}" = 1 ]; then printf '    %s○%s %s %s(dry run)%s\n' "$CG3" "$C0" "$msg" "$CG3" "$C0"; return 0; fi
  if [ "$IS_TTY" != 1 ] || is_pacman "$@"; then
    # Settings > Update Center reads this output live: there the step shows as running until ✔ or ✘ comes
    [ "${RICE_GUI:-0}${RICE_TUI:-0}" != 00 ] && printf '    ▶ %s\n' "$msg"
    local rc=0
    "$@" >>"$LOG" 2>&1 </dev/null || rc=$?
    exit_if_interrupted "$rc"
    if [ "$rc" = 0 ]; then ok "$msg"; else fail "$msg  (details: $LOG)"; fi
    return "$rc"
  fi
  local frames=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏') i=0 pid rc t0
  t0=$SECONDS
  { echo; echo "### $msg"; } >>"$LOG"
  "$@" >>"$LOG" 2>&1 </dev/null &
  pid=$!
  hide_cursor
  while kill -0 "$pid" 2>/dev/null; do
    printf '\r    %s%s%s %s %s%ss%s\e[K' "$CBL" "${frames[i % 10]}" "$C0" "$msg" "$CG3" "$((SECONDS - t0))" "$C0"
    i=$((i + 1)); sleep 0.08
  done
  wait "$pid"; rc=$?
  exit_if_interrupted "$rc"
  show_cursor
  printf '\r\e[K'
  if [ "$rc" != 0 ]; then fail "$msg  (details: $LOG)"
  elif [ $((SECONDS - t0)) -ge 3 ]; then ok "$msg ${CG3}$((SECONDS - t0))s${C0}"
  else ok "$msg"; fi
  return "$rc"
}

# like task, but what the command prints is shown as it comes (for the long ones: a system update, a package install),
# so a slow download or a build can be seen and is never a spinner that might be stuck
live() {
  local msg="$1"; shift
  if [ "${DRY_RUN:-0}" = 1 ] || [ "$IS_TTY" != 1 ]; then task "$msg" "$@"; return; fi
  printf '    %s▶%s %s\n' "$CBL" "$C0" "$msg"
  note "What it prints is shown below (also in $LOG). Ctrl+C stops it."
  { echo; echo "### $msg"; } >>"$LOG"
  local t0=$SECONDS rc
  if is_pacman "$@"; then
    # Keep the log reader alive until pacman finishes its signal cleanup.
    "$@" </dev/null 2>&1 | (trap '' INT TERM; exec tee -a "$LOG")
    rc=${PIPESTATUS[0]}
  elif [ "${1:-}" = sudo ] && command -v script >/dev/null 2>&1; then
    # the command gets a terminal of its own (util-linux's script), so dnf draws its download bars as
    # they go: through a plain pipe they print nothing while downloading, and "Retrieving packages..." looked stuck
    # for minutes. sudo stays outside that terminal (its password is remembered per terminal, and a new one would
    # ask again with nobody able to answer); -e: script ends with the command's exit code
    shift
    local cmdline; cmdline="$(printf '%q ' "$@")"
    sudo script -q -e -f -c "$cmdline" /dev/null </dev/null 2>&1 | tee -a "$LOG"
    rc=${PIPESTATUS[0]}
  else
    "$@" 2>&1 </dev/null | tee -a "$LOG"
    rc=${PIPESTATUS[0]}
  fi
  exit_if_interrupted "$rc"
  if [ "$rc" = 0 ]; then ok "$msg  ($((SECONDS - t0))s)"; else fail "$msg  (details: $LOG)"; fi
  return "$rc"
}

read_key() {
  local k rest
  IFS= read -rsn1 k || { echo quit; return; }
  case "$k" in
    $'\e') IFS= read -rsn2 -t 0.05 rest || true
           case "$rest" in '[A') echo up ;; '[B') echo down ;; *) echo quit ;; esac ;;
    '') echo enter ;;
    ' ') echo space ;;
    k) echo up ;; j) echo down ;; q) echo quit ;;
    *) echo other ;;
  esac
}

# menu_select "Title" "label|hint" ...  -> MENU_CHOICE (0-based)
menu_select() {
  local ttl="$1"; shift
  local opts=("$@") n=$# cur=0 key i lab hint
  MENU_CHOICE=0
  title "$ttl"
  if [ "$IS_TTY" != 1 ] || [ "${ASSUME_YES:-0}" = 1 ]; then info "${opts[0]%%|*}"; return 0; fi
  hide_cursor
  while :; do
    for i in "${!opts[@]}"; do
      lab="${opts[i]%%|*}"; hint=""; [[ "${opts[i]}" == *"|"* ]] && hint="${opts[i]#*|}"
      if [ "$i" = "$cur" ]; then printf '   %s %s❯%s%s %s%s%s%s  %s%s \e[K%s\n' "$ROW" "$CA$CB" "$C0" "$ROW" "$CB$CW" "$lab" "$C0" "$ROW" "$CG2" "$hint" "$C0"
      else printf '      %s%s%s\e[K\n' "$CG1" "$lab" "$C0"; fi
    done
    printf '    %s↑ ↓ move   enter select   q quit%s\e[K' "$CG3" "$C0"
    key="$(read_key)"
    case "$key" in
      up) cur=$(( (cur - 1 + n) % n )) ;;
      down) cur=$(( (cur + 1) % n )) ;;
      enter) break ;;
      quit) show_cursor; printf '\n'; fail "Cancelled."; exit 130 ;;
    esac
    printf '\r\e[%dA' "$n"
  done
  printf '\r\e[K'
  show_cursor
  MENU_CHOICE=$cur
}

# menu_multi "Title" "label|hint|1" ... -> MENU_SEL (0/1 each)
menu_multi() {
  local ttl="$1"; shift
  local labels=() hints=() sel=() n=$# cur=0 key i item rest
  for item in "$@"; do
    labels+=("${item%%|*}"); rest="${item#*|}"
    hints+=("${rest%|*}"); sel+=("${item##*|}")
  done
  title "$ttl"
  if [ "$IS_TTY" = 1 ] && [ "${ASSUME_YES:-0}" != 1 ]; then
    hide_cursor
    while :; do
      for i in "${!labels[@]}"; do
        local box="${CG3}○${C0}"; [ "${sel[i]}" = 1 ] && box="${CG}●${C0}"
        if [ "$i" = "$cur" ]; then
          box="${CG3}○"; [ "${sel[i]}" = 1 ] && box="${CG}●"
          printf '   %s %s❯%s%s %s %s%s%s%s  %s%s \e[K%s\n' "$ROW" "$CA$CB" "$C0" "$ROW" "$box" "$CB$CW" "${labels[i]}" "$C0" "$ROW" "$CG2" "${hints[i]}" "$C0"
        else printf '      %s %s%s%s\e[K\n' "$box" "$CG1" "${labels[i]}" "$C0"; fi
      done
      printf '    %s↑ ↓ move   space on/off   enter continue%s\e[K' "$CG3" "$C0"
      key="$(read_key)"
      case "$key" in
        up) cur=$(( (cur - 1 + n) % n )) ;;
        down) cur=$(( (cur + 1) % n )) ;;
        space) if [ "${sel[cur]}" = 1 ]; then sel[cur]=0; else sel[cur]=1; fi ;;
        enter) break ;;
        quit) show_cursor; printf '\n'; fail "Cancelled."; exit 130 ;;
      esac
      printf '\r\e[%dA' "$n"
    done
    printf '\r\e[K'
    show_cursor
  else
    for i in "${!labels[@]}"; do [ "${sel[i]}" = 1 ] && info "${labels[i]}"; done
  fi
  MENU_SEL=("${sel[@]}")
}

# like confirm, but Enter means no (for things like a reboot)
confirm_no() {
  local a
  [ "$IS_TTY" = 1 ] || return 1
  printf '\n    %s%s%s %s[y/N]%s ' "$CB" "$1" "$C0" "$CG2" "$C0"
  IFS= read -r a || return 1
  case "$a" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}

# the same, but only a clear yes counts (Enter means no)
confirm_yes() {
  local a
  [ "$IS_TTY" = 1 ] || return 1
  printf '\n    %s%s%s %s[y/N]%s ' "$CB" "$1" "$C0" "$CG2" "$C0"
  IFS= read -r a || return 1
  case "$a" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}
confirm() {
  local a
  if [ "${ASSUME_YES:-0}" = 1 ] || [ "$IS_TTY" != 1 ]; then return 0; fi
  printf '\n    %s%s%s %s[Y/n]%s ' "$CB" "$1" "$C0" "$CG2" "$C0"
  IFS= read -r a || return 1
  case "${a:-y}" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}
