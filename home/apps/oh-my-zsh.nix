{
  # Plugins on top of the zsh setup in zsh.nix
  programs.zsh.oh-my-zsh = {
    enable = true;
    # Starship draws the prompt, so no oh-my-zsh theme
    theme = "";
    plugins = [
      "sudo"              # Esc twice puts sudo in front of the command
      "systemd"           # sc-status, sc-restart… for systemctl
      "colored-man-pages"
      "extract"           # `extract <file>` unpacks any archive type
    ];
  };
}
