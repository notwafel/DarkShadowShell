#!/usr/bin/env bash
# Checks the Void Linux part (install/void.sh) and the two window managers of V10 in the installer without Void: stand-ins for xbps,
# sudo and runit's folders answer. Names with alternatives are picked, Hyprland brings its community repository and nothing else does,
# the network that runs is left alone, and the words for --wm= are understood.
# shellcheck disable=SC2034,SC1091,SC2329,SC2317,SC2015,SC2016
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
n=0
bad() { printf 'not ok %d - %s\n' "$((n + 1))" "$1"; exit 1; }
mkdir -p "$tmp/bin" "$tmp/home"
# $tmp/remote: what the repositories have, $tmp/here: what is installed
cat >"$tmp/bin/xbps-query" <<EOF
#!/bin/bash
if [ "\$1" = -R ]; then p="\${!#}"; grep -qxF -- "\$p" "$tmp/remote" && echo "\$p-1_1" && exit 0; exit 2; fi
grep -qxF -- "\$1" "$tmp/here"
EOF
cat >"$tmp/bin/xbps-uhelper" <<EOF
#!/bin/bash
cat "$tmp/arch"
EOF
cat >"$tmp/bin/xbps-install" <<EOF
#!/bin/bash
echo "xbps-install \$*" >>"$tmp/said"
case "\$1" in -S) head -1 >/dev/null; [ -e "$tmp/conf" ] && printf 'hyprland\nhyprlock\nhypridle\nhyprsunset\nhyprpolkitagent\nxdg-desktop-portal-hyprland\n' >>"$tmp/remote"; exit 0 ;; -S*) exit 0 ;; esac
shift; for p in "\$@"; do [ "\$p" = "\$(cat "$tmp/breaks" 2>/dev/null)" ] && exit 1; done; printf '%s\n' "\$@" >>"$tmp/here"
EOF
cat >"$tmp/bin/sudo" <<EOF
#!/bin/bash
case "\$1 \${2:-}" in "mkdir -p") exit 0 ;; "tee /etc/xbps.d/rice-hyprland-void.conf") cat >"$tmp/conf"; exit 0 ;; esac
case "\$1" in xbps-install) exec "\$@" ;; esac
echo "sudo \$*" >>"$tmp/said"
EOF
chmod +x "$tmp/bin/"*
. "$root/install/lib/ui.sh" >/dev/null 2>&1; . "$root/install/lib/distro.sh" >/dev/null 2>&1; trap '/bin/rm -rf "$tmp"' EXIT
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
is() { if [ "$1" = "$2" ]; then ok "$3"; else bad "$3: '$1', not '$2'"; fi; }
has() { case "$1" in *"$2"*) ok "$3" ;; *) bad "$3: $1" ;; esac; }
hasnt() { case "$1" in *"$2"*) bad "$3: $1" ;; *) ok "$3" ;; esac; }
set +e
ROOT="$root"; LOG="$tmp/log"; : >"$LOG"; DRY_RUN=0; MODE=install; INIT_SYS=runit; HOME="$tmp/home"; FAMILY=void; NO_UPGRADE=0; WM_ARG=""; WM_ADD=""; FEDORA_ATOMIC=0
VOID_SOURCED=1 . "$root/install/void.sh"
eval "$(sed -n '/^wm_set() {/,/^}/p; /^has_[a-z]*() {/p; /^wm_name() {/,/^}/p; /^wm_packages() {/,/^}/p' "$root/install.sh")"
SAID=""
info() { SAID="$SAID|$*"; }; note() { SAID="$SAID|$*"; }; warn() { SAID="$SAID|$*"; }; fail() { SAID="$SAID|$*"; }
live() { shift; "$@"; }; task() { shift; "$@"; }
sudo_keepalive() { :; }; svc_on() { echo "service $2" >>"$tmp/said"; }; nosystemd_sessions() { echo sessions >>"$tmp/said"; }; matugen_download() { echo matugen >>"$tmp/said"; }
quickshell() { :; }; matugen() { :; }
mkdir -p "$tmp/root/bin"; printf '#!/bin/bash\necho "$2"\n' >"$tmp/root/bin/rice-sys"; chmod +x "$tmp/root/bin/rice-sys"; ROOT="$tmp/root"
PATH="$tmp/bin:$PATH"; echo x86_64 >"$tmp/arch"; : >"$tmp/here"; : >"$tmp/said"

# ---- the words
is "$(wm_set sway)/$(wm_set swayfx)/$(wm_set driftwm)" "sway/sway/drift" "sway, SwayFX and DriftWM are understood"
is "$(wm_set drift+sway,hyprland)" "hyprland+sway+drift" "several, always in the same order"
is "$(wm_set both)/$(wm_set niri+hyprland)/$(wm_set both+sway)" "both/both/hyprland+niri+sway" "what older versions wrote still counts"
is "$(wm_set all)" "hyprland+niri+mango+sway+drift" "all of them"
wm_set river >/dev/null; is $? 1 "anything else is refused"
WM=both; has_hypr && has_niri && ! has_sway && ! has_drift && ok "both is Hyprland and niri" || bad both
WM=hyprland+sway+drift; is "$(wm_name)" "Hyprland, sway and DriftWM" "their names"

