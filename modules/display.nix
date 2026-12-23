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

    # Handy's window renders blank (native chrome only, no webview content) on
    # this GPU. Both variables are required — measured, one at a time:
    #   WEBKIT_DISABLE_DMABUF_RENDERER=1 alone  -> still blank
    #   HANDY_GDK_BACKEND=wayland alone         -> still blank
    #   both                                    -> full settings UI
    # The GPU cannot do WebKit's zero-copy DMA-BUF path, and at login DISPLAY=:0
    # makes GDK pick XWayland, whose surface then never paints; Handy applies
    # HANDY_GDK_BACKEND to GTK before init, so forcing wayland avoids that path.
    # Do not drop either one on the assumption it was redundant.
    WEBKIT_DISABLE_DMABUF_RENDERER = "1";
    HANDY_GDK_BACKEND = "wayland";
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
