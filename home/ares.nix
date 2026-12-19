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
# The symlink is the contract: point a desktop entry's Exec= (or a wrapper
# script) at ~/Applications/Ares-AppImage and every future release is picked
# up with no edit and no rebuild.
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
  home.packages = [ watcher ];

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
