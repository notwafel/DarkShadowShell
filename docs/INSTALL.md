# Installation

## Arch Linux (and CachyOS, EndeavourOS, Garuda)
```bash
git clone https://github.com/shadowww-dev/DarkShadowShell && cd DarkShadowShell
./install.sh
```
The installer runs `sudo pacman -S --needed` for packages found in the repos and uses `paru` or `yay` for the rest (for example `quickshell`, `awww`). Without an AUR helper it prints the list for you to install.

CachyOS works the same way: its repositories are used and `paru`, which CachyOS ships, installs the AUR packages. Manjaro holds packages back, so its Hyprland can be older than 0.55 (the config needs 0.55); the installer tells you at the end.

## Artix Linux (OpenRC, runit, s6, dinit)
Same commands as Arch. Without systemd the installer also:
- turns on Arch's `[extra]` repository (`artix-archlinux-support`) when Hyprland is not in Artix's own repositories
- installs Artix's service scripts for your init (`networkmanager-openrc`, `bluez-openrc` ...) and turns on D-Bus, elogind, NetworkManager, Bluetooth and power modes
- adds the login sessions **Hyprland (DarkShadow)** and **niri (DarkShadow)**, which start with their own D-Bus. Pick one of them on the login screen; from a text console run `dbus-run-session Hyprland`

PipeWire and the password prompt agent are started by the shell itself at login (`rice-sys session`). With an NVIDIA card add `nvidia-drm.modeset=1` to the kernel command line first.

## Fedora (and Nobara)
```bash
sudo dnf install -y git
git clone https://github.com/shadowww-dev/DarkShadowShell && cd DarkShadowShell
./install.sh
```
Hyprland, its tools and Quickshell come from the `nett00n/hyprland` COPR, `awww` from `scottames/awww`. Packages Fedora does not have are listed and skipped. Fedora Atomic (Bazzite, Silverblue): the installer prints the `rpm-ostree` commands.

## NixOS
Packages are declared in your system configuration, so the installer only prints the snippet.

Without flakes, in `configuration.nix`:
```nix
imports = [ /path/to/DarkShadowShell/nix/module.nix ];
```
With flakes:
```nix
inputs.DarkShadowShell.url = "github:shadowww-dev/DarkShadowShell";
# in your nixosSystem modules list:
DarkShadowShell.nixosModules.default
```
Run `sudo nixos-rebuild switch`, then `./install.sh` and choose Tools, Apps and Dotfiles.

## Gentoo
Same commands as Arch, after `sudo emerge --noreplace dev-vcs/git`. `install/gentoo.sh` turns on the GURU and hyproverlay repositories, writes the keywords and USE flags the shell needs and emerges everything (the first run compiles for an hour or more).

## Ubuntu, Debian and openSUSE
```bash
sudo apt install -y git        # openSUSE: sudo zypper install git
git clone https://github.com/shadowww-dev/DarkShadowShell shadows-shell && cd shadows-shell
./install.sh
```
| Release | Window managers |
| --- | --- |
| Ubuntu 26.10 and newer | Hyprland, niri, MangoWM |
| Ubuntu 26.04 (and Mint, Pop!_OS, Zorin ... built on it) | niri, MangoWM (its Hyprland is older than 0.55) |
| Debian 13 | niri |
| Debian testing | niri, MangoWM, and Hyprland when it is 0.55 or newer |
| openSUSE Tumbleweed | Hyprland, niri, MangoWM |

Ubuntu 24.04, Debian 12 and openSUSE Leap 15 are too old: the shell needs Qt 6.8. The installer says so and changes nothing.

What happens there (`install/native.sh`):
- What your own repositories have is installed from them.
- **Quickshell and niri** that they do not have come from the repository of Dux Labs, who package them for these systems. It is added only when it is needed.
- **The wallpaper daemon** (swww, which became awww) goes into `~/.local/bin`, **matugen** too.
- **MangoWM** is built with the wlroots and scenefx it needs into `/opt/rice-mango`. No other program sees that wlroots. Build it again with `bash install/build.sh mango`.

Taking it off again:
```bash
bash install/build.sh remove                                                     # MangoWM built here
sudo add-apt-repository --remove ppa:duxlabs/dux-repo                             # Ubuntu
sudo rm /etc/apt/sources.list.d/rice-dux.list /etc/apt/keyrings/rice-dux.asc      # Debian
sudo zypper removerepo home_duxlabs-dev_dux-repo                                  # openSUSE
```

## Pick what you want (no bloat)
Choose **Choose what to install** in the menu: first whole parts (packages, fonts, configs, apps, saved settings), then the extras one by one. Or from the command line:
```bash
./install.sh --minimal                 # without kitty, fish, Nautilus, fastfetch, cava, GNOME Calendar, pavucontrol and live wallpapers
./install.sh --skip=kitty,fish,btop    # without only these
./install.sh --all-extras              # bring back what you left out
```
What you leave out is neither installed nor configured, and updates remember it (`~/.config/rice/skip`).

## Other distros (Void, Alpine ...)
Install the programs yourself (the list is in [MANUAL.md](MANUAL.md)), then `./install.sh --no-packages` puts the files in place. MANUAL.md also shows how to do it fully by hand.

## Backups and undo
Every file of yours that the installer replaces or changes is copied to `~/.config/darkshadows-shell-backup-<time>/` first (the end of the install shows the folder). Undo the last run with `./install.sh --restore`.

Before every update (from the Update Center, the notification or `rice-update`) your settings are also saved in `~/DarkShadow-backups/before-updates/`: the last five copies are kept, without the wallpaper. `rice-backup restore ~/DarkShadow-backups/before-updates/<file>.dsbackup` puts one back (Settings > System > Care lists them). The defaults in `config/rice/` are put in only where you have no settings file yet; an update never overwrites or deletes your `~/.config/rice/*.json`.

## Reinstall
```bash
./install.sh --reinstall
```
Writes every file again, also the ones you changed yourself (an update keeps those). Your versions go to the backup first.

## Uninstall
```bash
rice-uninstall          # or: ./install.sh --uninstall
```
It asks first, stops the shell, puts back the files you had before the first install and moves everything the shell added to `~/darkshadows-shell-removed-<time>/` (look through it, then delete it). Options: `-n` shows what it would do, `--keep-settings` keeps your Settings for a reinstall, `--packages` also offers to remove the shell's programs (your package manager lists them and asks; NetworkManager, PipeWire and the like are never in that list), `-y` asks nothing.
