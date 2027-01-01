#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2015
# DarkShadowShell on Debian, Ubuntu and what is built on them (apt), and on openSUSE (zypper): the packages (V9.7.1).
# install.sh uses this file for that step and then sets the shell up as everywhere.
#
# What it does, in order:
#   1. looks at what your release has: Qt 6.8 (Ubuntu 26.04, Debian 13 or newer), Hyprland 0.55 when you want Hyprland, and what
#      MangoWM is built from. It says so before anything is changed when one of them is too old
#   2. installs what your own repositories have
#   3. only when they have no Quickshell (Ubuntu 26.04, Debian 13, openSUSE) or no niri: adds the repository of Dux Labs, which
#      packages both for these systems (Ubuntu: ppa:duxlabs/dux-repo; Debian, openSUSE: home:duxlabs-dev:dux-repo on the
#      openSUSE Build Service). To take it off again, see docs/INSTALL.md
#      DriftWM comes from its author's repository (ppa:driftwm/driftwm, home:malbiruk:driftwm), only when you choose it
#   4. gets the two programs no repository there has: the wallpaper daemon and MangoWM are built (install/build.sh), matugen
#      comes from its GitHub release

[ "${NATIVE_SOURCED:-0}" = 1 ] || { echo "Run ./install.sh: it uses this file on Debian, Ubuntu and openSUSE."; exit 2; }
# shellcheck source=install/build.sh
. "$ROOT/install/build.sh"

QT_MIN=6.8
OS_RELEASE="${OS_RELEASE:-/etc/os-release}"
os_field() { sed -n "s/^$1=//p" "$OS_RELEASE" 2>/dev/null | tr -d '"' | head -1; }
# A is B or newer (their numbers only: "0.56.2+ds-1" is 0.56.2)
ver_ge() {
  local a="${1#*:}" b="$2"
  a="$(printf '%s' "$a" | grep -oE '^[0-9]+(\.[0-9]+)*' | head -1)"
  [ -n "$a" ] && [ "$(printf '%s\n%s\n' "$b" "$a" | sort -V | head -1)" = "$b" ]
}
apt_quiet() { sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o DPkg::Lock::Timeout=300 -o Dpkg::Options::=--force-confold "$@"; }

# native_version PKG: the version your repositories have (nothing when none)
native_version() {
  local v
  if [ "$FAMILY" = debian ]; then
    v="$(LC_ALL=C apt-cache policy "$1" 2>/dev/null | sed -n 's/^ *Candidate: //p' | head -1)"
    [ "$v" = "(none)" ] || printf '%s' "$v"
  else
    LC_ALL=C zypper --non-interactive --quiet info "$1" 2>/dev/null | sed -n 's/^Version *: *//p' | head -1
  fi
}
# native_known NAME...: the ones of these your repositories have, one per line
native_known() {
  [ "$#" -gt 0 ] || return 0
  if [ "$FAMILY" = debian ]; then
    LC_ALL=C apt-cache policy "$@" 2>/dev/null | awk '/^[^ ]/ { n = $1; sub(/:$/, "", n) } /^ *Candidate:/ && $2 != "(none)" { print n }'
  else
    LC_ALL=C zypper --non-interactive --quiet search --match-exact --type package "$@" 2>/dev/null | awk -F'|' 'NF > 2 { gsub(/ /, "", $2); if ($2 != "" && $2 != "Name") print $2 }'
  fi | sort -u
}
# native_pick LIST...: "a|b" becomes the first name there is. Fills NATIVE_HAVE and NATIVE_ABSENT
NATIVE_HAVE=(); NATIVE_ABSENT=()
native_pick() {
  local names=() p a hit known
  for p in "$@"; do IFS='|' read -r -a alts <<<"$p"; names+=("${alts[@]}"); done
  known="$(native_known "${names[@]}")"
  NATIVE_HAVE=(); NATIVE_ABSENT=()
  for p in "$@"; do
    hit=""; IFS='|' read -r -a alts <<<"$p"
    for a in "${alts[@]}"; do
      case "$a" in pkgconfig\(*) hit="$a"; break ;; esac        # zypper takes these as they are
      grep -qxF -- "$a" <<<"$known" && { hit="$a"; break; }
    done
    if [ -n "$hit" ]; then NATIVE_HAVE+=("$hit"); else NATIVE_ABSENT+=("${p//|/ or }"); fi
  done
  return 0
}
native_install() {
  if [ "$FAMILY" = debian ]; then apt_quiet install -y --no-install-recommends "$@"
  else sudo zypper --non-interactive install --no-recommends --auto-agree-with-licenses "$@"; fi
}
native_there() {
  if [ "$FAMILY" = debian ]; then dpkg-query -W -f '${Status}' "$1" 2>/dev/null | grep -q "ok installed"
  else rpm -q --whatprovides "$1" >/dev/null 2>&1; fi
}
native_refresh() { if [ "$FAMILY" = debian ]; then apt_quiet update; else sudo zypper --non-interactive refresh; fi; }

