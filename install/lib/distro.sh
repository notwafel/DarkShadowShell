# shellcheck shell=bash
# shellcheck disable=SC2034
# Distro detection + what to install.

DISTRO_ID=linux; DISTRO_NAME=Linux; DISTRO_LIKE=
if [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  DISTRO_ID="${ID:-linux}"; DISTRO_NAME="${NAME:-Linux}"; DISTRO_LIKE="${ID_LIKE:-}"
fi
FAMILY=other
case " $DISTRO_ID $DISTRO_LIKE " in
  *" nixos "*) FAMILY=nixos ;;
  *" arch "*|*" archlinux "*|*" artix "*|*" cachyos "*|*" endeavouros "*|*" manjaro "*|*" garuda "*) FAMILY=arch ;;
  *" fedora "*|*" nobara "*|*" ultramarine "*) FAMILY=fedora ;;
  # V6.70: Gentoo and the distros built on it (Calculate, Redcore, Funtoo ...): Portage, install/gentoo.sh
  *" gentoo "*|*" funtoo "*|*" calculate "*|*" redcore "*) FAMILY=gentoo ;;
  # V9.7.1: Debian, Ubuntu and what is built on them (apt), openSUSE (zypper): install/native.sh
  *" ubuntu "*|*" debian "*) FAMILY=debian ;;
  # V10: Void Linux (xbps, runit): install/void.sh
  *" void "*) FAMILY=void ;;
  *" opensuse "*|*" suse "*|*" opensuse-tumbleweed "*) FAMILY=suse ;;
esac
# the flavour inside a family, for messages (CachyOS, EndeavourOS, Manjaro, Nobara, Bazzite ...)
DISTRO_FLAVOR="$DISTRO_ID"
case "$FAMILY" in arch|fedora|gentoo|debian|suse|void) : ;; *) DISTRO_FLAVOR="$FAMILY" ;; esac
# the init system: systemd, or (Artix, Void) OpenRC, runit, s6, dinit. Without systemd the installer turns services on
# with that init, installs Artix's service scripts (NAME-openrc ...), and the session starts PipeWire itself
INIT_SYS=other
if [ -d /run/systemd/system ]; then INIT_SYS=systemd
else
  case "$(cat /proc/1/comm 2>/dev/null)" in
    runit*) INIT_SYS=runit ;; dinit*) INIT_SYS=dinit ;; s6-svscan*) INIT_SYS=s6 ;;
    *) if [ -d /run/openrc ]; then INIT_SYS=openrc
       elif [ -d /run/runit ] || [ -d /etc/runit/sv ]; then INIT_SYS=runit
       elif [ -d /run/s6-rc ] || [ -d /etc/s6/sv ]; then INIT_SYS=s6
       elif [ -d /etc/dinit.d ]; then INIT_SYS=dinit; fi ;;
  esac
fi
# Artix: the service script packages for its init (networkmanager-openrc ...), the ones that exist are installed
ARTIX_SVC_PKGS=(elogind dbus networkmanager bluez power-profiles-daemon)
# the services turned on at boot without systemd (Bluetooth and power modes are turned on where they are installed)
ARTIX_SERVICES=(dbus elogind NetworkManager)

# the Hyprland config is Lua, which needs Hyprland 0.55 or newer
HYPR_MIN_MAJOR=0; HYPR_MIN_MINOR=55
# Fedora Atomic (Bazzite, Silverblue, Kinoite...): packages are layered with rpm-ostree, not dnf
FEDORA_ATOMIC=0
if [ "$FAMILY" = fedora ] && [ -e "${OSTREE_BOOTED:-/run/ostree-booted}" ]; then FEDORA_ATOMIC=1; fi

# Arch packages, grouped so the installer can explain what it is doing.
PKG_DESKTOP=(hyprland hyprlock hypridle xdg-desktop-portal-hyprland xdg-desktop-portal-gtk hyprpolkitagent qt5-wayland qt6-wayland)
PKG_SHELL=(quickshell qt6-multimedia qt6-svg awww cava kitty fish fastfetch nautilus matugen)
PKG_TOOLS=(wf-recorder grim slurp wl-clipboard cliphist wtype libnotify xdg-user-dirs jq curl python playerctl brightnessctl pamixer
           imagemagick ffmpeg mpvpaper zenity networkmanager bluez bluez-utils pipewire pipewire-pulse pipewire-audio wireplumber
           pavucontrol gnome-calendar hyprsunset upower power-profiles-daemon udisks2 pciutils)
