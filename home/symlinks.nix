{ config, ... }:

{
  # Managed symlinks — created by home-manager on activation.
  # No need to manually ln -s on a fresh install.
  #
  # These use mkOutOfStoreSymlink so the LIVE files ARE the repo files:
  # edit ~/.config/niri/config.kdl (or the repo copy directly), reload, and
  # the config is backed up by git — no read-only store round-trip.
  #
  # IMPORTANT: mkOutOfStoreSymlink must receive the target as a QUOTED STRING.
  # A path literal (../config/...) would be copied into the nix store by
  # string coercion, silently defeating the out-of-store point.
  #
  # Tradeoff: symlink targets are absolute, so the repo must live at
  # ~/Documents/nixos-dotfiles on every machine.
  #
  # Noctalia: only config.toml is symlinked here (the hand-edited declarative
  # layer). The Settings UI writes ~/.local/state/noctalia/settings.toml
  # atomically (temp+rename), which would silently replace a symlink — never
  # symlink that file. Snapshot it into the repo instead with
  # `noctalia-backup` (see scripts/noctalia-backup.sh), and seed it back onto a
  # machine that has none with home.activation.noctaliaRestoreState in
  # home/noctalia.nix.

  xdg.configFile."niri/config.kdl".source =
    config.lib.file.mkOutOfStoreSymlink "/home/venus/Documents/nixos-dotfiles/config/niri/config.kdl";
  xdg.configFile."niri/noctalia.kdl".source =
    config.lib.file.mkOutOfStoreSymlink "/home/venus/Documents/nixos-dotfiles/config/niri/noctalia.kdl";
  xdg.configFile."noctalia/config.toml".source =
    config.lib.file.mkOutOfStoreSymlink "/home/venus/Documents/nixos-dotfiles/config/noctalia/config.toml";

  # zsh-ai — vendored zsh plugin (natural language -> shell command).
  # Source: venus-fire/zsh-ai fork, see config/zsh-ai/VENDORED.md.
  # Out-of-store so a tweak to config/zsh-ai/*.zsh takes effect on the next
  # `source ~/.zshrc` without a rebuild. Sourced from config/zshrc.custom.
  xdg.configFile."zsh-ai".source =
    config.lib.file.mkOutOfStoreSymlink "/home/venus/Documents/nixos-dotfiles/config/zsh-ai";
}
