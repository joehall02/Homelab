{ pkgs, ... }:

{
  # Used by fzf below to list files fast, respecting .gitignore
  home.packages = [ pkgs.fd ];

  # Ctrl-R fuzzy history search, Ctrl-T file picker, Alt-C jump to directory
  programs.fzf = {
    enable = true;
    defaultCommand = "fd --type f --hidden --exclude .git";
    fileWidgetCommand = "fd --type f --hidden --exclude .git";
    changeDirWidgetCommand = "fd --type d --hidden --exclude .git";
  };
}
