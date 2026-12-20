# The shared Aether SDDM theme. Main.qml and metadata.desktop come straight from config/sddm;
# the background is a writable file so set-wallpaper.sh keeps working on an immutable store.
{ config, lib, pkgs, aetherSrc, ... }:
let
  cfg = config.aether;
  group = config.users.users.${cfg.user}.group;
  theme = pkgs.runCommand "aether-sddm-theme" { nativeBuildInputs = [ pkgs.librsvg ]; } ''
    d=$out/share/sddm/themes/aether
    mkdir -p $d
    cp ${aetherSrc}/config/sddm/Main.qml ${aetherSrc}/config/sddm/metadata.desktop $d/
    rsvg-convert ${aetherSrc}/config/wallpaper.svg -o $d/default-background.png
    ln -s /var/lib/aether/greeter/background.png $d/background.png
  '';
in
lib.mkIf cfg.enable {
  environment.systemPackages = [ theme ];
  systemd.tmpfiles.rules = [
    "d /var/lib/aether 0755 root root -"
    "d /var/lib/aether/greeter 0755 ${cfg.user} ${group} -"
    # Seeded once with the bundled wallpaper; replaced by install-greeter.sh --stage.
    "C /var/lib/aether/greeter/background.png 0644 ${cfg.user} ${group} - ${theme}/share/sddm/themes/aether/default-background.png"
  ];
}