PKG_FONTS=(ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols noto-fonts noto-fonts-emoji inter-font)
# adwaita-cursors: a cursor from the repositories, so there is always one (Bibata is in the AUR; without an
# AUR helper it is downloaded from GitHub)
PKG_LOOK=(papirus-icon-theme adw-gtk-theme adwaita-cursors bibata-cursor-theme-bin)
ARCH_PKGS=("${PKG_DESKTOP[@]}" "${PKG_SHELL[@]}" "${PKG_TOOLS[@]}" "${PKG_FONTS[@]}" "${PKG_LOOK[@]}")
# AUR packages the shell cannot work without (on Arch versions that do not have them in the repositories):
# yay is built for these by itself (mpvpaper: live wallpapers). The others (the Bibata cursor ...) are skipped without an AUR helper:
# the installer downloads the cursor from GitHub instead.
AUR_NEEDED=(quickshell awww matugen niri xwayland-satellite mpvpaper driftwm)

# what older versions installed and the shell does not use any more (V8.00): the installer never takes a package away by
# itself, it says so at the end when one of them is still there
OLD_PKGS=(waybar swaync cmatrix peaclock SwayNotificationCenter gui-apps/waybar gui-apps/swaync app-misc/cmatrix)

# programs the desktop needs at runtime (shown at the end if something is missing)
NEED_CMDS=(Hyprland hyprlock hypridle qs awww matugen cava jq python3 grim slurp wl-copy wf-recorder notify-send)

# niri: the scrollable-tiling window manager. The shell runs on it as on Hyprland (install.sh asks which one:
# Hyprland, niri or both). xwayland-satellite runs X11 apps there; the GNOME portal gives screen sharing.
# hyprlock, hypridle and hyprpolkitagent stay: the lock screen, the idle timers and password prompts use them on niri too.
# gammastep is the night light there (hyprsunset needs Hyprland).
PKG_NIRI=(niri xwayland-satellite xdg-desktop-portal-gnome gammastep)
FPKG_NIRI=(niri xwayland-satellite xdg-desktop-portal-gnome gammastep)
# the newest niri for Fedora (blur needs niri 26.04): the COPR of niri's author, next to Fedora's own package
FEDORA_NIRI_COPR=yalter/niri

# MangoWM (V9.7.1): small, with its own blur, rounded corners and animations; its tags are the workspaces. wlr-randr sets the
# screens there, the wlr portal gives screen sharing. Its options have the names used here since 0.18.
MANGO_MIN=0.18
PKG_MANGO=(mangowm xorg-xwayland wlr-randr xdg-desktop-portal-wlr gammastep)
# sway (V10): the calm classic. Plain sway has no blur and no rounded corners, the shell then draws its panels solid; SwayFX (Void
# has it, the AUR too) has both. What you have already, sway or SwayFX, stays.
PKG_SWAY=(sway xorg-xwayland wlr-randr xdg-desktop-portal-wlr gammastep)
FPKG_SWAY=(sway xorg-x11-server-Xwayland wlr-randr xdg-desktop-portal-wlr gammastep)
# DriftWM (V10): one endless canvas. Arch: the AUR; Debian, Ubuntu, openSUSE: its author's repository; elsewhere install/build.sh
PKG_DRIFT=(driftwm xwayland-satellite wlr-randr xdg-desktop-portal-wlr gammastep)
FPKG_DRIFT=(xwayland-satellite wlr-randr xdg-desktop-portal-wlr gammastep)
FPKG_MANGO=("mango|mangowm|mangowc" xorg-x11-server-Xwayland wlr-randr xdg-desktop-portal-wlr gammastep)

