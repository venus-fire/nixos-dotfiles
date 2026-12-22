# =============================================================================
# home/maintenance.nix — rebuild helper + low-disk-space watcher
# =============================================================================
# Two small pieces of housekeeping that belong together because they both exist
# to keep rebuilds from going wrong quietly:
#
#   rebuild            scripts/nixos-rebuild.sh — `nixos-rebuild switch` with the
#                      live hardware-config override, a progress bar, a preflight
#                      free-space check and a Noctalia notification at the end.
#
#   disk-space-watch   scripts/disk-space-watch.sh — systemd user timer that
#                      notifies on ok -> warn -> crit transitions. Useful because
#                      the Nix store eats the same volume everything else lives
#                      on, and "disk full" usually surfaces mid-build.
#
# Both scripts are plain files in the repo (same convention as
# scripts/noctalia-backup.sh and scripts/yt-summarize.sh), so editing them takes
# effect immediately with no rebuild. They are deliberately not symlinked into
# ~/.local/bin — the alias points at the checkout.
{ config, pkgs, ... }:

let
  scriptDir = "${config.home.homeDirectory}/Documents/nixos-dotfiles/scripts";
in
{
  programs.zsh.shellAliases = {
    rebuild = "${scriptDir}/nixos-rebuild.sh";
    disk-space-watch = "${scriptDir}/disk-space-watch.sh";
  };

  systemd.user.services.disk-space-watch = {
    Unit = {
      Description = "Notify when free disk space drops below the warning threshold";
      Documentation = [ "file://${scriptDir}/disk-space-watch.sh" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${scriptDir}/disk-space-watch.sh";
      # The user manager's PATH is snapshotted at login and can predate the
      # current profile generation; list the profile explicitly so `noctalia` is
      # always findable.
      Environment = [ "PATH=${config.home.homeDirectory}/.nix-profile/bin:/etc/profiles/per-user/${config.home.username}/bin:/run/current-system/sw/bin:/usr/bin" ];
    };
  };

  systemd.user.timers.disk-space-watch = {
    Unit.Description = "Check free disk space every 30 minutes";
    Timer = {
      # Not at boot: the first minutes are the busiest, and this check watches a
      # slow-moving condition, not a boot-time race.
      OnBootSec = "10min";
      OnUnitActiveSec = "30min";
      Unit = "disk-space-watch.service";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
