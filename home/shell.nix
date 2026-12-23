{ config, pkgs, ... }:

{
  programs.zsh = {
    enable = true;
    shellAliases = {
      btw = "echo i use nixos, btw";
      # snapshot noctalia Settings UI state into the repo, or apply the snapshot
      # to THIS machine (the case a plain pull does not cover) — see the script
      noctalia-backup = "~/Documents/nixos-dotfiles/scripts/noctalia-backup.sh";
      noctalia-restore = "~/Documents/nixos-dotfiles/scripts/noctalia-backup.sh --restore";
      noctalia-state-diff = "~/Documents/nixos-dotfiles/scripts/noctalia-backup.sh --status";
      # yt-dlp captions -> OpenRouter free-model summary — see scripts/yt-summarize.sh
      yt-summarize = "~/Documents/nixos-dotfiles/scripts/yt-summarize.sh";
    };

    # Zsh plugins — enabled declaratively, Home Manager handles the sourcing
    syntaxHighlighting.enable = true;
    autosuggestion.enable = true;

    # Source your existing custom config on top of Home Manager's generated .zshrc
    initContent = "source ~/.zshrc.custom";
  };

  # Place your old .zshrc at ~/.zshrc.custom so Home Manager manages it
  home.file.".zshrc.custom" = {
    source = ../config/zshrc.custom;
  };

  # jq — zsh-ai parses its API responses with jq when present (falls back to
  # a slower perl path otherwise)
  home.packages = with pkgs; [ jq ];

  programs.git = {
    enable = true;
    settings = {
      user.name = "venus-fire";
      user.email = "venus-fire@tutamail.com";
      # Two machines commit to this repo, so a plain `git pull` lands on git's
      # "divergent branches — need to specify how to reconcile them" error as
      # soon as both have commits. Rebase makes the local work replay on top of
      # GitHub's, which keeps history linear and matches how pushes are done
      # here (one machine at a time, fast-forward).
      pull.rebase = true;
      # gh is the only credential source on these machines. It has to be
      # declared here rather than installed with `gh auth setup-git`: that
      # command edits the global config, and ~/.config/git/config is a
      # read-only home-manager store symlink, so it fails silently and the next
      # push hits "could not read Username for 'https://github.com'".
      credential.helper = "!gh auth git-credential";
    };
  };

  # Starship — fast, minimal shell prompt
  programs.starship = {
    enable = true;
    # Starship automatically hooks into Zsh via Home Manager's integration
  };
}
