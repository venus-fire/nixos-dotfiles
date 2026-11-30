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

Never run `nixos-rebuild` here. There is no NixOS to rebuild and no root on this
host that could apply it.

Check whether the working tree is clean before committing, because this is also
edited from the other machine and a push can be rejected.
