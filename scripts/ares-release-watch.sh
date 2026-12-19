#!/usr/bin/env bash
# Watch rusty4444/ares releases and install a newer Linux AppImage.
#
# Silent on every tick where there is nothing to do, so it works as a
# watchdog: no stdout means the timer's journal gets nothing interesting. A
# line of stdout is the notification that a new AppImage landed in
# ~/Applications (read it back with:
#   journalctl --user -u ares-release-watch -n 20 ).
#
# Stable entry point: ~/Applications/Ares-AppImage is a symlink to the newest
# versioned file, so anything pointing at the symlink (desktop entry Exec=,
# a launcher wrapper) picks up the new build with no edit and no rebuild.
#
# PATH is supplied by the Nix wrapper in home/ares.nix (gh, python3, coreutils,
# findutils). Run straight from the repo only where those are already on PATH.
set -euo pipefail

REPO=rusty4444/ares
DEST=$HOME/Applications
LINK=$DEST/Ares-AppImage
STATE=$HOME/.local/state/ares-release-watch
mkdir -p "$DEST" "$(dirname "$STATE")"

# No network, no gh auth, or no release: nothing to do, exit quiet.
meta=$(gh release view --repo "$REPO" --json tagName,assets 2>/dev/null) || exit 0

read -r tag asset <<<"$(printf '%s' "$meta" | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(d["tagName"], next((a["name"] for a in d["assets"]
      if a["name"].endswith("x86_64.AppImage")), "-"))
')"

# Only releases that actually shipped a Linux AppImage count.
[ "$asset" != "-" ] || exit 0

want=${tag#v}
have=$(ls "$DEST"/Ares-*-x86_64.AppImage 2>/dev/null | sed 's/.*Ares-//;s/-x86_64.*//' | sort -V | tail -1 || true)
[ "$want" = "$have" ] && exit 0
[ "$(cat "$STATE" 2>/dev/null || true)" = "$tag" ] && exit 0

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
gh release download "$tag" --repo "$REPO" --dir "$tmp" \
  --pattern "$asset" --pattern 'SHA256SUMS-linux' --clobber >/dev/null

# Refuse anything whose checksum does not match the published sums.
grep -E 'x86_64\.AppImage$' "$tmp/SHA256SUMS-linux" >"$tmp/sums"
(cd "$tmp" && sha256sum -c sums >/dev/null) || {
  echo "Ares $tag: SHA256 mismatch for $asset, not installed."
  rm -rf "$tmp"
  exit 0
}

chmod +x "$tmp/$asset"
mv -f "$tmp/$asset" "$DEST/$asset"
ln -sfn "$DEST/$asset" "$LINK"
printf '%s\n' "$tag" >"$STATE"

# Keep the previous version around as a rollback, drop anything older.
ls -1t "$DEST"/Ares-*-x86_64.AppImage 2>/dev/null | tail -n +3 | xargs -r rm -f

echo "Ares $tag installed: $DEST/$asset (sha256 verified). $LINK now points at it; restart the running copy to use it."
