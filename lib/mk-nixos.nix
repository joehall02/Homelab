# Builds a NixOS machine with the wiring every machine shares: private.nix,
# the username, unstable packages, sops-nix and Home Manager. The machine
# adds its own modules. `name` picks the machine's set in private.nix.
inputs:

{ name, system, username, modules }:

inputs.nixpkgs.lib.nixosSystem {
  inherit system;

  # Load private.nix once and make it available to every module, along with
  # this machine's own set from it as `host`
  specialArgs = rec {
    private = import ../private.nix;
    host = private.hosts.${name};
    inherit username;
    # Packages from nixos-unstable
    unstable = inputs.nixpkgs-unstable.legacyPackages.${system};
  };

  modules = [
    inputs.sops-nix.nixosModules.sops
    inputs.home-manager.nixosModules.home-manager
  ] ++ modules;
}