# ------------------------------------------------------------------ does it fit this release
# MangoWM is built here when there is no package: what wlroots 0.20 and scenefx 0.5 ask for
native_can_mango() {
  local x v
  native_pick "${DPKG_MANGO[0]}"; [ "$FAMILY" = debian ] && [ "${#NATIVE_HAVE[@]}" -gt 0 ] && return 0
  [ "$FAMILY" = suse ] && return 0
  for x in libwayland-dev:1.24 libdrm-dev:2.4.129 libinput-dev:1.27.1 libxkbcommon-dev:1.8 libpixman-1-dev:0.43; do
    v="$(native_version "${x%%:*}")"
    ver_ge "$v" "${x##*:}" || return 1
  done
}
native_ready() {
  local qt v left="" asked="$WM_ARG$WM_ADD" name
  name="$DISTRO_NAME $(os_field VERSION_ID)"
  if [ "$FAMILY" = debian ] && [ "$DRY_RUN" != 1 ] && [ -z "$(native_version bash)" ]; then
    sudo_keepalive && task "Reading the package lists" native_refresh
  fi
  if [ "$FAMILY" = debian ]; then
    qt="$(native_version libqt6core6t64)"; [ -n "$qt" ] || qt="$(native_version libqt6core6)"
  else qt="$(native_version libQt6Core6)"; fi
  if [ -n "$qt" ] && ! ver_ge "$qt" "$QT_MIN"; then
    fail "$name is too old for this shell: it has Qt ${qt%%[+-]*}, the shell needs Qt $QT_MIN."
    note "It runs on Ubuntu 26.04 and newer (and what is built on it), on Debian 13 and newer, and on openSUSE Tumbleweed. Nothing was changed."
    return 1
  fi
  if has_hypr; then
    v="$(native_version hyprland)"
    local has="no Hyprland"; [ -n "$v" ] && has="Hyprland ${v%%[+-]*}"
    if ! ver_ge "$v" "$HYPR_MIN_MAJOR.$HYPR_MIN_MINOR" && ! { command -v Hyprland >/dev/null 2>&1 && [ -z "$(hypr_too_old)" ]; }; then
      left="$WM"; [ "$left" = both ] && left=hyprland+niri
      left="+$left+"; left="${left/+hyprland/}"; left="${left%+}"; left="${left#+}"
      if [ -n "$left" ]; then
        warn "Hyprland is left out: $name has $has, and the shell needs $HYPR_MIN_MAJOR.$HYPR_MIN_MINOR."
        WM="$(wm_set "$left")"
      elif [ -n "$asked" ]; then
        fail "$name has $has, and the shell needs $HYPR_MIN_MAJOR.$HYPR_MIN_MINOR."
        note "The shell runs on niri, sway, DriftWM and MangoWM there:  ./install.sh --wm=niri   or   --wm=sway, --wm=drift, --wm=mango. Nothing was changed."
        return 1
      else
        warn "$name has $has, and the shell needs $HYPR_MIN_MAJOR.$HYPR_MIN_MINOR: niri is set up instead (others: --wm=mango, --wm=sway, --wm=drift)."
        WM=niri
      fi
    fi
  fi
  if has_mango && ! command -v mango >/dev/null 2>&1 && [ -n "$qt" ] && ! native_can_mango; then
    left="$WM"; left="+$left+"; left="${left/+mango/}"; left="${left%+}"; left="${left#+}"
    if [ -n "$left" ]; then
      warn "MangoWM is left out: $name is too old to build it (it needs Wayland 1.24 and libdrm 2.4.129)."
      WM="$(wm_set "$left")"
    else
      fail "MangoWM cannot be built on $name: it needs Wayland 1.24 and libdrm 2.4.129. Take niri:  ./install.sh --wm=niri. Nothing was changed."
      return 1
    fi
  fi
  return 0
}

