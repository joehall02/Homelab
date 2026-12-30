# Builds a NixOS machine with the wiring every machine shares: private.nix,
# the username, unstable packages, sops-nix and Home Manager. The machine
# adds its own modules.
inputs:

{ system, username, modules }:

inputs.nixpkgs.lib.nixosSystem {
  inherit system;

  # Load private.nix once and make it available to every module
  specialArgs = {
    private = import ../private.nix;
    inherit username;
    # Packages from nixos-unstable
    unstable = inputs.nixpkgs-unstable.legacyPackages.${system};
  };

  modules = [
    inputs.sops-nix.nixosModules.sops
    inputs.home-manager.nixosModules.home-manager
  ] ++ modules;
}
