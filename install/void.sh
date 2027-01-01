#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2015
# DarkShadowShell on Void Linux (xbps, runit): the packages and the services (V10).
# install.sh uses this file for that step and then sets the shell up as everywhere.
#
# What it does, in order:
#   1. brings xbps and your system up to date (Void rolls: a new package wants the libraries of today; --no-upgrade skips it)
#   2. installs what Void's own repositories have. That is everything for niri, MangoWM, sway (as SwayFX, with blur) and the shell
#   3. only when you choose Hyprland: Void does not package it, so the community repository of sofijacom is added
#      (/etc/xbps.d/rice-hyprland-void.conf, https://github.com/sofijacom/hyprland-void). To take it off: remove that file
#   4. turns on D-Bus, elogind, polkit, NetworkManager, Bluetooth and power modes with runit, and adds login entries that bring a
#      D-Bus session (rice-session)

[ "${VOID_SOURCED:-0}" = 1 ] || { echo "Run ./install.sh: it uses this file on Void Linux."; exit 2; }

VOID_HYPR_CONF=/etc/xbps.d/rice-hyprland-void.conf
VOID_HAVE=(); VOID_ABSENT=()
void_there() { xbps-query "$1" >/dev/null 2>&1; }
void_remote() { xbps-query -R -p pkgver "$1" 2>/dev/null | head -1; }
# void_pick LIST...: "a|b" becomes the first name there is. Fills VOID_HAVE and VOID_ABSENT
void_pick() {
  local p a hit
  VOID_HAVE=(); VOID_ABSENT=()
  for p in "$@"; do
    hit=""; IFS='|' read -r -a alts <<<"$p"
    for a in "${alts[@]}"; do void_there "$a" && { hit="$a"; break; }; done
    [ -n "$hit" ] || for a in "${alts[@]}"; do [ -n "$(void_remote "$a")" ] && { hit="$a"; break; }; done
    if [ -n "$hit" ]; then VOID_HAVE+=("$hit"); else VOID_ABSENT+=("${p//|/ or }"); fi
  done
  return 0
}
void_arch() { xbps-uhelper arch 2>/dev/null || uname -m; }
void_hypr_url() {
  local a; a="$(void_arch)"
  case "$a" in
    x86_64|aarch64) a="$a-glibc" ;;
    x86_64-musl|aarch64-musl) ;;
    *) return 1 ;;
  esac
  echo "https://raw.githubusercontent.com/sofijacom/hyprland-void/repository-$a"
}
# does it fit: what the shell stands on has to be there
void_ready() {
  command -v xbps-install >/dev/null 2>&1 || { fail "xbps-install not found: this is not a Void Linux system"; return 1; }
  if has_hypr && ! void_hypr_url >/dev/null; then
    local left="$WM"; [ "$left" = both ] && left=hyprland+niri
    left="+$left+"; left="${left/+hyprland/}"; left="${left%+}"; left="${left#+}"
    [ -n "$left" ] || left=niri
    warn "There is no Hyprland for this processor ($(void_arch)) on Void: $left is set up."
    WM="$(wm_set "$left")"
  fi
  return 0
}
# Void asks once whether the key of a new repository is right; the address above is the one of its author on GitHub
void_hypr_add() {
  local u; u="$(void_hypr_url)" || return 1
  sudo mkdir -p /etc/xbps.d && echo "repository=$u" | sudo tee "$VOID_HYPR_CONF" >/dev/null || return 1
  yes | sudo xbps-install -S
  [ -n "$(void_remote hyprland)" ]
}
void_install() { sudo xbps-install -y "$@"; }
void_services() {
  local s g me="${USER:-$(id -un)}" add=()
  for s in "dbus" "elogind" "polkitd"; do [ -n "$("$ROOT/bin/rice-sys" service-has "$s")" ] && svc_on "$s at boot (runit)" "$s" "$s"; done
  if void_there NetworkManager; then
    # two network managers fight: what runs your network now keeps it
    if compgen -G "/var/service/dhcpcd*" >/dev/null || [ -e /var/service/wpa_supplicant ] || [ -e /var/service/connmand ] || [ -e /var/service/iwd ]; then
      warn "Your network runs with $(for s in dhcpcd wpa_supplicant connmand iwd; do [ -e "/var/service/$s" ] && printf '%s ' "$s"; done): NetworkManager is not turned on, so nothing breaks."
      note "The Wi-Fi menu needs NetworkManager:  sudo rm /var/service/dhcpcd /var/service/wpa_supplicant ; sudo ln -s /etc/sv/NetworkManager /var/service/   then reboot"
    else
      svc_on "Turning on NetworkManager" NetworkManager NetworkManager
    fi
  fi
  void_there bluez && svc_on "Turning on the Bluetooth service" bluetooth bluetoothd
  if void_there power-profiles-daemon && ! void_there tlp; then svc_on "Turning on power modes (power-profiles-daemon)" power-profiles-daemon power-profiles-daemon; fi
  void_there sddm && note "SDDM is installed. Turn it on when you want to log in there:  sudo ln -s /etc/sv/sddm /var/service/"
  for g in video network bluetooth; do getent group "$g" >/dev/null && ! id -nG "$me" 2>/dev/null | tr ' ' '\n' | grep -qx "$g" && add+=("$g"); done
  [ "${#add[@]}" = 0 ] || task "Adding you to the groups ${add[*]} (from the next login)" sudo usermod -aG "$(IFS=,; echo "${add[*]}")" "$me" || true
  return 0
}
void_packages() {
  local p failed=() have
  if [ "$DRY_RUN" = 1 ]; then
    info "would install ${#VOID_PKGS[@]} packages with xbps: ${VOID_PKGS[*]//|/ or }"
    has_hypr && info "would add the community repository for Hyprland: $(void_hypr_url)"
    return 0
  fi
  sudo_keepalive || return 0
  live "Reading the package lists, and the newest xbps" sudo xbps-install -Syu xbps || warn "Void's package lists could not be read: are you online? (see $LOG)"
  if [ "${NO_UPGRADE:-0}" = 1 ]; then
    note "Skipping the system update (--no-upgrade): if a package then misses a library, run: sudo xbps-install -Su"
  else
    live "Updating your system first (Void rolls: new packages want today's libraries)" sudo xbps-install -Suy || warn "The update did not finish (see $LOG). Run  sudo xbps-install -Su  yourself, then the installer again"
  fi
  if has_hypr && ! command -v Hyprland >/dev/null 2>&1 && [ -z "$(void_remote hyprland)" ]; then
    note "Void does not package Hyprland: the community repository of sofijacom is added, which builds it on GitHub (it can be taken off: $VOID_HYPR_CONF)."
    task "Adding the Hyprland repository" void_hypr_add || warn "It could not be added (offline?). niri, MangoWM and sway are in Void's own:  ./install.sh --wm=niri"
  fi
  void_pick "${VOID_PKGS[@]}"
  note "${#VOID_HAVE[@]} packages to install${VOID_ABSENT[0]:+, not in your repositories: ${VOID_ABSENT[*]}}"
  have=("${VOID_HAVE[@]}")
  if ! live "Installing ${#have[@]} packages: desktop, shell, tools and fonts" void_install "${have[@]}"; then
    warn "Installing them together failed, trying one by one"
    for p in "${have[@]}"; do
      void_there "$p" && continue
      task "  $p" void_install "$p" || failed+=("$p")
    done
    [ "${#failed[@]}" = 0 ] || warn "Could not install: ${failed[*]} (see $LOG)"
  fi
  if ! command -v matugen >/dev/null 2>&1 && declare -F matugen_download >/dev/null; then
    task "matugen (theme colors) from its GitHub releases" matugen_download || warn "matugen could not be installed: colors from the wallpaper will not change"
  fi
  void_services
  task "Login entries with their own D-Bus (no systemd)" nosystemd_sessions
  if ! command -v qs >/dev/null 2>&1 && ! command -v quickshell >/dev/null 2>&1 && [ "$MODE" != update ]; then
    fail "Quickshell is not there, and the shell is made of it. Nothing in your home was changed; run ./install.sh again when you are online."
    note "Everything it printed: $LOG"
    # shellcheck disable=SC2034
    NATIVE_STOP=1          # (install.sh reads it)
    return 1
  fi
  return 0
}