# ------------------------------------------------------------------ the repository of Dux Labs
DUX_OBS="https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo"
dux_folder() {   # the folder of your release there
  local id code; id="$(os_field ID)"; code="$(os_field VERSION_CODENAME)"
  if [ "$FAMILY" = suse ]; then
    case "$id" in
      *tumbleweed*) echo openSUSE_Tumbleweed ;;
      *slowroll*) echo openSUSE_Slowroll ;;
      *leap*) os_field VERSION_ID ;;
    esac
    return 0
  fi
  case "$code" in
    trixie) echo Debian_13 ;;
    sid) echo Debian_Unstable ;;
    *) if apt-cache policy 2>/dev/null | grep -qE 'n=sid|a=unstable'; then echo Debian_Unstable; else echo Debian_Testing; fi ;;
  esac
}
native_is_ubuntu() { [ "$(os_field ID)" = ubuntu ] || [ -n "$(os_field UBUNTU_CODENAME)" ]; }
dux_add() {
  local f k
  if [ "$FAMILY" = suse ]; then
    f="$(dux_folder)"; [ -n "$f" ] || return 1
    zypper --non-interactive repos 2>/dev/null | grep -q dux-repo ||
      sudo zypper --non-interactive addrepo --refresh "$DUX_OBS/$f/home:duxlabs-dev:dux-repo.repo" || return 1
    sudo zypper --non-interactive --gpg-auto-import-keys refresh
    return
  fi
  if native_is_ubuntu; then
    command -v add-apt-repository >/dev/null 2>&1 || native_install software-properties-common || return 1
    # (Launchpad gives the key of this one repository over https; apt then trusts it for nothing else)
    sudo env DEBIAN_FRONTEND=noninteractive add-apt-repository -y ppa:duxlabs/dux-repo && native_refresh
    return
  fi
  f="$(dux_folder)"; k="$(mktemp)"
  curl -fsSL --max-time 60 "$DUX_OBS/$f/Release.key" -o "$k" && grep -q "BEGIN PGP PUBLIC KEY BLOCK" "$k" || { rm -f "$k"; return 1; }
  sudo install -D -m 644 "$k" /etc/apt/keyrings/rice-dux.asc; rm -f "$k"
  echo "deb [signed-by=/etc/apt/keyrings/rice-dux.asc] $DUX_OBS/$f/ /" | sudo tee /etc/apt/sources.list.d/rice-dux.list >/dev/null
  native_refresh
}
# DriftWM (V10): its author's repository, only when you want it and no repository of yours has it
DRIFT_OBS="https://download.opensuse.org/repositories/home:/malbiruk:/driftwm"
drift_add() {
  local f k
  if [ "$FAMILY" = suse ]; then
    f="$(dux_folder)"; [ -n "$f" ] || return 1
    zypper --non-interactive repos 2>/dev/null | grep -q driftwm ||
      sudo zypper --non-interactive addrepo --refresh "$DRIFT_OBS/$f/home:malbiruk:driftwm.repo" || return 1
    sudo zypper --non-interactive --gpg-auto-import-keys refresh
    return
  fi
  if native_is_ubuntu; then
    command -v add-apt-repository >/dev/null 2>&1 || native_install software-properties-common || return 1
    sudo env DEBIAN_FRONTEND=noninteractive add-apt-repository -y ppa:driftwm/driftwm && native_refresh
    return
  fi
  f="$(dux_folder)"; k="$(mktemp)"
  curl -fsSL --max-time 60 "$DRIFT_OBS/$f/Release.key" -o "$k" && grep -q "BEGIN PGP PUBLIC KEY BLOCK" "$k" || { rm -f "$k"; return 1; }
  sudo install -D -m 644 "$k" /etc/apt/keyrings/rice-driftwm.asc; rm -f "$k"
  echo "deb [signed-by=/etc/apt/keyrings/rice-driftwm.asc] $DRIFT_OBS/$f/ /" | sudo tee /etc/apt/sources.list.d/rice-driftwm.list >/dev/null
  native_refresh
}
native_drift() {
  has_drift || return 0
  command -v driftwm >/dev/null 2>&1 && return 0
  native_pick driftwm
  if [ "${#NATIVE_HAVE[@]}" = 0 ]; then
    note "DriftWM has its own repository (its author's): it is added (docs/INSTALL.md says how to take it off)."
    task "Adding the DriftWM repository" drift_add || { warn "It could not be added (offline, or it does not have your release): DriftWM is missing. Try again later: ./install.sh --add-wm=drift"; return 0; }
  fi
  task "DriftWM" native_install driftwm || warn "DriftWM could not be installed (see $LOG)"
}
# is anything the shell cannot do without in no repository of yours?
native_want_dux() {
  local w=()
  command -v qs >/dev/null 2>&1 || command -v quickshell >/dev/null 2>&1 || w+=(quickshell)
  has_niri && ! command -v niri >/dev/null 2>&1 && w+=(niri)
  has_niri && ! command -v xwayland-satellite >/dev/null 2>&1 && w+=(xwayland-satellite)
  [ "${#w[@]}" -gt 0 ] || return 1
  native_pick "${w[@]}"
  [ "${#NATIVE_ABSENT[@]}" -gt 0 ]
}

