# Every NixOS machine
{ pkgs, ... }:

{
  imports = [
    ./users.nix
    ./sops.nix
    ./networking.nix
    ./tailscale.nix
    ./locale.nix
  ];

  environment.systemPackages = [ pkgs.git ];
}
