{
  programs.zsh = {
    enable = true;
    # Grey suggestion from history as you type; → accepts it
    autosuggestion.enable = true;
    # Colours commands green or red as you type, depending on whether they exist
    syntaxHighlighting.enable = true;

    history = {
      size = 50000;
      save = 50000;
      # Keep only the latest copy of a repeated command
      ignoreAllDups = true;
      # Record when each command ran
      extended = true;
    };
  };
}
