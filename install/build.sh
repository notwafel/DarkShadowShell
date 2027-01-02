#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2034,SC2015
# V9.7.1: the programs some distributions have no package for, built here from their pinned sources.
#
#   bash install/build.sh mango    MangoWM with the wlroots and scenefx it needs, in its own folder (/opt/rice-mango);
#                                  mango, mmsg and mangonag are linked into /usr/local/bin, and "Mango" is on the login screen
#   bash install/build.sh swww     the wallpaper daemon (awww by its older name), in ~/.local/bin
#   bash install/build.sh drift    DriftWM (V10), in its own folder (/opt/rice-drift), linked the same way
#   bash install/build.sh remove   takes MangoWM and DriftWM built here off again
#
# install.sh runs this on Debian, Ubuntu, openSUSE, Fedora, Void and Gentoo when your repositories have no such package. Everything is
# built in a temporary folder as you; sudo is used only to copy the finished files. The versions are pinned: git
# checks the commit, a downloaded archive is checked against install/checksums.txt.
#
# Why its own wlroots: scenefx (the blur and the rounded corners) replaces parts of wlroots while it runs. Ubuntu
# builds its wlroots so that nothing can be replaced (-Bsymbolic-functions): with that one MangoWM crashes at the first
# bar. And no other program on your system gets a different wlroots this way.

MANGO_VER=0.19.22;   MANGO_REV=726a407768458af50c4f9c7e0c546375ac0574f0
SCENEFX_VER=0.5;     SCENEFX_REV=37ccd723bef49e6891156ffafce8f549f01446cc
WLROOTS_VER=0.20.2
SWWW_VER=0.11.2;     SWWW_REV=a2864804e48533f4c70c63930d8cb24b394288ec
# (0.11 wants Rust 1.89; Debian 13 has 1.85, which is enough for this one)
SWWW_OLD=0.10.3;     SWWW_OLD_REV=44d3cdf82669c2bd7ea31cee3c158a838df1b5e4
DRIFT_VER=0.25.0;    DRIFT_REV=d33e10e5e67dcd880721308f9aefeff2fb6ff7dd
MANGO_PREFIX="${MANGO_PREFIX:-/opt/rice-mango}"
DRIFT_PREFIX="${DRIFT_PREFIX:-/opt/rice-drift}"

BUILD_SELF="${BASH_SOURCE[0]}"
if [ "$BUILD_SELF" = "$0" ]; then
  set -Euo pipefail
  ROOT="$(cd "$(dirname "$BUILD_SELF")/.." && pwd)"
  # shellcheck source=install/lib/ui.sh
  . "$ROOT/install/lib/ui.sh"
  # shellcheck source=install/lib/secure.sh
  . "$ROOT/install/lib/secure.sh"
  if [ "$(id -u)" = 0 ]; then sudo() { "$@"; }; fi
fi

# git_pinned URL REV DEST: exactly this commit and nothing else (its name is the checksum of its contents)
git_pinned() {
  local url="$1" rev="$2" dst="$3"
  mkdir -p "$dst" && git -C "$dst" init -q &&
    git -C "$dst" fetch -q --depth 1 "$url" "$rev" && git -C "$dst" checkout -q FETCH_HEAD &&
    [ "$(git -C "$dst" rev-parse HEAD)" = "$rev" ]
}

# wlroots 0.20: the archive of Ubuntu's own source package (the release as its authors made it)
wlroots_source() {
  local d="$1" n="wlroots_$WLROOTS_VER.orig.tar.bz2" u
  for u in "http://archive.ubuntu.com/ubuntu/pool/universe/w/wlroots/$n" "https://deb.debian.org/debian/pool/main/w/wlroots/$n"; do
    fetch_verified "$u" "$d/$n" "$n" && extract_verified "$d/$n" "$d" && return 0
  done
  return 1
}

