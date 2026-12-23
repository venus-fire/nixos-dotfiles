{ ... }:

{
  programs.niri.enable = true;
  services.displayManager.ly.enable = true;

  # ly writes a per-boot session log to $HOME/ly-session.log by default;
  # relocate it to the XDG state dir so it doesn't clutter the home root.
  services.displayManager.ly.settings.session_log = ".local/state/ly-session.log";

  # Propagate cursor theme so xwayland-satellite and other non-niri
  # processes also pick up the custom cursor.
  #
  # NOTE: The same cursor theme is also set at the user level in
  # home/theming.nix (GTK cursor, dconf). Keep both in sync if changing.
  environment.sessionVariables = {
    XCURSOR_THEME = "volantes_cursors";
    XCURSOR_SIZE = "24";

    # WebKitGTK 2.54.3 paints a blank webview on the Alder Lake iGPU (UHD GT2,
    # i915) — Handy's window shows its native chrome and the "Update Checking
    # Disabled" label but no page content. Iris Plus (venus) is unaffected, and
    # disabling the zero-copy DMA-BUF renderer restores the full UI there. Cost
    # is a copy per frame in WebKit apps, which is nothing next to a blank window.
    WEBKIT_DISABLE_DMABUF_RENDERER = "1";
  };

  # ---------------------------------------------------------------------------
  # niri config — symlinked via home-manager (./symlinks.nix)
  # ---------------------------------------------------------------------------
  # ~/.config/niri/config.kdl is a symlink managed by home-manager
  # via xdg.configFile pointing at ~/nixos-dotfiles/config/niri/config.kdl.
  #
  # Edits you make to keybinds, gaps, layouts etc. write directly into git.
  # To checkpoint: cd ~/nixos-dotfiles && git commit -am "update niri config"
  # ---------------------------------------------------------------------------
}
