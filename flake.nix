# =============================================================================
# flake.nix — NixOS Flake entry point for host 'venus'
# =============================================================================
#
# A "flake" is a self-contained Nix project that declares its dependencies
# (inputs) and produces things (outputs) — in this case, a bootable NixOS
# system.  Flakes are the modern way to manage NixOS configurations and
# replace the older /etc/nixos/ approach with reproducible, lockable builds.
#
# REBUILD COMMAND (run from this directory or any subdirectory):
#   sudo nixos-rebuild switch --flake .#venus
#
#   - sudo          — most system changes need root
#   - nixos-rebuild — the standard NixOS rebuild tool
#   - switch        — activate the new config NOW (not just build it)
#   --flake .#venus — use the flake in the current dir (.), target host 'venus'
#
#   NOTE: no --impure flag needed — this machine's hardware config is a flake
#   input (see the 'hardware-config' input below), not an absolute-path import.
#
# DRY RUN (build only, don't activate — safe to test):
#   nixos-rebuild build --flake .#venus
#   Then check: ./result
#
# NEW MACHINE (first rebuild after a fresh NixOS install):
#   The hardware config is machine-specific and lock-sticky. After
#   nixos-generate-config writes /etc/nixos/hardware-configuration.nix,
#   refresh just that input, then rebuild:
#     nix flake lock --update-input hardware-config
#     sudo nixos-rebuild switch --flake .#venus
#   Skipping the refresh fails loudly (hash mismatch) — the flake never
#   silently reuses another machine's disk config.
#
# UPDATE THE FLAKE.LOCK (refresh ALL inputs to latest — also refreshes
# hardware-config; run only when you want to bump everything):
#   nix flake update
#
# ALTERNATIVE without any lock changes (always reads the LIVE hardware
# config, zero flake.lock churn — costs a flag on every rebuild):
#   sudo nixos-rebuild switch --flake .#venus \
#     --override-input hardware-config "path:/etc/nixos/hardware-configuration.nix"
#
# =============================================================================