build_mango() {
  local d s="$MANGO_PREFIX" stage rc=0
  d="$(mktemp -d "${TMPDIR:-/tmp}/rice-mango-XXXXXX")" || return 1
  stage="$d/stage"
  (
    # (every step says "|| exit 1" itself: set -e does nothing in here when the caller asks how it went)
    export DESTDIR="$stage"
    pc() { sed -i "s|^prefix=.*|prefix=$stage$s|" "$stage$s"/lib/pkgconfig/*.pc; }
    # a part finds the ones before it in the stage folder
    export PKG_CONFIG_PATH="$stage$s/lib/pkgconfig"
    part() { # part DIR [meson options]
      cd "$1" || return 1; shift
      meson setup build --prefix="$s" --libdir=lib --buildtype=release \
        "-Dc_link_args=-Wl,-rpath,$s/lib -Wl,-rpath-link,$stage$s/lib" "$@" && ninja -C build install && pc
    }
    echo "== wlroots $WLROOTS_VER"
    wlroots_source "$d" || exit 1
    part "$d/wlroots-$WLROOTS_VER" -Dwerror=false -Dexamples=false -Dxwayland=enabled -Dbackends=drm,libinput -Dsession=enabled -Drenderers=gles2 || exit 1
    echo "== scenefx $SCENEFX_VER"
    if [ -n "${RICE_SCENEFX_SRC:-}" ]; then cp -r "$RICE_SCENEFX_SRC" "$d/scenefx" && rm -rf "$d/scenefx/build" "$d/scenefx/b" || exit 1
    else git_pinned https://github.com/wlrfx/scenefx "$SCENEFX_REV" "$d/scenefx" || exit 1; fi
    part "$d/scenefx" -Dwerror=false -Dexamples=false || exit 1
    echo "== mango $MANGO_VER"
    git_pinned https://github.com/mangowm/mango "$MANGO_REV" "$d/mango" || exit 1
    part "$d/mango" -Dsysconfdir=/etc -Dxwayland=enabled || exit 1
    test -x "$stage$s/bin/mango" && test -x "$stage$s/bin/mmsg" || exit 1
  ) || rc=1
  [ "$rc" = 0 ] || { rm -rf "$d"; return 1; }
  # its own example config: what MangoWM starts with when you have none (without any there would be no keys at all)
  [ -e /etc/mango/config.conf ] || { sudo mkdir -p /etc/mango && sudo cp "$stage/etc/mango/config.conf" /etc/mango/ 2>/dev/null; }
  # what is not needed to run it
  rm -rf "$stage$s/include" "$stage$s/lib/pkgconfig" "${stage:?}/etc"
  sudo rm -rf "$s" && sudo mkdir -p "$s" /usr/local/bin /usr/share/wayland-sessions &&
    sudo cp -r "$stage$s/." "$s/" && sudo chown -R root:root "$s" || { rm -rf "$d"; return 1; }
  local b
  for b in mango mmsg mangonag; do [ -e "$s/bin/$b" ] && sudo ln -sfn "$s/bin/$b" "/usr/local/bin/$b"; done
  printf '%s\n' '[Desktop Entry]' 'Name=Mango' 'Comment=MangoWM, a Wayland compositor' 'Exec=/usr/local/bin/mango' \
    'Type=Application' 'DesktopNames=mango;wlroots' 'X-Rice=built' | sudo tee /usr/share/wayland-sessions/mango.desktop >/dev/null
  if [ -f "$s/share/xdg-desktop-portal/mango-portals.conf" ]; then
    sudo mkdir -p /usr/share/xdg-desktop-portal && sudo cp "$s/share/xdg-desktop-portal/mango-portals.conf" /usr/share/xdg-desktop-portal/
  fi
  echo "$MANGO_VER" | sudo tee "$s/version" >/dev/null
  rm -rf "$d"
  # it has to start: every library found
  /usr/local/bin/mango -v
}

# the MangoWM built here is there and is this version
mango_built() { [ "$(cat "$MANGO_PREFIX/version" 2>/dev/null)" = "$MANGO_VER" ]; }

remove_mango() {
  local b
  [ -d "$MANGO_PREFIX" ] || return 0
  for b in mango mmsg mangonag; do [ "$(readlink "/usr/local/bin/$b" 2>/dev/null)" = "$MANGO_PREFIX/bin/$b" ] && sudo rm -f "/usr/local/bin/$b"; done
  grep -qs "^X-Rice=built" /usr/share/wayland-sessions/mango.desktop && sudo rm -f /usr/share/wayland-sessions/mango.desktop
  [ "$MANGO_PREFIX" = /opt/rice-mango ] && sudo rm -rf /opt/rice-mango /usr/share/xdg-desktop-portal/mango-portals.conf
  return 0
}

# DriftWM: one program in Rust (1.88 or newer); three to ten minutes
build_drift() {
  local d s="$DRIFT_PREFIX"
  rust_has 1.88 || { echo "Rust 1.88 or newer is needed (here: $(rust_cargo --version 2>/dev/null || echo none))"; return 1; }
  d="$(mktemp -d "${TMPDIR:-/tmp}/rice-drift-XXXXXX")" || return 1
  echo "== DriftWM $DRIFT_VER"
  git_pinned "${RICE_DRIFT_SRC:-https://github.com/malbiruk/driftwm}" "$DRIFT_REV" "$d/drift" &&
    (cd "$d/drift" && CARGO_HOME="${RICE_CARGO_HOME:-$d/cargo}" CARGO_TARGET_DIR="$d/target" rust_cargo build --release --locked) &&
    test -x "$d/target/release/driftwm" || { rm -rf "$d"; return 1; }
  sudo rm -rf "$s" && sudo install -D -m 755 "$d/target/release/driftwm" "$s/bin/driftwm" && sudo install -D -m 755 "$d/drift/resources/driftwm-session" "$s/bin/driftwm-session" &&
    sudo mkdir -p /usr/local/bin /usr/share/wayland-sessions /usr/share/xdg-desktop-portal /etc/systemd/user || { rm -rf "$d"; return 1; }
  local b; for b in driftwm driftwm-session; do sudo ln -sfn "$s/bin/$b" "/usr/local/bin/$b"; done
  { sed "s|^Exec=.*|Exec=/usr/local/bin/driftwm-session|" "$d/drift/resources/driftwm.desktop"; echo "X-Rice=built"; } | sudo tee /usr/share/wayland-sessions/driftwm.desktop >/dev/null
  sudo cp "$d/drift/resources/driftwm-portals.conf" /usr/share/xdg-desktop-portal/
  if command -v systemctl >/dev/null 2>&1; then
    sed "s|^ExecStart=driftwm|ExecStart=/usr/local/bin/driftwm|" "$d/drift/resources/driftwm.service" | sudo tee /etc/systemd/user/driftwm.service >/dev/null
    sudo cp "$d/drift/resources/driftwm-shutdown.target" /etc/systemd/user/
  fi
  echo "$DRIFT_VER" | sudo tee "$s/version" >/dev/null
  rm -rf "$d"
  /usr/local/bin/driftwm --version
}
drift_built() { [ "$(cat "$DRIFT_PREFIX/version" 2>/dev/null)" = "$DRIFT_VER" ]; }
remove_drift() {
  local b
  [ -d "$DRIFT_PREFIX" ] || return 0
  for b in driftwm driftwm-session; do [ "$(readlink "/usr/local/bin/$b" 2>/dev/null)" = "$DRIFT_PREFIX/bin/$b" ] && sudo rm -f "/usr/local/bin/$b"; done
  grep -qs "^X-Rice=built" /usr/share/wayland-sessions/driftwm.desktop && sudo rm -f /usr/share/wayland-sessions/driftwm.desktop /etc/systemd/user/driftwm.service /etc/systemd/user/driftwm-shutdown.target
  [ "$DRIFT_PREFIX" = /opt/rice-drift ] && sudo rm -rf /opt/rice-drift /usr/share/xdg-desktop-portal/driftwm-portals.conf
  return 0
}

# the wallpaper daemon: awww was called swww until 0.11; the shell speaks to both. Rust, about two minutes
# Ubuntu and Debian put a second, newer Rust next to their own under its number (cargo-1.91): the newest there is
rust_cargo() {
  local c n; c="$(compgen -c cargo-1. | grep -xE 'cargo-1\.[0-9]+' | sort -V | tail -1)"; n="${c#cargo-}"
  if [ -n "$c" ] && command -v "rustc-$n" >/dev/null 2>&1; then RUSTC="$(command -v "rustc-$n")" "$c" "$@"
  else cargo "$@"; fi
}
rust_has() { local r; r="$(rust_cargo --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)"; [ -n "$r" ] && [ "$(printf '%s\n%s\n' "$1" "$r" | sort -V | head -1)" = "$1" ]; }
build_swww() {
  local d b rev="$SWWW_REV"
  rust_has 1.89 || { rev="$SWWW_OLD_REV"; echo "Rust here is older than 1.89: swww $SWWW_OLD"; }
  d="$(mktemp -d "${TMPDIR:-/tmp}/rice-swww-XXXXXX")" || return 1
  # its protocol reader stops at attributes newer Wayland files have (frozen, deprecated-since): it is pointed at a copy
  # without them
  local wl pc; wl="$(pkg-config --variable=pkgdatadir wayland-client 2>/dev/null)/wayland.xml"
  pc="$(pkg-config --variable=pcfiledir wayland-client 2>/dev/null)/wayland-client.pc"
  mkdir -p "$d/wl" && sed -E 's/ (frozen|deprecated-since)="[a-z0-9]*"//g' "$wl" >"$d/wl/wayland.xml" &&
    sed "s|^pkgdatadir=.*|pkgdatadir=$d/wl|" "$pc" >"$d/wl/wayland-client.pc" || { rm -rf "$d"; return 1; }
  if git_pinned https://github.com/LGFae/swww "$rev" "$d/swww" &&
     (cd "$d/swww" && PKG_CONFIG_PATH="$d/wl" CARGO_HOME="$d/cargo" rust_cargo build --release --locked); then
    mkdir -p "$HOME/.local/bin"
    for b in swww swww-daemon; do
      install -m 755 "$d/swww/target/release/$b" "$HOME/.local/bin/$b" || { rm -rf "$d"; return 1; }
      ln -sfn "$b" "$HOME/.local/bin/a${b#s}"            # by its new name too: awww, awww-daemon
    done
    rm -rf "$d"
    "$HOME/.local/bin/swww" --version
  else
    rm -rf "$d"; return 1
  fi
}

# what a build needs, by package manager ("a|b": the first name your repositories have)
BUILD_MANGO_APT=(meson ninja-build gcc "pkgconf|pkg-config" git ca-certificates bzip2 libwayland-dev wayland-protocols libdrm-dev libgbm-dev
                 libegl-dev libgles-dev libinput-dev libudev-dev libseat-dev libdisplay-info-dev libliftoff-dev hwdata libpixman-1-dev
                 libxkbcommon-dev liblcms2-dev libpcre2-dev libpango1.0-dev libcjson-dev xwayland libxcb1-dev libxcb-composite0-dev
                 libxcb-ewmh-dev libxcb-icccm4-dev libxcb-randr0-dev libxcb-render0-dev libxcb-res0-dev libxcb-shm0-dev libxcb-xfixes0-dev
                 libxcb-xinput-dev libxcb-errors-dev)
# (zypper finds these by what a package provides: no names to guess)
BUILD_MANGO_ZYPPER=(meson ninja gcc git bzip2 xwayland)
for _x in wayland-server wayland-client wayland-protocols libdrm gbm egl glesv2 libinput libudev libseat libdisplay-info libliftoff hwdata pixman-1 \
          xkbcommon lcms2 libpcre2-8 pangocairo libcjson xwayland xcb xcb-composite xcb-ewmh xcb-icccm xcb-randr xcb-render xcb-res xcb-shm xcb-xfixes \
          xcb-xinput xcb-errors; do BUILD_MANGO_ZYPPER+=("pkgconfig($_x)"); done
unset _x
BUILD_SWWW_APT=("cargo-1.91|cargo-1.93|cargo-1.89|cargo" "rustc-1.91|rustc-1.93|rustc-1.89|rustc" gcc git ca-certificates "pkgconf|pkg-config" liblz4-dev libwayland-dev wayland-protocols)
BUILD_SWWW_ZYPPER=(cargo rust gcc git "pkgconfig(liblz4)" "pkgconfig(wayland-client)" "pkgconfig(wayland-protocols)")

BUILD_DRIFT_DNF=(git make gcc cargo rust pkgconf-pkg-config libseat-devel libdisplay-info-devel libinput-devel mesa-libgbm-devel libxkbcommon-devel wayland-devel systemd-devel)
BUILD_DRIFT_PACMAN=(git base-devel rust seatd libdisplay-info libinput mesa libxkbcommon wayland systemd-libs)
BUILD_DRIFT_XBPS=(git make gcc cargo rust pkg-config libseat-devel libdisplay-info-devel libinput-devel libgbm-devel libxkbcommon-devel wayland-devel eudev-libudev-devel)
BUILD_DRIFT_EMERGE=("dev-lang/rust-bin|dev-lang/rust" dev-vcs/git sys-auth/seatd media-libs/libdisplay-info dev-libs/libinput media-libs/mesa x11-libs/libxkbcommon dev-libs/wayland)

if [ "$BUILD_SELF" = "$0" ]; then
  case "${1:-}" in
    mango) build_mango && ok "MangoWM $MANGO_VER is in $MANGO_PREFIX" || { fail "MangoWM could not be built"; exit 1; } ;;
    swww) build_swww && ok "swww is in ~/.local/bin" || { fail "swww could not be built"; exit 1; } ;;
    drift) build_drift && ok "DriftWM $DRIFT_VER is in $DRIFT_PREFIX" || { fail "DriftWM could not be built"; exit 1; } ;;
    remove) remove_mango && remove_drift && ok "What was built here is gone" ;;
    *) sed -n '2,21p' "$BUILD_SELF" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
fi
