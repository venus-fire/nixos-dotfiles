{
  config,
  pkgs,
  lib,
  ...
}:

{
  # Firefox is the default browser.
  #
  # Why this needs saying at all: with no explicit default anywhere, `xdg-mime
  # query default text/html` answered `chromium-browser.desktop` — it falls back
  # to the first handler in `/run/current-system/sw/share/applications/
  # mimeinfo.cache`, which lists `text/html=chromium-browser.desktop;
  # firefox.desktop;librewolf.desktop;`. Nothing in the repo chose that; it is
  # just the order the system generated. ~/.config/mimeapps.list is the
  # highest-precedence source, so declaring the entries here settles it.
  #
  # `enable = true` is also set in home/ares.nix for the hermes:// handler and is
  # idempotent — two modules setting it is fine, and the per-MIME defaults from
  # both modules merge.
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/html" = "firefox.desktop";
      "application/xhtml+xml" = "firefox.desktop";
      "x-scheme-handler/http" = "firefox.desktop";
      "x-scheme-handler/https" = "firefox.desktop";
      "x-scheme-handler/about" = "firefox.desktop";
      "x-scheme-handler/unknown" = "firefox.desktop";
    };
  };

  # For tools that consult $BROWSER instead of the MIME database: `gh auth login
  # --web`, python's webbrowser module, most editors' "open in browser", and
  # anything else that shells out. Without it they fall back to their own guess
  # (usually xdg-open, which is now correct anyway) — this closes the gap for the
  # ones that read the variable only.
  home.sessionVariables.BROWSER = "firefox";
}