# Fedora packages (dnf). Hyprland, its tools and Quickshell come from the nett00n/hyprland COPR (the newest
# Hyprland, needed for the Lua config); awww from scottames/awww. Nerd Font icons and the Bibata cursor are not
# in Fedora: rice-fonts and the installer download them.
# "a|b": the first of these names your Fedora has (package names that changed between Fedora releases).
# Quickshell: errornointernet/quickshell is the COPR the Quickshell docs point to (nett00n/hyprland has it too).
# matugen is in Fedora 44 and newer; on older ones the installer downloads it from its GitHub releases.
FEDORA_COPRS=(nett00n/hyprland errornointernet/quickshell scottames/awww)
FPKG_DESKTOP=(hyprland hyprlock hypridle hyprsunset hyprpolkitagent xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
              qt5-qtwayland qt6-qtwayland)
FPKG_SHELL=(quickshell qt6-qtmultimedia qt6-qtsvg "awww|swww" cava kitty fish fastfetch nautilus matugen)
FPKG_TOOLS=(wf-recorder grim slurp wl-clipboard cliphist wtype libnotify xdg-user-dirs jq curl python3 playerctl brightnessctl pamixer
            ImageMagick "ffmpeg-free|ffmpeg" mpvpaper zenity NetworkManager bluez pipewire pipewire-pulseaudio wireplumber
            pavucontrol gnome-calendar upower power-profiles-daemon udisks2 pciutils tar xz unzip)
FPKG_FONTS=(rsms-inter-fonts google-noto-sans-fonts google-noto-emoji-fonts)
FPKG_LOOK=(papirus-icon-theme adw-gtk3-theme adwaita-cursor-theme)
FEDORA_PKGS=("${FPKG_DESKTOP[@]}" "${FPKG_SHELL[@]}" "${FPKG_TOOLS[@]}" "${FPKG_FONTS[@]}" "${FPKG_LOOK[@]}")


# V9.7.1: Debian and Ubuntu (apt), names of Ubuntu 26.04 and newer, Debian 13 and newer. What a release does not have is said and
# left out. Quickshell, niri: from the release, else from the repository of Dux Labs (install/native.sh says when it is added).
# The wallpaper daemon and MangoWM have no package there: install/build.sh builds them.
DPKG_DESKTOP=(hyprland "hyprlock|swaylock" "hypridle|swayidle" hyprsunset xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
              "hyprpolkitagent|policykit-1-gnome|mate-polkit" qt6-wayland qtwayland5 xwayland polkitd pkexec dbus-user-session "dbus-bin|dbus" libgl1-mesa-dri libegl-mesa0 libgles2)
DPKG_SHELL=(quickshell qml6-module-qtmultimedia qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtquick-effects qml6-module-qtquick-shapes
            qml6-module-qt-labs-folderlistmodel qt6-svg-plugins qt6-image-formats-plugins cava kitty fish fastfetch nautilus)
DPKG_TOOLS=(wf-recorder grim slurp wl-clipboard cliphist wtype libnotify-bin xdg-user-dirs xdg-utils jq curl git python3 python3-pil playerctl brightnessctl
            pamixer imagemagick ffmpeg mpvpaper zenity network-manager bluez pipewire pipewire-pulse pipewire-alsa "libspa-0.2-bluetooth" wireplumber
            pavucontrol gnome-calendar upower power-profiles-daemon udisks2 pciutils procps psmisc util-linux tar xz-utils bzip2 unzip gammastep)
DPKG_FONTS=(fonts-inter fonts-jetbrains-mono fonts-noto-core fonts-noto-color-emoji "fonts-nerd-symbols|fonts-dejavu-core")
DPKG_LOOK=(papirus-icon-theme adwaita-icon-theme gnome-themes-extra bibata-cursor-theme)
DEBIAN_PKGS=("${DPKG_DESKTOP[@]}" "${DPKG_SHELL[@]}" "${DPKG_TOOLS[@]}" "${DPKG_FONTS[@]}" "${DPKG_LOOK[@]}")
DPKG_NIRI=(niri xwayland-satellite xdg-desktop-portal-gnome)
DPKG_MANGO=("mangowm|mango" xwayland wlr-randr xdg-desktop-portal-wlr)
DPKG_SWAY=(sway xwayland wlr-randr xdg-desktop-portal-wlr)
DPKG_DRIFT=(xwayland-satellite wlr-randr wlopm xdg-desktop-portal-wlr)

