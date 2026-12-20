{ config, lib, pkgs, aetherSrc, ... }:
let
  cfg = config.aether;
  consoleKeymap = { hu = "hu"; us = "us"; gb = "uk"; de = "de-latin1"; }.${cfg.keyboard};
in
lib.mkIf cfg.enable {
  assertions = [
    {
      assertion = config.users.users ? ${cfg.user};
      message = "aether.user = \"${cfg.user}\" is not declared in users.users.";
    }
  ];

  # Locale and keyboard: the declarative equivalent of install-engine.sh's localectl steps.
  i18n.defaultLocale = lib.mkForce cfg.locale;
  i18n.supportedLocales = lib.mkForce [ "en_US.UTF-8/UTF-8" "en_GB.UTF-8/UTF-8" "hu_HU.UTF-8/UTF-8" ];
  console.keyMap = lib.mkForce consoleKeymap;
  services.xserver = {
    enable = true;
    xkb.layout = lib.mkForce cfg.keyboard;
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # Lets rustup toolchains, pip wheels and vendor binaries run as they do on Arch.
  programs.nix-ld.enable = lib.mkDefault true;

  # Services enabled by the Arch installer for both profiles.
  networking.networkmanager.enable = true;
  hardware.bluetooth.enable = lib.mkDefault true;
  services.openssh = {
    enable = lib.mkDefault true;
    settings = {
      PermitRootLogin = lib.mkDefault "no";
      MaxAuthTries = lib.mkDefault 20;
    };
  };
  hardware.graphics.enable = true;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  security.polkit.enable = true;
  services.upower.enable = true;
  programs.dconf.enable = true;
  environment.pathsToLink = [ "/share/gsettings-schemas" "/share/zsh" ];

  # Login shell and the managed zshrc, which expects the Arch plugin directory.
  programs.zsh = {
    enable = true;
    enableCompletion = false;
    enableGlobalCompInit = false;
    promptInit = "";
  };
  users.users.${cfg.user} = {
    shell = lib.mkForce pkgs.zsh;
    extraGroups = [ "wheel" "networkmanager" "video" "dialout" ] ++ lib.optional cfg.apps.enable "wireshark";
  };

  # Arch-style paths used verbatim by the unchanged frontend files
  # (config/zshrc plugin sources, .desktop/.service Exec=/bin/bash).
  systemd.tmpfiles.rules = [
    "d /usr/share/zsh/plugins 0755 root root -"
    "L+ /usr/share/zsh/plugins/zsh-autosuggestions - - - - ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions"
    "L+ /usr/share/zsh/plugins/zsh-syntax-highlighting - - - - ${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting"
    "L+ /bin/bash - - - - ${pkgs.bash}/bin/bash"
  ];

  # Applications installed by apps.sh on Arch that need more than a package.
  programs.wireshark = lib.mkIf cfg.apps.enable {
    enable = true;
    package = pkgs.wireshark;
  };
  # Not started at boot, matching the Arch behaviour (start explicitly when needed).
  virtualisation.docker = lib.mkIf cfg.apps.enable {
    enable = true;
    enableOnBoot = false;
  };

  # Read by scripts/nixos.sh and aetherctl.
  environment.etc."aether/system.json".text = builtins.toJSON {
    platform = "nixos";
    inherit (cfg) profile locale keyboard user;
  };
}
