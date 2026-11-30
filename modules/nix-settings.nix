# =============================================================================
# modules/nix-settings.nix — Nix daemon configuration
# =============================================================================
# Nix settings that apply to the whole Nix daemon: experimental features,
# unfree package policy, substituters, etc.
# =============================================================================

{ ... }:

{
  # Required for the flake-based workflow (nixos-rebuild --flake, nix flake ...)
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Allow packages with unfree licenses (e.g. Steam, VS Code, unfree firmware)
  nixpkgs.config.allowUnfree = true;

  # Hardlink identical files between store paths as they are added (and when
  # `nix store optimise` runs). Without this every duplicate copy of a shared
  # file — llvm libs, python stdlib, Qt — costs full disk space again; with it
  # the store deduplicates them down to one physical copy.
  nix.settings.auto-optimise-store = true;

  # Run `nix store optimise` on a weekly timer, so paths that become
  # optimisable later (after a new generation is built) get deduplicated too.
  nix.optimise.automatic = true;
}
