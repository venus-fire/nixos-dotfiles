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
for niri, noctalia, little-coder and a zshrc fragment.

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