# ---- what gets installed
keepv=("${VOID_PKGS[@]}"); keepn=("${NEED_CMDS[@]}"); keepa=("${ARCH_PKGS[@]}")
again() { VOID_PKGS=("${keepv[@]}"); NEED_CMDS=("${keepn[@]}"); ARCH_PKGS=("${keepa[@]}"); WM="$1"; SAID=""; : >"$tmp/said"; : >"$tmp/here"; rm -f "$tmp/conf" "$tmp/breaks"; wm_packages; }
all_names() { printf '%s\n' "${keepv[@]}" "${VPKG_NIRI[@]}" "${VPKG_MANGO[@]}" "${VPKG_SWAY[@]}" "${VPKG_DRIFT[@]}" | tr '|' '\n' | grep -v '^mangowm$' | sort -u; }
all_names >"$tmp/remote"
again niri; has " ${VOID_PKGS[*]} " " niri " "niri is added"; hasnt " ${VOID_PKGS[*]} " " hyprland " "and no Hyprland"
hasnt " ${NEED_CMDS[*]} " " hypridle " "hypridle is not asked for there"; has " ${NEED_CMDS[*]} " " swayidle " "swayidle is"
void_ready && void_packages >/dev/null 2>&1; s="$(cat "$tmp/said")"
has "$s" "xbps-install -Suy" "the system is updated first"; hasnt "$s$(cat "$tmp/conf" 2>/dev/null)" hyprland-void "no community repository without Hyprland"
has "$(tr '\n' ' ' <"$tmp/here")" " quickshell " "the shell's packages are installed"; has "$s" "service dbus" "D-Bus is turned on"; has "$s" sessions "the login entries are written"
has "$s" "service NetworkManager" "NetworkManager where nothing else runs the network"
again niri; NO_UPGRADE=1; void_packages >/dev/null 2>&1; NO_UPGRADE=0; hasnt "$(cat "$tmp/said")" "xbps-install -Suy" "--no-upgrade leaves the system alone"
again sway; void_pick "${VPKG_SWAY[@]}"; is "${VOID_HAVE[0]}" swayfx "sway on Void is SwayFX"
echo sway >>"$tmp/here"; void_pick "swayfx|sway"; is "${VOID_HAVE[0]}" sway "a sway that is there stays"
again mango; void_pick "${VPKG_MANGO[@]}"; is "${VOID_HAVE[0]}" mangowc "MangoWM by its name there"
again hyprland+niri; void_ready; void_packages >/dev/null 2>&1
is "$(cat "$tmp/conf")" "repository=https://raw.githubusercontent.com/sofijacom/hyprland-void/repository-x86_64-glibc" "Hyprland: its community repository"
has "$(tr '\n' ' ' <"$tmp/here")" " hyprland " "and then the package"
echo x86_64-musl >"$tmp/arch"; is "$(void_hypr_url)" "https://raw.githubusercontent.com/sofijacom/hyprland-void/repository-x86_64-musl" "musl has its own"
echo armv7l >"$tmp/arch"; WM=hyprland; void_ready; is "$WM" niri "a processor without a Hyprland there: niri"; echo x86_64 >"$tmp/arch"
all_names >"$tmp/remote"; again niri; echo cava >"$tmp/breaks"; void_packages >/dev/null 2>&1; has "$SAID" "Could not install: cava" "one that fails does not stop the others"
has "$(tr '\n' ' ' <"$tmp/here")" " niri " "they are installed one by one"
unset -f quickshell; again niri; grep -v quickshell "$tmp/remote" >"$tmp/r2"; cp "$tmp/r2" "$tmp/remote"; NATIVE_STOP=0
( PATH="$tmp/bin:/usr/bin:/bin"; command -v qs >/dev/null || command -v quickshell >/dev/null ) || { void_packages >/dev/null 2>&1; is "$?$NATIVE_STOP" 11 "no Quickshell: the first install stops before your home is touched"; }
again hyprland+sway+drift; for p in "${PKG_DRIFT[@]}"; do case " ${ARCH_PKGS[*]} " in *" $p "*) ;; *) bad "Arch: $p" ;; esac; done; ok "Arch gets DriftWM's packages"
drop_extras fish cava; hasnt " ${VOID_PKGS[*]} " " fish-shell " "an extra you leave out is left out on Void too"; hasnt " ${VOID_PKGS[*]} " " cava " "the visualizer as well"
# every distribution that is asked for sway or DriftWM has names for them
for v in PKG FPKG DPKG SPKG VPKG; do for w in SWAY DRIFT; do a="${v}_${w}[@]"; l=("${!a}"); [ "${#l[@]}" -gt 2 ] || bad "$v: $w"; done; done; ok "every package manager has their names"
is "$(sed -n 's/^DRIFT_VER=.*DRIFT_REV=//p' "$root/install/build.sh" | grep -cxE '[0-9a-f]{40}')" 1 "DriftWM's source is pinned to a whole commit"
printf '\n%d checks passed\n' "$n"
