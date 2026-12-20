# Stub host for evaluation, CI and `nixos-rebuild build-vm`. Not a real machine:
# real hosts import the installer's configuration.nix (see scripts/nixos.sh).
{ lib, ... }:
{
  networking.hostName = "aether-test";
  boot.loader.grub.enable = false;
  fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
  nixpkgs.hostPlatform = "x86_64-linux";
  users.users.aether = {
    isNormalUser = true;
    # Test VM only; never used by a real deployment.
    initialPassword = "aether";
  };
  system.stateVersion = "26.05";
}
