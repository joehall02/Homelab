# The homelab's Home Manager config: the apps it uses
{
  imports = map (app: ../../home/apps/${app}.nix) [
    "zsh"
    "oh-my-zsh"
    "starship"
    "fzf"
    "zoxide"
    "eza"
    "bat"
    "btop"
    "fastfetch"
  ];

  # Release this setup started on, not the version in use. Leave it as is when
  # upgrading nixpkgs; it keeps old defaults for files that already exist.
  home.stateVersion = "26.05";
}
