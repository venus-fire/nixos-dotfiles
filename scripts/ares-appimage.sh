#!/bin/sh
# Launch the Ares AppImage with an emoji font fontconfig can colour.
#
# Flutter/Skia draws a COLRv1 emoji font as white outlines; the config in
# ~/.config/ares/fonts.conf rejects that family so Twemoji (CBDT bitmap) is
# matched instead. Installed by home/ares.nix; the desktop entry's Exec= points
# here.
#
# The binary path is the STABLE SYMLINK, not a versioned file: the updater
# (scripts/ares-release-watch.sh) repoints it on every release, so this script
# never needs editing and no rebuild is needed to take a new build.
set -eu
export FONTCONFIG_FILE="$HOME/.config/ares/fonts.conf"
exec "$HOME/Applications/Ares-AppImage" "$@"
