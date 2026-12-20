# Laptop power policy (bare metal only): the same scripts and unit files as Arch, wrapped for the Nix store.
{ config, lib, pkgs, aetherSrc, ... }:
let
  cfg = config.aether;
  isBare = cfg.profile == "bare-metal";

  wrap = { name, src, path }:
    pkgs.runCommand name { nativeBuildInputs = [ pkgs.makeWrapper pkgs.bash pkgs.python3 ]; } ''
      install -Dm755 ${src} $out/bin/${name}
      patchShebangs $out/bin/${name}
      wrapProgram $out/bin/${name} --prefix PATH : ${lib.makeBinPath path}
    '';

  aetherPower = wrap {
    name = "aether-power";
    src = aetherSrc + "/system/aether-power";
    path = with pkgs; [ coreutils systemd power-profiles-daemon brightnessctl ];
  };
  aetherCharge = wrap {
    name = "aether-charge";
    src = aetherSrc + "/system/aether-charge";
    path = [ pkgs.python3 ];
  };

  # The repository's own unit files, with only the install path substituted.
  unit = file: substitutions:
    builtins.replaceStrings (lib.attrNames substitutions) (lib.attrValues substitutions)
      (builtins.readFile (aetherSrc + "/system/${file}"));

  # Reuse system/90-aether-power.conf as the single source for logind settings.
  logindSettings = lib.listToAttrs (map
    (l:
      let kv = lib.splitString "=" l; in
      lib.nameValuePair (lib.head kv) (lib.concatStringsSep "=" (lib.tail kv)))
    (lib.filter (l: lib.hasInfix "=" l)
      (lib.splitString "\n" (builtins.readFile (aetherSrc + "/system/90-aether-power.conf")))));
in
lib.mkIf (cfg.enable && isBare) {
  services.power-profiles-daemon.enable = true;
  services.logind.settings.Login = logindSettings;

  environment.systemPackages = [ aetherCharge ];

  systemd.units = {
    "aether-power.service".text = unit "aether-power.service" {
      "/usr/local/lib/aether/aether-power" = "${aetherPower}/bin/aether-power";
    };
    "aether-power.timer" = {
      text = builtins.readFile (aetherSrc + "/system/aether-power.timer");
      wantedBy = [ "timers.target" ];
    };
    "aether-charge.service".text = unit "aether-charge.service" {
      "/usr/local/bin/aether-charge" = "${aetherCharge}/bin/aether-charge";
    };
    "aether-charge.timer" = {
      text = builtins.readFile (aetherSrc + "/system/aether-charge.timer");
      wantedBy = [ "timers.target" ];
    };
  };
}
