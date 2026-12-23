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
    # this GPU when GDK picks XWayland: at login DISPLAY=:0 is set, and the
    # WebKitGTK surface never paints. Handy reads HANDY_GDK_BACKEND and applies it
    # to GTK before init, so forcing the Wayland backend fixes it — verified by
    # screenshot with DISPLAY still present. Nothing else reads this name, so
    # setting it session-wide only affects Handy.
    # (WEBKIT_DISABLE_DMABUF_RENDERER=1 does NOT fix this — tested, window stayed
    # blank, which is the tell that the backend, not the renderer, is at fault.)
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
