# NixOS module: installs everything DarkShadow's Shell needs.
# Dotfiles and apps are still installed per user with ./install.sh (pick "Tools", "Apps", "Dotfiles").
#
#   imports = [ /path/to/shadows-shell/nix/module.nix ];      (or the flake: inputs.shadows-shell.nixosModules.default)
#   programs.shadows-shell.user = "shadow";                   your user (login screen wallpaper follows it)
#
# Options (all optional): enable (true), user (null), niri (true), mango (false: MangoWM as well), sway (false: sway as well), extras (true: live wallpapers, video previews),
# sddm (false: the shell's login screen; it follows your wallpaper when user is set).
# A package your nixpkgs does not have is skipped instead of stopping the rebuild (awww falls back to swww).
{ config, lib, pkgs, options, ... }:
let
  cfg = config.programs.shadows-shell;
  # the packages that exist in this nixpkgs (older or newer ones rename or drop some)
  have = names: lib.filter (p: p != null) (map (n: lib.attrByPath (lib.splitString "." n) null pkgs) names);
  wallpaperDaemon = if pkgs ? awww then [ pkgs.awww ] else have [ "swww" ];
  # Quickshell with Qt Multimedia next to it (the sounds, the Player, the live login wallpaper): nixpkgs builds it without.
  # Only a small wrapper around the package, so nothing is compiled
  qt = pkgs.qt6;
  quickshell = pkgs.symlinkJoin {
    name = "quickshell-darkshadow";
    paths = [ pkgs.quickshell ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for b in $out/bin/*; do
        [ -L "$b" ] || continue
        t="$(readlink -f "$b")"
        rm "$b"
        makeWrapper "$t" "$b" --inherit-argv0 \
          --prefix NIXPKGS_QT6_QML_IMPORT_PATH : "${qt.qtmultimedia}/${qt.qtbase.qtQmlPrefix}" \
          --prefix QML2_IMPORT_PATH : "${qt.qtmultimedia}/${qt.qtbase.qtQmlPrefix}" \
          --prefix QT_PLUGIN_PATH : "${qt.qtmultimedia}/${qt.qtbase.qtPluginPrefix}"
      done
    '';
  };
in
{
  options.programs.shadows-shell = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install what DarkShadow's Shell needs (Hyprland, Quickshell, the tools and fonts).";
    };
    user = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "shadow";
      description = "Your user name (the login screen follows its wallpaper and colors).";
    };
    niri = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Also install niri (the shell runs on it too; pick it on the login screen).";
    };
    mango = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Also install MangoWM (the shell runs on it too; pick it on the login screen).";
    };
    sway = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "sway as well (programs.sway).";
    };
    sddm = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Use SDDM with the shell's own login screen (Material 3). With user set, it follows your wallpaper and colors.";
    };
    extras = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Live wallpapers (mpvpaper) and video previews (ffmpeg).";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      programs.hyprland.enable = lib.mkDefault true;

      environment.systemPackages = wallpaperDaemon ++ lib.optional (pkgs ? quickshell) quickshell ++ have [
        "hyprlock" "hypridle" "hyprsunset" "hyprpolkitagent"
        "matugen" "imagemagick" "kitty" "fish" "fastfetch"
        "cava" "curl" "jq" "python3" "playerctl" "brightnessctl" "pamixer" "zenity"
        "wf-recorder" "grim" "slurp" "wl-clipboard" "cliphist" "wtype" "libnotify" "xdg-user-dirs" "xdg-utils" "pciutils"
        "pavucontrol" "gnome-calendar" "upower" "nautilus"
        "papirus-icon-theme" "adwaita-icon-theme" "adw-gtk3" "bibata-cursors"
      ] ++ lib.optionals cfg.extras (have [ "ffmpeg" "mpvpaper" ]);

      fonts.packages = have [ "nerd-fonts.jetbrains-mono" "nerd-fonts.symbols-only" "inter" "rubik" ];

      services.pipewire = {
        enable = lib.mkDefault true;
        pulse.enable = lib.mkDefault true;
      };

      # battery and device charge for the Battery widget
      services.upower.enable = lib.mkDefault true;
      # USB sticks and other disks in the Files app
      services.udisks2.enable = lib.mkDefault true;
      services.gvfs.enable = lib.mkDefault true;

      # power modes in the notification center (Power saver, Balanced, Performance).
      # Turned off automatically when you use TLP or auto-cpufreq, which do the same job.
      services.power-profiles-daemon.enable = lib.mkDefault (
        !(config.services.tlp.enable or false) && !(config.services.auto-cpufreq.enable or false));

      xdg.portal.enable = lib.mkDefault true;

      # the lock screen (the shell's own and hyprlock) checks your password with this PAM service
      security.pam.services.hyprlock = { };
    }

    # the login screen: the theme is in the Nix store; its wallpaper, colors and font are in /var/lib, written by
    # rice-sddm sync (your user owns that folder; SDDM only reads it)
    (lib.mkIf cfg.sddm (let
      theme = pkgs.runCommand "darkshadow-shell-sddm-theme" { } ''
        d=$out/share/sddm/themes/darkshadow-shell
        mkdir -p $d
        cp ${../sddm/darkshadow-shell}/*.qml ${../sddm/darkshadow-shell}/*.js ${../sddm/darkshadow-shell}/*.qsb ${../sddm/darkshadow-shell}/metadata.desktop ${../sddm/darkshadow-shell}/theme.conf $d/
        ln -s /var/lib/darkshadow-shell-sddm/theme.conf.user $d/theme.conf.user
      '';
    in {
      services.displayManager.sddm = {
        enable = lib.mkDefault true;
        wayland.enable = lib.mkDefault true;
        theme = "darkshadow-shell";
      } // lib.optionalAttrs (pkgs ? kdePackages && pkgs.kdePackages ? sddm) {
        package = lib.mkDefault pkgs.kdePackages.sddm;
        # a live (video) wallpaper on the login screen
        extraPackages = [ pkgs.kdePackages.qtmultimedia pkgs.kdePackages.qtsvg ];
      };
      environment.systemPackages = [ theme ];
      systemd.tmpfiles.rules = lib.optional (cfg.user != null) "d /var/lib/darkshadow-shell-sddm 0755 ${cfg.user} - -";
    }))

    # niri: programs.niri brings niri, its session, the GNOME portal (screen sharing) and polkit;
    # xwayland-satellite runs X11 apps, gammastep is the night light there
    (lib.optionalAttrs (options ? programs && options.programs ? niri) {
      programs.niri.enable = lib.mkDefault cfg.niri;
    })
    (lib.mkIf cfg.niri {
      environment.systemPackages = have [ "xwayland-satellite" "gammastep" ];
    })

    # MangoWM: programs.mango brings it with its session and portals (nixpkgs from November 2026 on; 0.18 or newer)
    (lib.optionalAttrs (options ? programs && options.programs ? mango) {
      programs.mango.enable = lib.mkDefault cfg.mango;
    })
    (lib.mkIf cfg.sway { programs.sway.enable = lib.mkDefault true; })
    (lib.mkIf cfg.mango {
      warnings = lib.optional (!(options ? programs && options.programs ? mango))
        "programs.shadows-shell.mango: this nixpkgs has no programs.mango. MangoWM is left out.";
      environment.systemPackages = have [ "wlr-randr" "gammastep" ];
    })
  ]);
}