# ------------------------------------------------------------------ what is built or downloaded
native_deps() {   # native_deps NAME...: what a build needs, installed
  local need=() p
  native_pick "$@"
  for p in "${NATIVE_HAVE[@]}"; do native_there "$p" || need+=("$p"); done
  [ "${#need[@]}" = 0 ] && return 0
  live "Getting what the build needs (${#need[@]} packages)" native_install "${need[@]}" && return 0
  # one that is not there stops all of them (zypper): one by one then. Some are only nice to have, the build says what it misses
  local left=()
  for p in "${need[@]}"; do native_there "$p" || native_install "$p" >>"$LOG" 2>&1 || left+=("$p"); done
  [ "${#left[@]}" = 0 ] || note "Not there: ${left[*]}"
  return 0
}
# the libraries MangoWM runs on came with the build's packages: they are marked as wanted, so an autoremove leaves them
native_keep_libs() {
  [ "$FAMILY" = debian ] || return 0
  local l
  l="$(for f in "$MANGO_PREFIX/bin/mango" "$MANGO_PREFIX"/lib/*.so; do ldd "$f" 2>/dev/null; done | awk '$3 ~ /^\// { print $3 }' | grep -v "^$MANGO_PREFIX" | sort -u |
    while read -r f; do dpkg -S "$(readlink -f "$f")" 2>/dev/null || dpkg -S "${f##*/}" 2>/dev/null | head -1; done | cut -d: -f1 | sort -u)"
  # shellcheck disable=SC2086
  [ -n "$l" ] && sudo apt-mark manual $l >/dev/null 2>&1
  return 0
}
native_matugen() {
  command -v matugen >/dev/null 2>&1 && return 0
  if [ "$(uname -m)" = x86_64 ] && task "matugen (theme colors) from its GitHub releases" matugen_download; then ok "matugen is in ~/.local/bin"; return 0; fi
  native_pick matugen
  if [ "${#NATIVE_HAVE[@]}" -gt 0 ] && task "matugen (theme colors)" native_install matugen; then return 0; fi
  if [ "$FAMILY" = suse ]; then native_deps "${BUILD_SWWW_ZYPPER[@]}"; else native_deps "${BUILD_SWWW_APT[@]}"; fi
  if live "Building matugen (theme colors)" rust_cargo install --locked --root "$HOME/.local" "matugen@$MATUGEN_VERSION"; then return 0; fi
  warn "matugen could not be installed: colors from the wallpaper will not change"
}
native_walls() {
  local b; for b in awww swww; do command -v "$b" >/dev/null 2>&1 && return 0; done
  [ -x "$HOME/.local/bin/swww" ] && return 0
  note "The wallpaper daemon has no package here: it is built from its source (about three minutes)."
  if [ "$FAMILY" = suse ]; then native_deps "${BUILD_SWWW_ZYPPER[@]}"; else native_deps "${BUILD_SWWW_APT[@]}"; fi
  live "Building the wallpaper daemon (swww $SWWW_VER)" build_swww || warn "The wallpaper daemon could not be built (see $LOG). Try again later:  bash install/build.sh swww"
}
native_mango() {
  has_mango || return 0
  # a package, or the one built here in this version
  if command -v mango >/dev/null 2>&1; then
    [ -e "$MANGO_PREFIX/version" ] || return 0
    mango_built && return 0
  fi
  note "MangoWM has no package here: it is built from its source, with the wlroots and scenefx it needs (about two minutes)."
  if [ "$FAMILY" = suse ]; then native_deps "${BUILD_MANGO_ZYPPER[@]}"; else native_deps "${BUILD_MANGO_APT[@]}"; fi
  if live "Building MangoWM $MANGO_VER" build_mango; then native_keep_libs
  else warn "MangoWM could not be built (see $LOG). Try again later:  bash install/build.sh mango"; fi
}

