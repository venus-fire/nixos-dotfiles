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

Ares (the Hermes desktop client) is released on GitHub, outside nixpkgs. It ships
both an AppImage and a plain `ares-<version>-linux-x86_64.tar.gz`; **the tarball is
what we package**, because an AppImage mounts a squashfs through FUSE at every
launch and its extract-and-run fallback dies on a noexec `/tmp`.
`pkgs/ares/default.nix` fetches that tarball (hash taken from upstream's
`SHA256SUMS-linux`), unpacks the Flutter bundle, and patches the ELF
interpreter/RUNPATH into the store with `autoPatchelfHook`. `home/ares.nix`
installs `pkgs.ares` with `fontsConf = config/ares/fonts.conf` and registers
`hermes://` through `xdg.mimeApps`. The bundle's own `.desktop` and hicolor icons
are installed by the package, so the repo keeps no copy of either. `nix build .#ares`
builds it standalone; updating is a version+hash bump per the derivation header.

Two dependency facts worth keeping: `libdartjni.so` links `libjvm.so`, which lives
under `${jre_headless}/lib/openjdk/lib/server` — outside autoPatchelfHook's default
search path, so the derivation adds it in `preFixup` — and the bundled
`libwebrtc.so` / `libaudioplayers_linux_plugin.so` pull libgbm, libdrm, libX* and
gstreamer app/base.

`config/ares/fonts.conf` is an app-scoped fontconfig, exported by the package's
wrapper as `FONTCONFIG_FILE`: it rejects the **Noto Color Emoji** family so
Flutter/Skia falls back to Twemoji (CBDT), which it can colour — COLRv1 comes out
as white outlines otherwise. The rule rejects by family, not by file path, so it
holds on both Bazzite and NixOS. `pkgs.twemoji-color-font` is pulled in for that
fallback.

The window is deliberately **frameless**: the app's own `my_application.cc` builds
a `GtkHeaderBar` and installs it with `gtk_window_set_titlebar()`, so every launch
got an "Ares + ✕" strip above Flutter's surface. `GTK_CSD=0` cannot remove it (it
only suppresses decorations GTK adds itself), so `pkgs/ares/no-csd-titlebar.c` is
preloaded via `--suffix LD_PRELOAD` and makes that call a no-op; GTK then draws
nothing and niri draws no server-side decorations. Pass `removeTitlebar = false`
to get the titlebar back — note that also means no ✕ button, so close with the
compositor binding.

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
The default direction of the copy is snapshot-from-live, and the seed only ever
fires when the live path does not exist — which is why pulling the repo onto a
machine that has already run noctalia changes nothing. That case is explicit:
`noctalia-restore` (`scripts/noctalia-backup.sh --restore`) backs up the live
file, validates the snapshot, copies settings and plugins in, and warns that the
running shell must be restarted because it rewrites settings.toml from memory.
`noctalia-state-diff` (`--status`) compares the two sides without writing.

Commit the noctalia snapshot from ONE machine only, and treat that machine as the
author of the shared theme. A second machine that also runs `noctalia-backup` and
commits produces two divergent edits to `config/noctalia/settings.toml` — the push
is rejected and the pull rebase conflicts on that file. Elsewhere the direction is
`noctalia-restore`, never a local snapshot commit.

Noctalia's theme templates in `config/noctalia/config.toml` point at
`~/dev/noctalia-firefox-template` and `~/dev/noctalia-templates`, which are not in
this repo. A new machine gets those blocks with dead `input_path`s until the
directories are copied over — check them with `ls` after a fresh clone.

`hardware-config` is a `path:` flake input, so `flake.lock` pins the CONTENT hash
of `/etc/nixos/hardware-configuration.nix`. Each machine's copy is different, so a
lock committed from one machine makes every evaluation on the other die with
`NAR hash mismatch in input 'path:/etc/nixos/hardware-configuration.nix'`. That is
not a broken repo and not a reason to bump the lock: pass the override per build,
which is what `rebuild` does automatically —

```sh
sudo nixos-rebuild switch --flake .#venus \
  --override-input hardware-config path:/etc/nixos/hardware-configuration.nix
```

A hand-run `nixos-rebuild` without it will fail this way after any push from the
other machine. `nix eval` needs the same flag.

This IS NixOS (host `venus`, 26.05) with a working `nixos-rebuild` and
`/run/current-system`. Builds are non-root (`nixos-rebuild build --flake .#venus`
plus the override above); switching needs sudo and is the user's to run — a
`switch` restarts `hermes-gateway` and kills any live agent turn.

Check whether the working tree is clean before committing, because this is also
edited from the other machine and a push can be rejected.

## SSH between machines

`modules/services.nix` enables `services.openssh` key-only (`PasswordAuthentication
= false`, root refused, port 22 opened on the LAN), and `modules/users.nix` holds the
authorized public key. The private half is `~/.ssh/id_ed25519` on venus (comment
`hermes@venus nixos-dotfiles`), so an agent shell on venus can reach the other
machine without a console: `ssh -o StrictHostKeyChecking=accept-new venus@<lan-ip>`.
To grant a new machine access, add its public key to `modules/users.nix` and
rebuild — never hand-edit `~/.ssh/authorized_keys` on the target, which a reinstall
would lose.

### bazzite (the desktop) as an SSH target

bazzite is Bazzite/ostree, not NixOS, so it is not built from this repo — but it
serves SSH with the same key. Added 2026-12-26:

- Keypair: `~/.ssh/id_ed25519` on bazzite, comment `venus@bazzite 2026-12-26`; the
  public half is the second entry in `modules/users.nix` (works both directions).
- Server config: `/etc/ssh/sshd_config.d/20-venus-keys.conf` (key-only, no root,
  `AllowUsers venus`). Hand-managed in `/etc`, so it survives ostree updates.
- Its own `~/.ssh/authorized_keys` holds the same public key, installed by
  `~/.hermes/cache/scratch/enable-sshd-bazzite.sh` (run with sudo).
- Reach it as `ssh venus@10.0.0.221` or `ssh venus@bazzite.local`.

## Screen streaming (Sunshine on bazzite → Moonlight here)

The desktop streams to this machine and to phones over the LAN. Added 2026-12-26:

- Host side is **Sunshine**, a Flatpak on bazzite (`dev.lizardbyte.app.Sunshine`,
  2026.914). Its config is `~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine.conf`
  with `capture = portal`, `encoder = nvenc`, `origin_pin_allowed = lan`. Ports
  47984–47990/tcp and 47998–48010/udp.
- **KMS capture is not available there and not wanted**: Flatpak is refused
  outright, the panel is `Vrr: incapable` / `HDR: incapable`, and CAP_SYS_ADMIN
  would buy about a frame. `capture = kwin` also fails because KWin only grants
  `zkde_screencast_unstable_v1` to an app whose permission desktop file it can
  see on the host. Portal capture is the supported path, one consent click.
- Client side is **`moonlight-qt`**, added to `modules/packages.nix` under Gaming.
  It is not in `home/*.nix` because it is a GUI app and system-wide is where the
  other desktop apps live.
- Pairing: open Moonlight, it discovers `bazzite` over avahi, then type the PIN
  the client shows into Sunshine's web UI at `https://bazzite:47990`.