# openSUSE (zypper), names of Tumbleweed
SPKG_DESKTOP=(hyprland "hyprlock|swaylock" "hypridle|swayidle" hyprsunset hyprpolkitagent xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
              "qt6-wayland|qt6-wayland-client" libqt5-qtwayland xwayland)
SPKG_SHELL=(quickshell qt6-multimedia-imports "qt6-declarative-imports" "libQt6Svg6|qt6-svg" qt6-imageformats "awww|swww" cava kitty fish fastfetch nautilus matugen)
SPKG_TOOLS=(wf-recorder grim slurp wl-clipboard cliphist wtype "libnotify-tools|libnotify4" xdg-user-dirs xdg-utils jq curl git python3
            "python313-Pillow|python314-Pillow|python3-Pillow" playerctl brightnessctl pamixer ImageMagick "ffmpeg-8|ffmpeg-7|ffmpeg" mpvpaper zenity
            NetworkManager bluez pipewire pipewire-pulseaudio wireplumber pavucontrol gnome-calendar upower power-profiles-daemon udisks2 pciutils
            procps psmisc util-linux tar xz bzip2 unzip gammastep)
SPKG_FONTS=(inter-fonts jetbrains-mono-fonts "google-noto-sans-fonts|noto-sans-fonts" "google-noto-coloremoji-fonts|noto-coloremoji-fonts")
SPKG_LOOK=(papirus-icon-theme adwaita-icon-theme)
SUSE_PKGS=("${SPKG_DESKTOP[@]}" "${SPKG_SHELL[@]}" "${SPKG_TOOLS[@]}" "${SPKG_FONTS[@]}" "${SPKG_LOOK[@]}")
SPKG_NIRI=(niri xwayland-satellite xdg-desktop-portal-gnome)
SPKG_MANGO=("mangowm|mango" xwayland wlr-randr xdg-desktop-portal-wlr)
SPKG_SWAY=(sway xwayland wlr-randr xdg-desktop-portal-wlr)
SPKG_DRIFT=(xwayland-satellite wlr-randr wlopm xdg-desktop-portal-wlr)

# V10: Void Linux (xbps), names of the current repository. Everything is in it but Hyprland and its tools (install/void.sh says where
# those come from). swayidle does what hypridle does, swaylock stands behind the shell's own lock screen; elogind gives the seat
VPKG_DESKTOP=(xdg-desktop-portal xdg-desktop-portal-gtk polkit polkit-gnome elogind dbus mesa-dri qt6-wayland qt5-wayland xorg-server-xwayland swayidle swaylock)
VPKG_SHELL=(quickshell qt6-declarative qt6-multimedia qt6-svg qt6-imageformats awww cava kitty fish-shell fastfetch nautilus matugen)
VPKG_TOOLS=(wf-recorder grim slurp wl-clipboard cliphist wtype libnotify xdg-user-dirs xdg-utils jq curl git python3 python3-Pillow playerctl brightnessctl
            pamixer ImageMagick ffmpeg mpvpaper zenity NetworkManager bluez pipewire alsa-pipewire libspa-bluetooth wireplumber wireplumber-elogind
            pavucontrol gnome-calendar upower power-profiles-daemon udisks2 pciutils procps-ng psmisc util-linux tar xz bzip2 unzip gammastep)
VPKG_FONTS=(font-inter noto-fonts-ttf noto-fonts-emoji nerd-fonts-symbols-ttf)
VPKG_LOOK=(papirus-icon-theme adwaita-icon-theme gnome-themes-extra)
VOID_PKGS=("${VPKG_DESKTOP[@]}" "${VPKG_SHELL[@]}" "${VPKG_TOOLS[@]}" "${VPKG_FONTS[@]}" "${VPKG_LOOK[@]}")
VPKG_HYPR=(hyprland hyprlock hypridle hyprsunset hyprpolkitagent xdg-desktop-portal-hyprland)
VPKG_NIRI=(niri xwayland-satellite xdg-desktop-portal-gnome)
VPKG_MANGO=("mangowc|mangowm" wlr-randr xdg-desktop-portal-wlr)
VPKG_SWAY=("swayfx|sway" wlr-randr xdg-desktop-portal-wlr)
VPKG_DRIFT=(xwayland-satellite wlr-randr wlopm xdg-desktop-portal-wlr)


