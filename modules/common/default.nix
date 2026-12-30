# Every machine, NixOS or macOS. Only options that exist on both belong here.
{
  imports = [
    ./nix.nix
    ./home-manager.nix
  ];
}
