# Project Aether host flake. Rendered by scripts/nixos.sh from templates/nixos-host/flake.nix.
# Machine-specific: keep it outside the repository. Edit configuration.nix for your own settings;
# aether.nix is rewritten by bootstrap.sh.
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    aether = {
      url = "git+file://@REPO@";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, aether, ... }: {
    nixosConfigurations."@HOSTNAME@" = nixpkgs.lib.nixosSystem {
      modules = [
        ./configuration.nix
        ./aether.nix
        aether.nixosModules.default
      ];
    };
  };
}
