# Optional: the Arch root+EFI snapshot tool on the same Btrfs layout. No pacman hook on NixOS.
{ config, lib, pkgs, aetherSrc, ... }:
let
  cfg = config.aether;
  aetherSnapshot = pkgs.runCommand "aether-snapshot" { nativeBuildInputs = [ pkgs.makeWrapper pkgs.bash ]; } ''
    install -Dm755 ${aetherSrc}/system/aether-snapshot $out/bin/aether-snapshot
    patchShebangs $out/bin/aether-snapshot
    wrapProgram $out/bin/aether-snapshot --prefix PATH : ${lib.makeBinPath (with pkgs; [ coreutils util-linux btrfs-progs gnutar findutils gnused ])}
  '';
in
lib.mkIf (cfg.enable && cfg.snapshots.enable) {
  environment.systemPackages = [ aetherSnapshot ];
  systemd.units = {
    "aether-snapshot.service".text =
      builtins.replaceStrings [ "/usr/local/bin/aether-snapshot" ] [ "${aetherSnapshot}/bin/aether-snapshot" ]
        (builtins.readFile (aetherSrc + "/system/aether-snapshot.service"));
    "aether-snapshot.timer" = {
      text = builtins.readFile (aetherSrc + "/system/aether-snapshot.timer");
      wantedBy = [ "timers.target" ];
    };
  };
}
