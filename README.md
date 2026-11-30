# nixos-dotfiles

The NixOS configuration for a host named `venus`, kept as a flake so the whole system
is one revisioned tree instead of a hand-edited `/etc/nixos`.

Published at https://github.com/venus-fire/nixos-dotfiles.

This machine is not the target. It runs Bazzite, so nothing here builds or activates
locally: edits are committed and pushed here, then applied on the NixOS box.

## Using it

On the NixOS host, from this directory:

```sh
sudo nixos-rebuild switch --flake .#venus
```

Build without activating, which is the safe way to test a change:

```sh
nixos-rebuild build --flake .#venus
```

## What is where

`flake.nix` is the entry point, and its header comments walk through the rebuild
commands and the fresh-install case. `configuration.nix` is a thin module hub that
imports everything under `modules/`. Each module owns one concern: boot, networking,
locale, users, hardware, display, i2pd, kali-tools, freenet, meshchatx, osint tools and
so on. `home/` is the Home Manager side, including `himalaya.nix` for mail and `llm.nix`
for the local model setup. `config/` holds dotfiles that get linked into place, for
niri, noctalia, little-coder and a zshrc fragment.

Two things are deliberately not in the repo. The hardware scan is a flake input, so
evaluation stays pure and no `--impure` flag is needed. Secrets are not committed at
all.

## Updating

Inputs are locked in `flake.lock`. Move them with `nix flake update`, never by editing
the lock file.

The working tree is also edited from the other machine, so check `git status` and pull
before committing; a push over someone else's commit is how a rebuild ends up testing
something nobody wrote.