# =============================================================================
# THE FLAKE ATTRIBUTE SET
# =============================================================================
# Everything in a flake lives inside a single attribute set { ... }.
# The two top-level keys are 'description' and 'inputs' and 'outputs'.
{
  # A short human-readable label — shows up in `nix flake metadata`.
  description = "NixOS from Scratch — venus configuration";



  # ===========================================================================
  # INPUTS — Where to fetch dependencies from
  # ===========================================================================
  # Each input is a URL to a Git repo or tarball.  The exact version of every
  # input is recorded in flake.lock, so builds are reproducible.  Run
  #   nix flake update
  # to bump everything to the latest commit on the branch specified here.
  inputs = {

    # -------------------------------------------------------------------------
    # nixpkgs — The Nix Packages collection (the entire NixOS & Home Manager
    #           package universe: every program, library, kernel module, etc.)
    # -------------------------------------------------------------------------
    # This is the single most important input.  Pinning to a specific branch
    # (nixos-26.05) means you get stable, tested package versions.  Every other
    # input that also uses nixpkgs should be told to "follow" this one so that
    # everything compiles against the same package set — otherwise you can get
    # version mismatches that cause subtle build failures.
    nixpkgs.url = "nixpkgs/nixos-26.05";

    # -------------------------------------------------------------------------
    # home-manager — Declarative user environment
    # -------------------------------------------------------------------------
    # Home Manager lets you configure user-level things: shell aliases, Git
    # config, GTK themes, background services, and user packages — all in Nix.
    # Without it you'd have to set all that up by hand or with dotfile scripts.
    # It's tied to release-26.05 so its API is compatible with nixos-26.05.
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";

      # "follows" tells Nix: "don't fetch a separate copy of nixpkgs for
      # home-manager; use the one I already declared above."  This avoids
      # having two different nixpkgs versions in the same build, which can
      # cause subtle incompatibilities (e.g., a home-manager module expecting
      # a package API that doesn't exist in the system's nixpkgs).
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # -------------------------------------------------------------------------
    # noctalia — QtQuick desktop shell (bar, launcher, lock screen, widgets)
    # -------------------------------------------------------------------------
    # Noctalia Shell replaces the traditional desktop environment.  It provides
    # a status bar (with battery, Wi-Fi, clock, audio, etc.), an app launcher,
    # notification centre, lock screen, and desktop widgets — all running on
    # top of a Wayland compositor like niri.
    # Its nixpkgs is also pinned to the same one we use, for the same reason
    # as home-manager above.
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";

      # Again: use OUR nixpkgs, not Noctalia's own copy.  This is important
      # because Noctalia pulls in Qt and KDE libraries that must match what
      # the rest of the system uses.
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # -------------------------------------------------------------------------
    # hermes-agent — CLI AI assistant by Nous Research
    # -------------------------------------------------------------------------
    # The CLI AI assistant installed system-wide. It's a terminal program that
    # can read/write files, execute shell commands, search the web, and more.
    # NOTE: We don't use 'follows' here because Hermes doesn't have its own
    # nixpkgs input that needs overriding.  If it did, we'd add it.
    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
    };

    # -------------------------------------------------------------------------
    # nixpkgs-unstable — bleeding-edge nixpkgs for individual package overrides
    # -------------------------------------------------------------------------
    # Pinned separately so we can pull select packages (like handy) from
    # unstable without moving the entire system off nixos-26.05.
    nixpkgs-unstable.url = "nixpkgs/nixos-unstable";

    # -------------------------------------------------------------------------
    # synatudor — Synaptics 06cb:00be fingerprint reader driver
    # -------------------------------------------------------------------------
    # The Yoga C940's fingerprint sensor is a Synaptics "Tudor"/Prometheus chip.
    # It is match-in-sensor (matching happens in the sensor's own firmware over
    # an undocumented encrypted channel), so there is no kernel driver and
    # upstream libfprint marks this USB ID unsupported.  Popax21/synaTudor works
    # around that by runtime-relinking the proprietary Windows driver as a
    # libfprint TOD module; this input wraps that in a NixOS module.
    #
    # No 'follows' needed: the module has no nixpkgs input of its own (it takes
    # libfprint-tod and friends from OUR pkgs via callPackage).
    #
    # Enabled in ./modules/fingerprint.nix.
    synatudor.url = "github:lew/nixos-06cb-00be-fingerprint-sensor";

    # -------------------------------------------------------------------------
    # hardware-config — THIS MACHINE's hardware configuration (path input)
    # -------------------------------------------------------------------------
    # NixOS generates /etc/nixos/hardware-configuration.nix on every fresh
    # install (nixos-generate-config). Importing it as a path INPUT (instead
    # of an absolute-path import in configuration.nix) keeps evaluation PURE,
    # so rebuilds need no --impure flag. The path is the same on every
    # machine; the content is always the machine-local copy.
    # configuration.nix imports inputs.hardware-config.outPath (the input
    # value is an attrset carrying outPath/narHash/lastModified).
    #
    # IMPORTANT: path inputs are locked. After installing a NEW machine (or
    # regenerating the hardware config) refresh this input once — otherwise
    # eval fails loudly (hash mismatch / missing store copy):
    #   nix flake lock --update-input hardware-config
    #   (running `nix flake update` also refreshes it, along with bumping
    #    every other input to latest — see the header for --override-input)
    hardware-config = {
      url = "path:/etc/nixos/hardware-configuration.nix";
      flake = false;
    };

    # -------------------------------------------------------------------------
    # freenet-core — Decentralized P2P platform (Rust rewrite)
    # -------------------------------------------------------------------------
    # Rust-based peer-to-peer runtime for decentralized applications (River chat,
    # Atlas sites, Raven microblogging, etc.). Provides the `freenet` node binary
    # that runs the network daemon and serves the local dashboard.
    freenet-core = {
      url = "github:freenet/freenet-core";

      # Use our nixpkgs (nixos-26.05) so the Rust toolchain and libraries are
      # compatible with the rest of the system. Without this, freenet-core would
      # pull nixpkgs-unstable (its own input), which could cause build mismatches.
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };  # <-- end of inputs



  # ===========================================================================
  # OUTPUTS — What this flake produces
  # ===========================================================================
  # The 'outputs' function receives all the inputs declared above, plus 'self'
  # (this flake itself).  It must return an attribute set.  Here we produce
  # a NixOS system configuration named 'venus' and a standalone package.
  #
  # The destructuring pattern 'inputs@{ self, nixpkgs, nixpkgs-unstable, home-manager, ... }'
  # means:
  #   - 'self' and 'nixpkgs' and 'home-manager' are bound as named variables
  #   - 'inputs' is the ENTIRE input set (so we can pass 'inherit inputs' to
  #     modules that need access to ALL inputs, like the packages module which
  #     uses 'inputs.hermes-agent')
  outputs = inputs@{ self, nixpkgs, nixpkgs-unstable, home-manager, ... }:

  # Single nixpkgs-unstable instance shared by NixOS modules (specialArgs) and
  # home-manager modules (extraSpecialArgs), so both see the same pkgs.
  let
    pkgs-unstable = import nixpkgs-unstable {
      system = "x86_64-linux";
      config.allowUnfree = true;
    };
  in
  {

    # -------------------------------------------------------------------------
    # nixosConfigurations.venus — The NixOS system definition
    # -------------------------------------------------------------------------
    # 'nixosConfigurations' is a special output name that nixos-rebuild looks
    # for.  The attribute name 'venus' matches the hostname and is what you
    # pass after the '#' in '--flake .#venus'.
    nixosConfigurations.venus = nixpkgs.lib.nixosSystem {

      # ---- Target architecture ----
      # x86_64-linux is standard 64-bit Intel/AMD.  On an ARM Mac or Raspberry
      # Pi this would be 'aarch64-linux'.
      system = "x86_64-linux";

      # ---- Extra arguments passed to ALL modules ----
      # Without this, modules (like ./modules/packages.nix) would have no way
      # to access 'inputs.hermes-agent' or 'inputs.noctalia'.  NixOS modules
      # normally only receive { config, pkgs, lib, ... }.  We use specialArgs
      # to additionally inject the full input set under the name 'inputs' and
      # a second nixpkgs instance under 'pkgs-unstable' for packages only
      # available in nixos-unstable (e.g. handy).
      specialArgs = {
        inherit inputs pkgs-unstable;
      };

      # ---- Module list ----
      # Modules are Nix files or attribute sets that get merged together.
      # Each module sets some of the options defined in nixpkgs or in other
      # modules.  Order generally doesn't matter — NixOS handles merging via
      # the module system (declarative, not imperative).
      modules = [

        # Apply our overlay so pkgs.little-coder resolves everywhere,
        # including home-manager (useGlobalPkgs = true).
        { nixpkgs.overlays = [ self.overlays.default ]; }

        # Our main system-level configuration file.  It imports all the
        # individual concern-based modules from ./modules/ for readability.
        ./configuration.nix

        # ----- Home Manager integration --------------------------------------
        # The home-manager NixOS module adds new NixOS options under
        # 'home-manager.*' and sets up the machinery to build user profiles.
        home-manager.nixosModules.home-manager

        # This inline module configures home-manager's own options for our
        # user.  It's written as an attribute set (anonymous module) rather
        # than a separate file because it's tightly coupled to the flake
        # structure (it references ./home/default.nix by relative path).
        {

          # ---- memlock for llama-server ----
          # The llama-server user service mlock's the model weights into RAM
          # (--load-mode mlock) so they never page to swap.  A systemd USER
          # service cannot raise its own hard RLIMIT_MEMLOCK (that needs
          # privilege), so systemd silently caps it at the inherited default
          # (8 MiB) and llama-server logs "failed to mlock ... Cannot allocate
          # memory".  Raising the hard limit here via pam_limits means the
          # systemd user manager for venus inherits a huge memlock cap, letting
          # the unit's LimitMEMLOCK=infinity actually apply.
          security.pam.loginLimits = [
            { domain = "venus"; type = "-"; item = "memlock"; value = "unlimited"; }
          ];

          home-manager = {

            # ---- useGlobalPkgs ----
            # When true, home-manager uses the SAME pkgs instance as the NixOS
            # system, instead of building its own.  This means system packages
            # and user packages are linked from the same store path when
            # they're the same package — less disk usage, faster builds.
            useGlobalPkgs = true;

            # ---- useUserPackages ----
            # When true, user packages are installed into the system profile
            # (/run/current-system/sw) instead of a user-specific profile.
            # This makes them accessible to all users and to systemd services.
            # The trade-off is that user packages aren't fully isolated by user.
            useUserPackages = true;

            # ---- backupFileExtension ----
            # When home-manager wants to create a config file (e.g. ~/.bashrc)
            # and one already exists, it renames the existing file by appending
            # ".backup" instead of deleting it.  Safety net for the first run.
            backupFileExtension = "backup";

            # ---- User configuration ----
            # Point home-manager at our user profile for 'venus'.
            # This file (./home/default.nix) is a hub that imports
            # ./home/shell.nix, ./home/noctalia.nix, and ./home/theming.nix.
            users.venus = import ./home/default.nix;

            # ---- Extra arguments for home-manager modules ----
            # Same principle as 'specialArgs' above — passes the flake inputs
            # into home-manager modules so they can reference, e.g.,
            # 'inputs.noctalia' (which home/noctalia.nix needs to import the
            # noctalia home-manager module).
            extraSpecialArgs = { inherit inputs pkgs-unstable; };

          };
        }
      ];  # <-- end of modules list
    };  # <-- end of nixosConfigurations.venus

    # -------------------------------------------------------------------------
    # overlays.default — packages built from this flake
    # -------------------------------------------------------------------------
    # little-coder (buildNpmPackage, pinned to v1.14.0) becomes pkgs.little-coder
    # so it can go in home.packages like everything else in the config.
    # Enabled via the inline overlay module in the module list above.
    overlays.default = (final: prev: {
      little-coder = final.callPackage ./pkgs/little-coder.nix { };

      # Hermes Agent with the Exa web-search SDK baked in at build time.
      # The flake's package accepts `override` with extraDependencyGroups
      # (groups declared in pyproject.toml). Adding "exa" legs in exa-py for
      # the web_search / web_extract tools; NixOS cannot install it lazily
      # into the read-only store at runtime. The overlay makes the same build
      # visible to the system modules (modules/packages.nix) and to
      # home-manager (home/hermes.nix), which runs the gateway unit.
      hermes = inputs.hermes-agent.packages.${final.system}.default.override {
        extraDependencyGroups = [ "exa" ];
      };

      # Ares desktop client: the upstream Flutter bundle from the release
      # tarball, patched into the store. No AppImage, no FUSE, no mutable
      # ~/Applications copy — see pkgs/ares/default.nix for the reasoning.
      ares = final.callPackage ./pkgs/ares { };
    });

    # -------------------------------------------------------------------------
    # packages.x86_64-linux — build a single package without a system rebuild
    # -------------------------------------------------------------------------
    #   nix build .#ares && ./result/bin/ares
    #   nix run .#ares
    # The same attr is what a `nix-profile` install would pick up.
    packages.x86_64-linux =
      let
        pkgs = import nixpkgs {
          system = "x86_64-linux";
          config.allowUnfree = true;
          overlays = [ self.overlays.default ];
        };
      in
      {
        ares = pkgs.ares;
      };
  };  # <-- end of outputs
}  # <-- end of the flake
