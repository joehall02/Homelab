{
  # Each machine sets home-manager.users.<username> to its own home.nix
  home-manager = {
    # Use the system's nixpkgs instead of evaluating a second copy
    useGlobalPkgs = true;
    # Install user packages through the system profile, not ~/.nix-profile
    useUserPackages = true;
    # Rename existing dotfiles (e.g. an old ~/.zshrc) instead of failing
    backupFileExtension = "backup";
  };
}