# V6.83: the extras. The shell runs without each of these; "Choose what to install" (or --skip=, --minimal) leaves
# them out, and an update remembers it (~/.config/rice/skip, one name per line).
# NAME|label|what it is|Arch packages|Fedora packages|Gentoo packages|commands|config folders
EXTRAS=(
  "kitty|Kitty terminal|keep another terminal (foot, alacritty ...) if you leave it out|kitty|kitty|x11-terms/kitty||kitty"
  "fish|Fish shell|the terminal configs are made for it|fish|fish|app-shells/fish||fish"
  "nautilus|Nautilus|the shell has its own Files app|nautilus|nautilus|gnome-base/nautilus||"
  "fastfetch|Fastfetch|system info in the terminal|fastfetch|fastfetch|app-misc/fastfetch||fastfetch"
  "cava|Cava|the audio visualizer of the bar and widgets|cava|cava|media-sound/cava|cava|"
  "calendar|GNOME Calendar|the calendar app the clock opens|gnome-calendar|gnome-calendar|gnome-extra/gnome-calendar||"
  "pavucontrol|Pavucontrol|the volume mixer window|pavucontrol|pavucontrol|media-sound/pavucontrol||"
  "mpvpaper|Live wallpapers|video wallpapers (mpvpaper)|mpvpaper|mpvpaper|gui-apps/mpvpaper||"
)
extra_field() { local IFS='|' a; read -r -a a <<<"$1"; printf '%s' "${a[$2]:-}"; }
# drop_extras NAME...: the packages, commands and config folders of these extras are left out
SKIP_CONF=()
drop_extras() {
  local e n x drop=() keep p alt hit
  for e in "${EXTRAS[@]}"; do
    n="$(extra_field "$e" 0)"
    for x in "$@"; do [ "$x" = "$n" ] || continue
      # shellcheck disable=SC2207
      drop+=($(extra_field "$e" 3) $(extra_field "$e" 4) $(extra_field "$e" 5) $(extra_field "$e" 6))
      # shellcheck disable=SC2207
      SKIP_CONF+=($(extra_field "$e" 7))
    done
  done
  [ "${#drop[@]}" -gt 0 ] || return 0
  _in_drop() { local d; for d in "${drop[@]}"; do [ "$1" = "$d" ] && return 0; done; return 1; }
  keep=(); for p in "${ARCH_PKGS[@]}"; do _in_drop "$p" || keep+=("$p"); done; ARCH_PKGS=("${keep[@]}")
  keep=(); for p in "${FEDORA_PKGS[@]}"; do hit=0; IFS='|' read -r -a alt <<<"$p"; for x in "${alt[@]}"; do _in_drop "$x" && hit=1; done; [ "$hit" = 1 ] || keep+=("$p"); done; FEDORA_PKGS=("${keep[@]}")
  keep=(); for p in "${DEBIAN_PKGS[@]}"; do _in_drop "$p" || keep+=("$p"); done; DEBIAN_PKGS=("${keep[@]}")
  keep=(); for p in "${SUSE_PKGS[@]}"; do _in_drop "$p" || keep+=("$p"); done; SUSE_PKGS=("${keep[@]}")
  [ "${#VOID_PKGS[@]}" = 0 ] || { keep=(); for p in "${VOID_PKGS[@]}"; do _in_drop "${p%-shell}" || keep+=("$p"); done; VOID_PKGS=("${keep[@]}"); }      # (fish is fish-shell there)
  keep=(); for p in "${NEED_CMDS[@]}"; do _in_drop "$p" || keep+=("$p"); done; NEED_CMDS=("${keep[@]}")
  GENTOO_DROP=("${drop[@]}")
  return 0
}
GENTOO_DROP=()
skip_conf() { local c; for c in "${SKIP_CONF[@]}"; do [ "$1" = "$c" ] && return 0; done; return 1; }
