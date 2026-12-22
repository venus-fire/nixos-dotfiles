# =============================================================================
# home/ares.nix — Ares, the Hermes Agent desktop client
# =============================================================================
# WHY THIS EXISTS
#
# Ares ships Linux builds as both an AppImage and a plain
# ares-<version>-linux-x86_64.tar.gz. The AppImage cannot be relied on here: its
# runtime mounts a squashfs through FUSE on every launch, and the extract-and-run
# fallback dies on a noexec /tmp. So the tarball is packaged instead — see
# pkgs/ares/default.nix — and this module installs that derivation plus the
# desktop integration around it.
#
# What that buys over downloading an AppImage into ~/Applications:
#   * no FUSE, no writable mount at every start, no exec bit on a tmpfs path;
#   * the binary lives in the store, so it survives a GC and shows up in
#     `nix path-info`/`nix why-depends` like every other package;
#   * updates are a version+hash edit in one reviewed file, instead of an
#     unattended timer repointing a symlink behind your back.
#
# UPDATING: see the header of pkgs/ares/default.nix for the exact commands
# (gh release view, SHA256SUMS-linux, nix hash convert). Bump version and hash,
# then rebuild. `nix build .#ares` builds it alone, without touching the system.
#
# The tarball also carries the .desktop file and the hicolor icon set, so the
# package installs both — there is no second copy of either to keep in sync here.
{ pkgs, ... }:

{
  home.packages = [
    # Emoji fallback: the fonts.conf below rejects Noto Color Emoji's COLRv1
    # build (Flutter's Skia draws it as white outlines) and Twemoji is what Skia
    # can colour. Without this the app gets no emoji at all on a fresh machine.
    pkgs.twemoji-color-font

    # fontsConf is a real argument of the derivation, not a post-hoc override of
    # the output: the wrapper is generated with `--set FONTCONFIG_FILE`, so the
    # emoji fix stays scoped to this app and the rest of the desktop keeps Noto
    # Color Emoji. `nix build .#ares` builds the same package with the default
    # (null), which is why the wrapper differs by one line under a system build.
    (pkgs.ares.override {
      fontsConf = ../config/ares/fonts.conf;
    })
  ];

  # hermes:// links open in Ares. The .desktop the package installs already
  # declares MimeType=x-scheme-handler/hermes; this makes it the default handler.
  # enable = true is idempotent, so this cannot clash with another module.
  xdg.mimeApps = {
    enable = true;
    defaultApplications."x-scheme-handler/hermes" = "com.hermesagent.ares.desktop";
  };
}
