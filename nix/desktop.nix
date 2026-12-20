{ config, lib, pkgs, ... }:
let
  cfg = config.aether;
  isVm = cfg.profile == "vm";
in
lib.mkIf cfg.enable (lib.mkMerge [
  {
    # Shared Aether greeter (theme defined in greeter.nix).
    services.displayManager.sddm = {
      enable = true;
      theme = "aether";
    };
  }

  # Bare metal: Hyprland.
  (lib.mkIf (!isVm) {
    programs.hyprland = {
      enable = true;
      xwayland.enable = true;
    };
    services.displayManager.defaultSession = lib.mkDefault "hyprland";
    xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    # Qt theming comes from the deployed qt5ct/qt6ct configuration.
    qt = {
      enable = true;
      platformTheme = "qt5ct";
    };
    services.gnome.gnome-keyring.enable = true;
    programs.seahorse.enable = true;
    services.gvfs.enable = true;
    # hyprland.lua starts hyprpolkitagent.service from the user manager.
    systemd.packages = [ pkgs.hyprpolkitagent ];
  })

  # VM: KDE Plasma.
  (lib.mkIf isVm {
    services.desktopManager.plasma6.enable = true;
    services.displayManager.defaultSession = lib.mkDefault "plasma";
    # The KDE scripts call Arch's `qdbus6`; nixpkgs ships it as `qdbus`.
    environment.systemPackages = [
      (pkgs.runCommand "aether-qdbus6-compat" { } ''
        mkdir -p $out/bin
        ln -s ${pkgs.kdePackages.qttools}/bin/qdbus $out/bin/qdbus6
      '')
    ];
    # apply-kde-appearance.sh refreshes icons through the Arch libexec path.
    systemd.tmpfiles.rules = [
      "d /usr/lib 0755 root root -"
      "L+ /usr/lib/plasma-changeicons - - - - ${pkgs.kdePackages.plasma-workspace}/libexec/plasma-changeicons"
    ];
  })
])