native_packages() {
  local list=() tool failed=() p
  if [ "$FAMILY" = debian ]; then list=("${DEBIAN_PKGS[@]}"); tool=apt; else list=("${SUSE_PKGS[@]}"); tool=zypper; fi
  if [ "$DRY_RUN" = 1 ]; then
    info "would install ${#list[@]} packages with $tool: ${list[*]//|/ or }"
    has_mango && info "would build MangoWM $MANGO_VER when there is no package of it"
    return 0
  fi
  sudo_keepalive || return 0
  task "Reading the package lists" native_refresh || warn "Some package lists could not be read (see $LOG)"
  [ "$FAMILY" = suse ] || command -v curl >/dev/null 2>&1 || task "curl" native_install curl ca-certificates
  if native_want_dux; then
    note "Your release has no ${NATIVE_ABSENT[*]}: the repository of Dux Labs is added, which has it (docs/INSTALL.md says how to take it off)."
    if ! task "Adding the Dux Labs repository" dux_add; then
      warn "It could not be added (offline, or it does not have your release yet)"
      DUX_FAILED=1
      # nothing to stand on: said now, and not after half an hour of downloads and builds
      native_can_go || { native_enough; return 1; }
    fi
  fi
  native_pick "${list[@]}"
  note "${#NATIVE_HAVE[@]} packages to install${NATIVE_ABSENT[0]:+, not in your repositories: ${NATIVE_ABSENT[*]}}"
  local have=("${NATIVE_HAVE[@]}")
  if ! live "Installing ${#have[@]} packages: desktop, shell, tools and fonts" native_install "${have[@]}"; then
    warn "Installing them together failed, trying one by one"
    for p in "${have[@]}"; do
      native_there "$p" && continue
      task "  $p" native_install "$p" || failed+=("$p")
    done
    [ "${#failed[@]}" -gt 0 ] && warn "Could not install: ${failed[*]} (see $LOG)"
  fi
  native_matugen
  native_walls
  native_mango
  native_drift
  # power modes, unless TLP or auto-cpufreq already manage power
  if [ "$INIT_SYS" = systemd ]; then
    if native_there power-profiles-daemon && ! native_there tlp && ! native_there auto-cpufreq; then
      task "Turning on power modes (power-profiles-daemon)" sudo systemctl enable --now power-profiles-daemon.service
    fi
    native_there bluez && task "Turning on the Bluetooth service" sudo systemctl enable --now bluetooth.service
  fi
  native_enough
}
# is there a Quickshell and one of the window managers you chose, here or in your repositories?
native_can_go() {
  [ "$MODE" = update ] && return 0
  native_pick quickshell; command -v qs >/dev/null 2>&1 || [ "${#NATIVE_HAVE[@]}" -gt 0 ] || return 1
  has_hypr && return 0           # (native_ready looked)
  has_mango && return 0          # (it is built)
  has_sway && return 0
  native_pick niri; command -v niri >/dev/null 2>&1 || [ "${#NATIVE_HAVE[@]}" -gt 0 ]
}
# the first install stops here when what everything stands on is not there: nothing in your home was touched yet
native_enough() {
  [ "$DRY_RUN" = 1 ] && return 0
  local w=()
  command -v qs >/dev/null 2>&1 || command -v quickshell >/dev/null 2>&1 || w+=("Quickshell (the shell is made of it)")
  { has_hypr && command -v Hyprland >/dev/null 2>&1; } || { has_niri && command -v niri >/dev/null 2>&1; } || { has_mango && command -v mango >/dev/null 2>&1; } ||
    { has_sway && command -v sway >/dev/null 2>&1; } || { has_drift && command -v driftwm >/dev/null 2>&1; } || w+=("$(wm_name)")
  [ "${#w[@]}" = 0 ] && return 0
  fail "Not there: $(printf '%s, ' "${w[@]}" | sed 's/, $//')."
  [ "$MODE" = update ] && return 0
  if [ "${DUX_FAILED:-0}" = 1 ]; then
    note "They come from the repository of Dux Labs, and it could not be added (no connection to it, or it has nothing for $DISTRO_NAME $(os_field VERSION_ID) yet)."
  fi
  note "The shell was not set up and nothing in your home was changed. What was installed so far stays; run ./install.sh again to go on."
  note "Everything it printed: $LOG"
  # shellcheck disable=SC2034
  NATIVE_STOP=1          # (install.sh reads it)
  return 1
}
