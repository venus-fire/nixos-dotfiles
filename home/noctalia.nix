{ inputs, config, lib, ... }:

let
  repo = "/home/venus/Documents/nixos-dotfiles";

  # Snapshots written by `noctalia-backup` (scripts/noctalia-backup.sh).
  settingsSnapshot = "${repo}/config/noctalia/settings.toml";
  pluginsSnapshot = "${repo}/config/noctalia/plugins";

  stateDir = "${config.xdg.stateHome}/noctalia";
in
{
  imports = [ inputs.noctalia.homeModules.default ];

  # NOTE: The option was renamed upstream from `programs.noctalia-shell`
  #       to `programs.noctalia`. systemd service is now built-in.
  programs.noctalia = {
    enable = true;
    systemd.enable = true;

    # v5 config model:
    #   - settings = { } below means the module generates NO config.toml;
    #     noctalia runs on its built-in defaults plus runtime state.
    #   - Runtime settings (Settings UI) are written by noctalia itself to
    #     ~/.local/state/noctalia/settings.toml — a plain writable file that
    #     survives rebuilds, so GUI changes are NOT stored in this repo.
    #   - Plugins are managed with `noctalia msg plugins` (v5 .luau format,
    #     plugin_api 3) and live under ~/.local/state/noctalia/plugins/.
    #
    # To make settings reproducible, copy values from settings.toml into the
    # `settings` attrset below; the module validates them at build time and
    # generates ~/.config/noctalia/config.toml (still overridable at runtime).
    settings = { };
  };

  # ---- Fresh-machine restore of runtime state --------------------------------
  # settings.toml and plugins/ live under ~/.local/state and are never touched
  # by a rebuild, so a fresh clone starts noctalia on built-in defaults — the
  # customizations are in config/noctalia/, but nothing copied them into place.
  #
  # This seeds them once, on the first activation where the live file is
  # missing. After that the live file always wins: the Settings UI rewrites it
  # with temp+rename, so it must never be a symlink and must never be
  # overwritten by a rebuild. Refresh the snapshot with `noctalia-backup`.
  #
  # Consequence worth knowing: on a machine that already has a live
  # settings.toml — every machine except a brand-new one — pulling the repo
  # changes nothing here. Going the other way is deliberate:
  #   scripts/noctalia-backup.sh --restore    (`noctalia-restore` alias)
  # which backs up the live file, validates the snapshot, and copies it in; the
  # running shell has to be restarted for it to take effect.
  home.activation.noctaliaRestoreState =
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      state="${stateDir}"

      if [ ! -e "$state/settings.toml" ] && [ -f "${settingsSnapshot}" ]; then
        mkdir -p "$state"
        cp -f "${settingsSnapshot}" "$state/settings.toml"
        echo "noctalia: seeded settings.toml from the dotfiles snapshot"
      fi

      if [ -d "${pluginsSnapshot}" ]; then
        mkdir -p "$state/plugins"
        cp -R -n "${pluginsSnapshot}/." "$state/plugins/" || true
      fi
    '';
}
