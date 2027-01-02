#!/usr/bin/env bash
# The real installer on a real distribution: run as root in a fresh container with the project in /w (.github/workflows/distros.yml).
#   docker run --rm -v "$PWD:/w:ro" archlinux:latest bash /w/tests/distro-install.sh niri+sway
# It makes a user, lets install.sh do everything with its own hands (packages, builds, files), and then asks every program whether it
# is there and takes the config that was written for it.
# shellcheck disable=SC2016,SC2012
set -Eeuo pipefail
wm="${1:-niri}"; shift || true
say() { printf '\n==> %s\n' "$*"; }
say "a user with sudo, and what a container lacks"
if command -v pacman >/dev/null; then pacman -Sy --noconfirm --needed sudo git python findutils tar >/dev/null
elif command -v dnf >/dev/null; then dnf install -y -q sudo git python3 findutils tar procps-ng which >/dev/null
elif command -v apt-get >/dev/null; then export DEBIAN_FRONTEND=noninteractive; apt-get update -qq && apt-get install -y -qq sudo git python3 curl ca-certificates procps >/dev/null
elif command -v zypper >/dev/null; then
  # (the container has busybox in place of these, a real openSUSE does not)
  zypper --non-interactive --quiet install --force-resolution gawk diffutils >/dev/null
  zypper --non-interactive --quiet install sudo git python3 curl findutils tar gzip procps which >/dev/null
elif command -v xbps-install >/dev/null; then
  xbps-install -Syu xbps >/dev/null; xbps-install -Suy >/dev/null; xbps-install -y bash sudo git python3 curl findutils tar procps-ng shadow >/dev/null
  mkdir -p /run/runit/runsvdir/current; [ -e /var/service ] || ln -s /run/runit/runsvdir/current /var/service       # (as a booted Void has it)
fi
id tester >/dev/null 2>&1 || useradd -m -s /bin/bash tester
mkdir -p /etc/sudoers.d; echo 'tester ALL=(ALL) NOPASSWD: ALL' >/etc/sudoers.d/tester; [ ! -f /usr/etc/sudoers ] || sed -i 's/^Defaults targetpw/# &/; s/^ALL .*ALL=(ALL) ALL/# &/' /usr/etc/sudoers; chmod 440 /etc/sudoers.d/tester
cp -a /w /home/tester/shell; chown -R tester /home/tester/shell
run() { sudo -u tester -H env USER=tester LANG=C.UTF-8 TERM=xterm RICE_TUI=0 PATH="/home/tester/.local/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" "$@"; }
say "install.sh --wm=$wm"
rc=0; run bash -c 'cd ~/shell && RICE_LOG=/tmp/rice.log ./install.sh -y --classic --no-upgrade --wm='"$wm"' '"$*" 2>&1 | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | tr '\r' '\n' | grep -v '^ *$' | awk '!seen[$0]++' | tail -n 160 || rc=$?
[ "$rc" = 0 ] || { echo "install.sh ended with $rc"; tail -n 80 /tmp/rice.log; exit 1; }
# one more window manager later, as Settings > System > Other desktops does it. The folder is no git copy, like a package
if [ -n "${ADD:-}" ]; then
  rm -rf /home/tester/shell/.git
  for w in $ADD; do
    say "rice-update wm $w"
    run bash -c 'RICE_LOG=/tmp/rice-'"$w"'.log rice-update wm '"$w" </dev/null 2>&1 | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | tr '\r' '\n' | grep -v '^ *$' | awk '!seen[$0]++' | tail -n 60
    wm="$wm+$w"
  done
fi
say "what it left"
bad=0
need() { local p; if p="$(run bash -c "command -v $1")"; then echo "ok   $1  ($p)"; else echo "MISS $1"; bad=1; fi; }
takes() { local o; if o="$(run "$@" 2>&1)"; then echo "ok   $*"; else echo "BAD  $*"; printf '%s\n' "$o" | head -12; bad=1; fi; }
for c in qs matugen grim slurp wl-copy jq python3 rice-wm rice-settings; do need "$c"; done
{ run bash -c 'command -v awww || command -v swww' >/dev/null && echo "ok   the wallpaper daemon"; } || { echo "MISS awww or swww"; bad=1; }
{ run bash -c 'command -v hypridle || command -v swayidle' >/dev/null && echo "ok   idle timers"; } || { echo "MISS hypridle or swayidle"; bad=1; }
export XDG_RUNTIME_DIR=/tmp/rt; install -d -m 700 -o tester "$XDG_RUNTIME_DIR"
case "+$wm+" in *+hyprland+*|*+all+*|*+both+*) need Hyprland; takes Hyprland --version ;; esac
case "+$wm+" in *+niri+*|*+all+*|*+both+*) need niri; takes niri validate ;; esac
case "+$wm+" in *+mango+*|*+all+*) need mango; need mmsg; takes mango -c /home/tester/.config/mango/config.conf -p ;; esac
case "+$wm+" in *+sway+*|*+all+*) need sway; takes rice-sway check ;; esac
case "+$wm+" in *+drift+*|*+all+*) need driftwm; takes rice-drift check; takes driftwm --check-config ;; esac
takes /home/tester/.local/bin/rice-settings-rs --version
takes /home/tester/.local/bin/rice-check json
ls /usr/share/wayland-sessions 2>/dev/null | tr '\n' ' '; echo
grep -nE "^error|error:|rror: |ERROR|FAILED|could not|cannot find|No such file|No provider|nothing provides|ERROR:|No package|not found" /tmp/rice.log | grep -v dconf | tail -n 60 || true
grep -A14 "^Problem: 1" /tmp/rice.log | head -40 || true
if command -v rpm >/dev/null && command -v mango >/dev/null; then rpm -qi "$(rpm -qf "$(command -v mango)")" | grep -E "^(Name|Version|Vendor|Source)"; rpm -ql "$(rpm -qf "$(command -v mango)")" | head -20; command -v dnf >/dev/null && dnf -q provides "*/mmsg" 2>/dev/null | head -8 || true; fi
[ "$bad" = 0 ] || { echo; echo "the last lines of the log:"; grep -v "dconf\|^(Reading\|^$" /tmp/rice.log | tail -n 60; exit 1; }
say "a second run is quiet and changes nothing that matters"
run bash -c 'cd ~/shell && RICE_LOG=/tmp/rice2.log ./install.sh -y --classic --no-packages --update --pulled' 2>&1 | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | grep -E '✘|!|rror' | head -12 || true
say "fine"
