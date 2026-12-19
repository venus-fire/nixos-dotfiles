# nixos-dotfiles

NixOS flake for a host named `venus`, published at
https://github.com/venus-fire/nixos-dotfiles.

This host is not NixOS. It runs Bazzite, so nothing here is built or activated on
this machine; edits are committed and pushed, then applied on the NixOS box.

## Layout

`flake.nix` is the entry point and carries the rebuild instructions in its header
comments. `configuration.nix` is the top level system config. `modules/` holds one
file per concern: boot, display, hardware, locale, networking, i2pd, kali-tools,
meshchatx, freenet, nix-settings and others. `home/` holds the Home Manager side,
including `himalaya.nix` and `llm.nix`. `config/` holds dotfiles that get linked,
for niri, noctalia, little-coder and a zshrc fragment. `scripts/` holds shell tools
that Nix wraps into packages or runs from the repo.

Ares (the Hermes desktop client) is a GitHub-released AppImage, outside nixpkgs.
`home/ares.nix` installs `scripts/ares-release-watch.sh` as `ares-release-watch`
and runs it on a systemd **user timer** every 30 minutes: it installs a newer
`Ares-<version>-x86_64.AppImage` into `~/Applications`, verifies it against
`SHA256SUMS-linux`, repoints the `~/Applications/Ares-AppImage` symlink, and keeps
one previous build. It needs `gh auth login` once as venus; without it every tick
exits silently and nothing updates. Output goes to
`journalctl --user -u ares-release-watch`. Do not add a crontab entry or a copy in
`~/.local/bin` — two updaters race on the symlink.

The same module owns desktop integration: `scripts/ares-appimage.sh` (installed to
`~/.local/bin`, execs the stable symlink), `config/ares/com.hermesagent.ares.desktop`,
a vendored 256px icon, and `config/ares/fonts.conf` — an app-scoped fontconfig that
rejects the **Noto Color Emoji** family so Flutter/Skia falls back to Twemoji
(CBDT), which it can colour; COLRv1 comes out as white outlines otherwise. The rule
rejects by family, not by file path, so it holds on both Bazzite and NixOS.
`pkgs.twemoji-color-font` is pulled in for that fallback. `hermes://` links are
registered to the desktop entry via `xdg.mimeApps`.

Rebuild on the NixOS host:

```sh
sudo nixos-rebuild switch --flake .#venus
```

Dry run that does not activate:

```sh
nixos-rebuild build --flake .#venus
```

## Rules

`flake.lock` is generated. Change inputs with `nix flake update`, not by hand.

Runtime state that a rebuild cannot own: noctalia's Settings UI writes
`~/.local/state/noctalia/settings.toml` and installs plugins under
`~/.local/state/noctalia/plugins/`. Neither can be symlinked (temp+rename writes
replace a symlink). `noctalia-backup` snapshots both into `config/noctalia/`, and
`home/noctalia.nix` seeds them back on the first activation where the live file is
missing, so a fresh clone starts from the snapshot instead of stock defaults.
Going forward the direction of the copy is snapshot-from-live; the seed only
ever fires when the live path does not exist.

Noctalia's theme templates in `config/noctalia/config.toml` point at
`~/dev/noctalia-firefox-template` and `~/dev/noctalia-templates`, which are not in
this repo. A new machine gets those blocks with dead `input_path`s until the
directories are copied over — check them with `ls` after a fresh clone.

Never run `nixos-rebuild` here. There is no NixOS to rebuild and no root on this
host that could apply it.

Check whether the working tree is clean before committing, because this is also
edited from the other machine and a push can be rejected.
