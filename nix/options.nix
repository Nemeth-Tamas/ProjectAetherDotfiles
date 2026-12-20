{ config, lib, ... }:
let
  inherit (lib) mkEnableOption mkOption types;
in
{
  options.aether = {
    enable = mkEnableOption "the Project Aether workstation (Tokyo Night, Hyprland or KDE Plasma)";

    profile = mkOption {
      type = types.enum [ "bare-metal" "vm" ];
      default = "bare-metal";
      description = "bare-metal selects Hyprland; vm selects KDE Plasma (same as bootstrap.sh --bare-metal / --vm).";
    };

    user = mkOption {
      type = types.str;
      example = "notmikee";
      description = "Desktop user. Must already be declared in users.users (the NixOS installer does this).";
    };

    locale = mkOption {
      type = types.enum [ "en_US.UTF-8" "en_GB.UTF-8" "hu_HU.UTF-8" ];
      default = "en_US.UTF-8";
      description = "System language. All three supported locales are always generated.";
    };

    keyboard = mkOption {
      type = types.enum [ "hu" "us" "gb" "de" ];
      default = if config.aether.profile == "vm" then "us" else "hu";
      defaultText = lib.literalExpression ''if profile == "vm" then "us" else "hu"'';
      description = "Console and X11/Wayland keyboard layout, independent of the locale.";
    };

    apps = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Engineering applications (packages/apps.txt and packages/apps-aur.txt equivalents).";
      };
      unfree = mkOption {
        type = types.bool;
        default = true;
        description = "Allow the unfree applications from the AUR manifest (1Password, Antigravity). Only those packages are permitted.";
      };
    };

    snapshots.enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Install aether-snapshot and its daily timer. Requires the Aether Btrfs layout
        (root subvolume @, /.snapshots from @snapshots, FAT /boot); there is no pacman hook on NixOS.
      '';
    };
  };
}
