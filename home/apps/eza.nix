{
  # Replaces ls (ls, ll, la, lt aliases), with git status per file
  programs.eza = {
    enable = true;
    git = true;
    # File icons need a Nerd Font in the terminal
    icons = "auto";
  };
}
