# Project Aether NixOS module. The frontend (config/, system/ unit files, packages/ manifests)
# is consumed from the repository source unchanged; only the backend differs from Arch.
self:
{ ... }:
{
  imports = [
    ./options.nix
    ./packages.nix
    ./system.nix
    ./desktop.nix
    ./power.nix
    ./greeter.nix
    ./snapshots.nix
  ];
  _module.args.aetherSrc = self;
}
