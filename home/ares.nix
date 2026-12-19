# =============================================================================
# home/ares.nix — Ares desktop AppImage: keep it current, unattended
# =============================================================================
# WHY THIS EXISTS
#
# Ares (the Hermes desktop client) ships a Linux x86_64 AppImage on
# github.com/rusty4444/ares releases. It is not nixpkgs-packaged, so a rebuild
# cannot update it, and hand-downloading every release is worse. This module
# runs scripts/ares-release-watch.sh on a 30-minute timer:
#
#   * asks `gh release view` for the latest tag and its AppImage asset;
#   * exits silently when the newest AppImage is already installed;
#   * otherwise downloads it plus SHA256SUMS-linux and installs nothing unless
#     sha256sum -c passes;
#   * drops it in ~/Applications, repoints the stable symlink
#     ~/Applications/Ares-AppImage at it, and keeps one previous build for a
#     rollback.
#
# The symlink is the contract: a desktop entry's Exec= (or a wrapper script)
# points at ~/Applications/Ares-AppImage, so every future release is picked up
# with no edit and no rebuild. This module owns that whole chain — launcher
# (scripts/ares-appimage.sh), desktop entry, icon, and the app-scoped emoji
# fontconfig fix in config/ares/fonts.conf.
#
# ONE-TIME SETUP on the host: the script needs a GitHub token for the private
# -release API path or the public one. Run `gh auth login` once as venus, or
# put GH_TOKEN in ~/.config/ares-release-watch.env if the repo is private.
# Without auth every tick exits 0 silently and nothing updates — check with
#   gh auth status
#
# NOTIFICATION: the script's stdout goes to the journal, not the desktop:
#   journalctl --user -u ares-release-watch -n 20
# Nothing pops up. Add notify-send to the unit if a banner is wanted.
#
# TIMER, NOT CRON: systemd already runs this. Do not also add a crontab entry
# or a copy of the script to ~/.local/bin — two updaters race on the symlink.
{ config, pkgs, ... }:

let
  # Repo source of truth; the script carries no PATH of its own and expects
  # the wrapper below to supply its tools.
  watcher = pkgs.writeShellApplication {
    name = "ares-release-watch";
    runtimeInputs = with pkgs; [
      gh            # release view / release download, and its auth token
      python3       # parses the release JSON
      coreutils     # sha256sum, sort -V, ln, mv, mktemp, chmod
      findutils     # xargs (prune old builds)
      gnugrep       # grep of SHA256SUMS-linux
    ];
    text = builtins.readFile ../scripts/ares-release-watch.sh;
    # writeShellApplication runs shellcheck and fails the build on any finding.
    # SC2012 ("use find instead of ls") fires on the two deliberate `ls` calls:
    # one sorts installed builds by version, one prunes by mtime. Both are
    # readable and correct; `find` would make them worse.
    excludeShellChecks = [ "SC2012" ];
  };

  # GH_TOKEN from an optional env file, so a token need not live in the unit.
  envFile = "${config.home.homeDirectory}/.config/ares-release-watch.env";
in
{
  home.packages = [
    watcher
    # Emoji fallback: the fonts.conf below rejects Noto Color Emoji's COLRv1
    # build, and Twemoji is what Skia can colour. Without this the AppImage gets
    # no emoji at all on a fresh machine.
    pkgs.twemoji-color-font
  ];

  # ---- Launcher + desktop integration -------------------------------------
  # Everything below points at ~/.local/bin/ares-appimage.sh, which execs the
  # stable ~/Applications/Ares-AppImage symlink. That indirection is the whole
  # point: a new release is picked up by the timer with no edit and no rebuild.
  #
  # Executable bit matters — home-manager copies the file into the store and
  # links it, and a non-executable link is a dead desktop entry.
  home.file.".local/bin/ares-appimage.sh" = {
    source = ../scripts/ares-appimage.sh;
    executable = true;
  };

  # Emoji fix, scoped to this app only (see config/ares/fonts.conf).
  xdg.configFile."ares/fonts.conf".source = ../config/ares/fonts.conf;

  # Icon is vendored from the AppImage (256x256 RGBA); Icon= in the desktop
  # entry resolves it by name from the hicolor theme.
  xdg.dataFile."icons/hicolor/256x256/apps/com.hermesagent.ares.png".source =
    ../config/ares/ares-icon.png;

  xdg.dataFile."applications/com.hermesagent.ares.desktop".source =
    ../config/ares/com.hermesagent.ares.desktop;

  # hermes:// links open in Ares. Requires mimeApps management to be on;
  # enable = true is idempotent, so this cannot clash with another module.
  xdg.mimeApps = {
    enable = true;
    defaultApplications."x-scheme-handler/hermes" = "com.hermesagent.ares.desktop";
  };

  systemd.user.services.ares-release-watch = {
    Unit = {
      Description = "Install a newer Ares Linux AppImage (sha256-verified)";
      Documentation = [ "https://github.com/rusty4444/ares/releases" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${watcher}/bin/ares-release-watch";
      # Oneshot + network: a slow GitHub response should not cascade.
      TimeoutStartSec = "5min";
      # ~/Applications and ~/.local/state must exist for the unit's user.
      WorkingDirectory = "%h";
      EnvironmentFile = "-${envFile}";
    };
  };

  systemd.user.timers.ares-release-watch = {
    Unit.Description = "Poll the Ares release feed every 30 minutes";
    Timer = {
      # First check shortly after login, then every 30 minutes after each run
      # completes (OnUnitActiveSec), so a slow download never overlaps itself.
      OnBootSec = "5min";
      OnUnitActiveSec = "30min";
      Unit = "ares-release-watch.service";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
