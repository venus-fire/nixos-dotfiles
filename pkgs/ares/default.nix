# =============================================================================
# ares — Ares, the Hermes Agent desktop client (Flutter)
# =============================================================================
# https://github.com/rusty4444/ares
#
# WHY A DERIVATION AND NOT THE APPIMAGE
#
# Upstream publishes both Ares-<ver>-x86_64.AppImage and a plain
# ares-<ver>-linux-x86_64.tar.gz. An AppImage is a squashfs image that its runtime
# mounts through FUSE on every launch: it needs /dev/fuse access, a writable
# mount namespace, and noexec /tmp breaks its extract-and-run fallback. None of
# that is reliable on NixOS, and a downloaded AppImage is unversioned, unwrapped
# and invisible to the store GC.
#
# The tarball is just a Flutter Linux bundle (ares launcher, ares-pty helper,
# data/, lib/, share/), so it is unpacked here at build time:
#
#   * autoPatchelfHook rewrites the ELF interpreter and RUNPATH from
#     $ORIGIN/lib to the Nix store — that is the "linked binary";
#   * the bundled lib/*.so plugins carry their own NEEDED entries, so their
#     libraries are in buildInputs, not just the launcher's GTK stack;
#   * wrapGAppsHook3 supplies GDK_PIXBUF_MODULE_FILE / GSETTINGS_SCHEMAS_PATH,
#     which a hand-rolled wrapper always forgets and then icons silently vanish.
#
# Two dependencies of the bundled plugins are unusual and worth naming:
#   * libdartjni.so links libjvm.so, which ships at
#     ${jre}/lib/openjdk/lib/server/ — outside autoPatchelfHook's default search
#     path, hence the explicit addAutoPatchelfSearchPath in preFixup.
#   * libaudioplayers_linux_plugin.so links the gstreamer app/base libraries for
#     audio playback; libwebrtc.so links libgbm/libdrm/libX* for screen capture.
#
# UPDATING (upstream version + hash, then rebuild):
#   gh release view --repo rusty4444/ares --json tagName,assets
#   curl -sL https://github.com/rusty4444/ares/releases/download/vX.Y.Z/SHA256SUMS-linux
#     # -> the ares-X.Y.Z-linux-x86_64.tar.gz line, sha256 in hex
#   nix hash convert --hash-algo sha256 --to sri <hex>   # -> the hash= field
# The tarball hash is the one signed into SHA256SUMS-linux, so a tampered asset
# fails the fetch here instead of silently installing.
#
# FONTCONFIG_FILE (optional): Flutter's Skia renders COLRv1 emoji transparently,
# so the dotfiles pass a fontconfig that rejects that family. Set it to a
# fonts.conf path to have the wrapper export FONTCONFIG_FILE for this app only.
{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, makeWrapper
, wrapGAppsHook3
  # GTK stack the launcher links directly
, gtk3
, gdk-pixbuf
, pango
, harfbuzz
, atk
, cairo
, glib
, libX11
, libXext
, libXfixes
, libXcursor
  # libwebrtc.so (screen capture / calls)
, libXcomposite
, libXdamage
, libXrandr
, libgbm
, libdrm
, libepoxy
, wayland
  # libaudioplayers_linux_plugin.so
, gst_all_1
  # libflutter_secure_storage_linux_plugin.so
, libsecret
  # libdartjni.so
, jre_headless
  # fontconfig for the GTK stack's font matching
, fontconfig
, freetype
, zlib
  # opened at runtime, never in NEEDED — gives Flutter a working libGL
, libGL
  # wrapper option, see header
, fontsConf ? null
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "ares";
  version = "5.5.8";

  src = fetchurl {
    url = "https://github.com/rusty4444/ares/releases/download/v${finalAttrs.version}/ares-${finalAttrs.version}-linux-x86_64.tar.gz";
    hash = "sha256-i2pYWznY/O1l0jyqAiUYIGnuvWsvL+X9qHik3+eWkqI=";
  };

  # The tarball unpacks as a flat set of entries (ares, ares-pty, data/, lib/,
  # share/), which defeats unpackPhase's single-directory heuristic.
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
  ];

  buildInputs = [
    gtk3
    gdk-pixbuf
    pango
    harfbuzz
    atk
    cairo
    glib
    libX11
    libXext
    libXfixes
    libXcursor
    libXcomposite
    libXdamage
    libXrandr
    libgbm
    libdrm
    libepoxy
    wayland
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    libsecret
    fontconfig
    freetype
    zlib
  ];

  # libjvm.so lives in a subdirectory autoPatchelfHook does not scan.
  preFixup = ''
    addAutoPatchelfSearchPath ${jre_headless}/lib/openjdk/lib/server
  '';

  # Prebuilt binary blobs: strip would only churn store paths, and the Flutter
  # engine dumps core if its sections are rewritten.
  dontStrip = true;

  # The bundle is shipped flat (ares, ares-pty, data/, lib/, share/) and its
  # launcher finds data/ and lib/ by $ORIGIN, so it must stay together.
  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/ares
    cp -r ares ares-pty data lib $out/lib/ares/
    chmod +x $out/lib/ares/ares $out/lib/ares/ares-pty

    mkdir -p $out/bin
    makeWrapper $out/lib/ares/ares $out/bin/ares \
      ${lib.optionalString (fontsConf != null) "--set FONTCONFIG_FILE ${fontsConf}"}

    # Desktop entry and hicolor icons travel with the bundle; Exec=ares %u
    # matches the wrapper above, so no rewriting is needed.
    install -Dm644 share/applications/com.hermesagent.ares.desktop \
      $out/share/applications/com.hermesagent.ares.desktop
    cp -r share/icons $out/share/

    runHook postInstall
  '';

  # Referenced by libflutter_linux_gtk at runtime through dlopen.
  runtimeDependencies = [ libGL ];

  meta = {
    description = "Ares — desktop client for Hermes Agent";
    homepage = "https://github.com/rusty4444/ares";
    mainProgram = "ares";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
