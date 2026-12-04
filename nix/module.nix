# NixOS module: installs everything DarkShadow's Shell needs.
# Dotfiles and apps are still installed per user with ./install.sh (pick "Tools", "Apps", "Dotfiles").
#
#   imports = [ /path/to/shadows-shell/nix/module.nix ];      (or the flake: inputs.shadows-shell.nixosModules.default)
#   programs.shadows-shell.user = "shadow";                   your user (login screen wallpaper follows it)
#   programs.shadows-shell.inputGroup = false;                off (default); true only for an old Hyprland (0.55) with Infinite Desktop
#
# Options (all optional): enable (true), user (null), niri (true), extras (true: live wallpapers, video previews),
# sddm (false: the shell's login screen; it follows your wallpaper when user is set).
# A package your nixpkgs does not have is skipped instead of stopping the rebuild (awww falls back to swww).
{ config, lib, pkgs, options, ... }:
let
  cfg = config.programs.shadows-shell;
  # the packages that exist in this nixpkgs (older or newer ones rename or drop some)
  have = names: lib.filter (p: p != null) (map (n: lib.attrByPath (lib.splitString "." n) null pkgs) names);
  wallpaperDaemon = if pkgs ? awww then [ pkgs.awww ] else have [ "swww" ];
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
    inputGroup = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Put the user in the "input" group. Nothing needs it any more: the push at the edge and the mouse are inside
        Hyprland. It is a real permission (every program the user runs can read every keyboard and every mouse on this
        machine), so it is off; on Hyprland 0.55, where the mouse has to be read from /dev/input, turn it on yourself.
      '';
    };
    niri = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Also install niri (the shell runs on it too; pick it on the login screen).";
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

      environment.systemPackages = wallpaperDaemon ++ have [
        "waybar" "swaynotificationcenter" "hyprlock" "hypridle" "hyprsunset" "hyprpolkitagent"
        "quickshell" "matugen" "imagemagick" "kitty" "fish" "fastfetch"
        "cava" "curl" "jq" "python3" "playerctl" "brightnessctl" "pamixer" "zenity"
        "wf-recorder" "grim" "slurp" "wl-clipboard" "libnotify" "xdg-user-dirs"
        "pavucontrol" "gnome-calendar" "upower" "nautilus" "btop" "peaclock"
        "papirus-icon-theme" "bibata-cursors"
      ] ++ lib.optionals cfg.extras (have [ "ffmpeg" "mpvpaper" ]);

      fonts.packages = have [ "nerd-fonts.jetbrains-mono" "nerd-fonts.symbols-only" "inter" "rubik" ];

      services.pipewire = {
        enable = lib.mkDefault true;
        pulse.enable = lib.mkDefault true;
      };

      # battery and device charge for the Battery widget
      services.upower.enable = lib.mkDefault true;

      # power modes in the notification center (Power saver, Balanced, Performance).
      # Turned off automatically when you use TLP or auto-cpufreq, which do the same job.
      services.power-profiles-daemon.enable = lib.mkDefault (
        !(config.services.tlp.enable or false) && !(config.services.auto-cpufreq.enable or false));

      xdg.portal.enable = lib.mkDefault true;

      # the lock screen (the shell's own and hyprlock) checks your password with this PAM service
      security.pam.services.hyprlock = { };
    }

    # Infinite Desktop reads the mouse and the keyboard (SUPER + ALT + mouse): your user in the input group
    (lib.mkIf (cfg.inputGroup && cfg.user != null) {
      users.users.${cfg.user}.extraGroups = [ "input" ];
    })

    # the login screen: the theme is in the Nix store; its wallpaper, colors and font are in /var/lib, written by
    # rice-sddm sync (your user owns that folder; SDDM only reads it)
    (lib.mkIf cfg.sddm (let
      theme = pkgs.runCommand "darkshadow-shell-sddm-theme" { } ''
        d=$out/share/sddm/themes/darkshadow-shell
        mkdir -p $d
        cp ${../sddm/darkshadow-shell}/*.qml ${../sddm/darkshadow-shell}/metadata.desktop ${../sddm/darkshadow-shell}/theme.conf $d/
        ln -s /var/lib/darkshadow-shell-sddm/theme.conf.user $d/theme.conf.user
      '';
    in {
      services.displayManager.sddm = {
        enable = lib.mkDefault true;
        wayland.enable = lib.mkDefault true;
        theme = "darkshadow-shell";
      } // lib.optionalAttrs (pkgs ? kdePackages && pkgs.kdePackages ? sddm) {
        package = lib.mkDefault pkgs.kdePackages.sddm;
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
  ]);
}
