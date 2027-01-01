#!/usr/bin/env bash
# Checks install/native.sh (Debian, Ubuntu, openSUSE) without them: stand-ins for apt-cache, zypper and sudo answer for a release.
# What is too old is said before anything is changed, the window manager is settled right, package names with alternatives are
# picked, the repository of Dux Labs gets the right folder, and the first install stops when there is no Quickshell.
# shellcheck disable=SC2034,SC1091,SC2329,SC2317,SC2015
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$((n + 1))" "$1"; exit 1; }
is() { if [ "$1" = "$2" ]; then ok "$3"; else bad "$3: '$1', not '$2'"; fi; }

mkdir -p "$tmp/bin"
# $tmp/pkgs: "NAME VERSION" lines, what the repositories have
cat >"$tmp/bin/apt-cache" <<EOF
#!/bin/bash
shift; [ "\$#" = 0 ] && exit 0
for p in "\$@"; do v="\$(awk -v p="\$p" '\$1 == p { print \$2 }' "$tmp/pkgs")"; printf '%s:\n  Installed: (none)\n  Candidate: %s\n' "\$p" "\${v:-(none)}"; done
EOF
cat >"$tmp/bin/zypper" <<EOF
#!/bin/bash
while [ "\${1#--}" != "\$1" ]; do shift; done; c="\$1"; shift
while [ "\${1#--}" != "\$1" ]; do [ "\$1" = --type ] && shift; shift; done
for p in "\$@"; do v="\$(awk -v p="\$p" '\$1 == p { print \$2 }' "$tmp/pkgs")"; [ -n "\$v" ] || continue
  if [ "\$c" = info ]; then printf 'Name           : %s\nVersion        : %s\n' "\$p" "\$v"; else printf '  | %s | about it | package\n' "\$p"; fi; done
EOF
printf '#!/bin/bash\nexit 1\n' >"$tmp/bin/sudo"
chmod +x "$tmp/bin/"*
for c in awk sed grep sort tr head cut cat bash dirname basename mktemp rm printf uname id date tput wc; do ln -sf "$(command -v "$c")" "$tmp/bin/$c" 2>/dev/null || true; done

. "$root/install/lib/ui.sh" >/dev/null 2>&1; . "$root/install/lib/distro.sh" >/dev/null 2>&1; trap '/bin/rm -rf "$tmp"' EXIT
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
set +e
ROOT="$root"; LOG="$tmp/log"; : >"$LOG"; DRY_RUN=0; MODE=install; INIT_SYS=systemd; HOME="$tmp/home"; mkdir -p "$HOME"
export OS_RELEASE="$tmp/os"; : >"$OS_RELEASE"; : >"$tmp/pkgs"
FAMILY=debian
NATIVE_SOURCED=1 . "$root/install/native.sh"
# what install.sh has
eval "$(sed -n '/^wm_set() {/,/^}/p; /^has_hypr() {/p; /^has_niri() {/p; /^has_mango() {/p; /^has_sway() {/p; /^has_drift() {/p; /^wm_name() {/,/^}/p' "$root/install.sh")"
HYPR_MIN_MAJOR=0; HYPR_MIN_MINOR=55
hypr_too_old() { :; }
SAID=""
info() { :; }
note() { SAID="$SAID|$*"; }; warn() { SAID="$SAID|$*"; }; fail() { SAID="$SAID|$*"; }
PATH="$tmp/bin"

release() {   # release FAMILY NAME "os-release lines" "packages"
  FAMILY="$1"; DISTRO_NAME="$2"; printf '%s\n' "$3" >"$OS_RELEASE"; printf '%s\n' "bash 5.3" "$4" >"$tmp/pkgs"; SAID=""; WM_ARG=""; WM_ADD=""; NATIVE_STOP=0; DUX_FAILED=0
}
says() { case "$SAID" in *"$1"*) ok "$2" ;; *) bad "$2: $SAID" ;; esac; }
NEW=$'libwayland-dev 1.24.0-2\nlibdrm-dev 2.4.131-1\nlibinput-dev 1.31.0-1\nlibxkbcommon-dev 1.13.1-1\nlibpixman-1-dev 0.46.4-1'

release debian Ubuntu $'ID=ubuntu\nVERSION_ID="24.04"\nVERSION_CODENAME=noble\nUBUNTU_CODENAME=noble' "libqt6core6t64 6.4.2+dfsg-21.1build5"
WM=hyprland; native_ready; is $? 1 "Ubuntu 24.04 is refused"; says "too old for this shell" "and it is said why"

