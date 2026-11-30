# =============================================================================
# home/hermes.nix — Hermes Agent gateway as a declarative systemd user unit
# =============================================================================
# WHY THIS EXISTS
#
# `hermes --tui` ensures a gateway: if none is running it spawns one as an
# unsupervised child (its own stdout, `--idle-exit`, dies with the client
# tree), and if one IS running it attaches to it — even one started before
# a rebuild. So after `nix flake update hermes-agent` + switch, the old
# gateway keeps serving the OLD store path, and anything it reports about
# itself (the dashboard's "N commits behind" banner) stays stale until the
# process exits.
#
# The unit below makes the gateway a systemd-owned service instead:
#
#   * its ExecStart path is the hermes build in the CURRENT generation. A
#     rebuild that bumps hermes changes the unit file, and home-manager's
#     systemd activation (modules/systemd-activate.sh) restarts every active
#     unit whose file differs between generations. Bumping hermes in the
#     flake therefore restarts the gateway as part of the switch, with no
#     manual step;
#   * it starts at login (default.target), independent of any TUI;
#   * the CLI manages it as a real service (`hermes gateway status/stop`),
#     and the TUI attaches to it instead of spawning its own.
#
# UNIT NAME — must stay `hermes-gateway`: the CLI's service discovery probes
# exactly that name (gateway_runtime_service._systemd, profile suffix for
# non-default HERMES_HOME). A differently named unit is invisible to the CLI,
# which would then start a second, unsupervised gateway alongside it.
#
# ENVIRONMENT — the CLI verifies a unit's identity from systemctl properties
# before attaching or stopping it: HERMES_HOME in the unit's Environment= must
# resolve to the same profile directory the CLI uses, and ExecStart must be a
# plain `hermes gateway run` command line (no EnvironmentFile, no ExecStartPre).
{ pkgs, ... }:

let
  # Hermes with the Exa extras baked in — the same build the system profile
  # installs (defined once in flake.nix's overlay.default).
  hermes = pkgs.hermes;

  # Must match the profile's real HERMES_HOME, or the CLI refuses to attach
  # (`profile_mismatch`) and falls back to spawning its own gateway.
  hermesHome = "/home/venus/.hermes";

  # PATH for the gateway and everything it launches (the agent's terminal
  # tool inherits this, so give it a login-shell-equivalent PATH):
  #   - the hermes build first, so `hermes` resolves to this generation's
  #     package rather than whatever the system profile links to;
  #   - the system profile and the per-user profile, as a login shell has
  #     them (git, ripgrep, python3, node, ... live there).
  # The hermes wrapper appends the rest of its own tool bins (node, ffmpeg,
  # openssh, wl-clipboard, ...) at exec time.
  unitPath = "${hermes}/bin:/run/current-system/sw/bin:/etc/profiles/per-user/venus/bin";
in
{
  systemd.user.services.hermes-gateway = {
    Unit = {
      Description = "Hermes Agent gateway";
      After = [ "default.target" ];
    };

    Install.WantedBy = [ "default.target" ];

    Service = {
      Type = "simple";
      Environment = [
        "HERMES_HOME=${hermesHome}"
        "PATH=${unitPath}"
      ];
      # `run` explicitly (the bare `gateway` default) keeps the CLI's
      # command-line verification unambiguous; --quiet keeps the journal to
      # warnings/errors instead of the full startup banner.
      ExecStart = "${hermes}/bin/hermes gateway run --quiet";
      WorkingDirectory = "/home/venus";

      # Stay up: the gateway is the dashboard and the agent runtime.
      # (A stop from `hermes gateway stop` / a rebuild is deliberate and is
      # not restarted until the next start request.)
      Restart = "always";
      RestartSec = 5;
    };
  };
}
