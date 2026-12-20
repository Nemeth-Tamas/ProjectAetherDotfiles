{
  description = "Project Aether: a reproducible Tokyo Night engineering workstation (Arch Linux and NixOS)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      testHost = profile: nixpkgs.lib.nixosSystem {
        modules = [
          self.nixosModules.default
          ./nix/hosts/test.nix
          { aether = { enable = true; inherit profile; user = "aether"; }; }
        ];
      };
    in
    {
      # Machine-specific hosts live outside this repository; see scripts/nixos.sh and docs/nixos.md.
      nixosModules.default = import ./nix/module.nix self;
      nixosModules.aether = self.nixosModules.default;

      # Stub hosts for `nix flake check` and `nixos-rebuild build-vm --flake .#aether-test-vm`.
      nixosConfigurations = {
        aether-test-vm = testHost "vm";
        aether-test-bare-metal = testHost "bare-metal";
      };

      templates.host = {
        path = ./templates/nixos-host;
        description = "Machine-local Aether host flake (what scripts/nixos.sh generates)";
      };
    };
}