R26=$'ID=ubuntu\nVERSION_ID="26.04"\nVERSION_CODENAME=resolute\nUBUNTU_CODENAME=resolute'
release debian Ubuntu "$R26" $'libqt6core6t64 6.10.2+dfsg-3\nhyprland 0.53.3+ds-4\n'"$NEW"
WM=hyprland; native_ready; is "$?$WM" 0niri "Ubuntu 26.04, nothing asked for: niri instead of a Hyprland that is too old"
says "has Hyprland 0.53.3, and" "its version is said once"
WM=hyprland; WM_ARG=hyprland; native_ready; is $? 1 "Hyprland asked for: refused, nothing is chosen for you"
WM=hyprland+niri+mango; WM_ARG="$WM"; native_ready; is "$?$WM" 0niri+mango "all three: Hyprland is left out"
WM=both; WM_ARG=both; native_ready; is "$?$WM" 0niri "both: niri stays"
native_is_ubuntu; is $? 0 "Ubuntu gets the PPA"
native_can_go; is $? 1 "no Quickshell in any repository: it cannot go on"
printf 'quickshell 0.3.2\n' >>"$tmp/pkgs"
WM=niri; native_can_go; is $? 1 "Quickshell without niri, and only niri is wanted: neither"
WM=niri+mango; native_can_go; is $? 0 "with MangoWM too: it goes on"

release debian Debian $'ID=debian\nVERSION_ID="13"\nVERSION_CODENAME=trixie' $'libqt6core6t64 6.8.2+dfsg-9\nlibwayland-dev 1.23.1-3\nlibdrm-dev 2.4.124-2\nlibinput-dev 1.28.1-1\nlibxkbcommon-dev 1.7.0-2\nlibpixman-1-dev 0.44.0-3'
WM=mango; WM_ARG=mango; native_ready; is $? 1 "Debian 13 cannot build MangoWM: refused before anything is downloaded"
WM=niri+mango; WM_ARG="$WM"; native_ready; is "$?$WM" 0niri "with niri: MangoWM is left out"
WM=hyprland; WM_ARG=""; native_ready; is "$?$WM" 0niri "Debian 13 has no Hyprland: niri"
says "has no Hyprland, and" "and that is said"
is "$(dux_folder)" Debian_13 "the folder for Debian 13"
native_is_ubuntu; is $? 1 "Debian does not get the PPA"
printf 'ID=debian\nVERSION_CODENAME=forky\n' >"$OS_RELEASE"; is "$(dux_folder)" Debian_Testing "the folder for testing"
native_pick "libspa-0.2-bluetooth" "mangowm|mango" "nope|libdrm-dev" bash
is "${NATIVE_HAVE[*]}" "libdrm-dev bash" "the first name a repository has is taken"
is "${NATIVE_ABSENT[0]}/${NATIVE_ABSENT[1]}" "libspa-0.2-bluetooth/mangowm or mango" "what is nowhere is reported"
native_enough; is "$?$NATIVE_STOP" 11 "no Quickshell after the packages: the first install stops"
says "nothing in your home was changed" "and says that your home was left alone"
NATIVE_STOP=0; MODE=update; native_enough; is "$?$NATIVE_STOP" 00 "an update goes on"; MODE=install

release suse "openSUSE Tumbleweed" $'ID="opensuse-tumbleweed"\nVERSION_ID="20261227"' $'libQt6Core6 6.10.1-1\nhyprland 0.57.2-1.1\nquickshell 0.3.2'
WM=hyprland+niri+mango; WM_ARG="$WM"; native_ready; is "$?$WM" "0hyprland+niri+mango" "Tumbleweed takes all three"
is "$(dux_folder)" openSUSE_Tumbleweed "its folder"
native_pick "pkgconfig(gbm)" quickshell niri
is "${NATIVE_HAVE[*]}/${NATIVE_ABSENT[*]}" "pkgconfig(gbm) quickshell/niri" "zypper: names and what packages provide"
# sway and DriftWM (V10)
release debian Ubuntu "$R26" $'libqt6core6t64 6.10.2+dfsg-3\nhyprland 0.53.3+ds-4\nquickshell 0.3.2\nsway 1.11'
WM=hyprland+sway+drift; WM_ARG="$WM"; native_ready; is "$?$WM" 0sway+drift "a Hyprland that is too old is left out, sway and DriftWM stay"
WM=sway; native_can_go; is $? 0 "sway alone is enough to go on"
WM=drift; native_drift; says "DriftWM has its own repository" "DriftWM: its author's repository is added, and it is said"
says "DriftWM is missing" "and when that does not work, that is said too"
echo "driftwm 0.25.0" >>"$tmp/pkgs"; SAID=""; native_drift; case "$SAID" in *repository*) bad "a repository although there is a package" ;; *) ok "no repository where there is a package" ;; esac
ver_ge "2:1.30-1" 1.24 && ok "versions with an epoch" || bad epoch
ver_ge 0.9 0.55 && bad "0.9 is older than 0.55" || ok "0.9 is older than 0.55"

# the names it needs are the ones install.sh accepts, and every archive that is built from has its sum
PATH="/usr/bin:/bin"
grep -q "wlroots_$WLROOTS_VER.orig.tar.bz2" "$root/install/checksums.txt" && ok "the archive of wlroots has its checksum" || bad "checksum"
is "$(printf '%s\n' "$MANGO_REV" "$SCENEFX_REV" "$SWWW_REV" | grep -cxE '[0-9a-f]{40}')" 3 "the sources are pinned to whole commits"
printf '\n%d checks passed\n' "$n"
