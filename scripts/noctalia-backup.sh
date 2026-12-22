#!/usr/bin/env bash
# =============================================================================
# noctalia-backup.sh — snapshot noctalia's live runtime state into the repo
# =============================================================================
# Noctalia v5 keeps runtime state (written by the Settings UI, not by a
# rebuild) under ~/.local/state/noctalia. Two things are snapshotted here:
#
#   config/noctalia/settings.toml   merged settings, from `config export merged`
#   config/noctalia/plugins/        installed plugins (~/.local/state/noctalia/plugins/materialized)
#
# Neither is symlinked into the repo, deliberately: noctalia rewrites
# settings.toml with temp+rename (which replaces a symlink with a real file),
# and plugins are managed by `noctalia msg plugins`. So the repo carries a
# snapshot, and home/noctalia.nix seeds the live paths from it on a machine
# that has none (fresh clone).
#
# Usage:
#   noctalia-backup                                # snapshot from the checkout
#   NOCTALIA_REPO=/path/to/repo noctalia-backup    # override repo location
#
# After running: git add -A config/noctalia && git commit
# =============================================================================

set -euo pipefail

REPO="${NOCTALIA_REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
if [ ! -f "$REPO/flake.nix" ]; then
  echo "error: dotfiles repo not found (no flake.nix under $REPO)" >&2
  echo "hint: run from the checkout, or set NOCTALIA_REPO to the repo path" >&2
  exit 1
fi

OUT="$REPO/config/noctalia/settings.toml"
mkdir -p "$(dirname "$OUT")"

noctalia config export merged > "$OUT"

echo "snapshotted noctalia settings -> $OUT ($(wc -l < "$OUT") lines)"

# Plugins: snapshot only the materialized (installed) plugin tree. plugins/
# sources/ is just a cache of upstream registry clones — it carries its own .git
# per source and would drag megabytes of git objects into the dotfiles repo, so
# it is deliberately skipped; noctalia re-fetches it on demand.
# Clear the destination first so a removed plugin disappears from git.
PLUGINS="$REPO/config/noctalia/plugins"
SRC_PLUGINS="${XDG_STATE_HOME:-$HOME/.local/state}/noctalia/plugins"

if [ -d "$SRC_PLUGINS/materialized" ]; then
  rm -rf "$PLUGINS"
  mkdir -p "$PLUGINS"
  cp -R "$SRC_PLUGINS/materialized" "$PLUGINS/materialized"
  echo "snapshotted noctalia plugins -> $PLUGINS ($(find "$PLUGINS" -type f | wc -l) files)"
else
  echo "no plugins dir at $SRC_PLUGINS — skipped"
fi

echo "review:  noctalia config validate $OUT"
echo "commit:  git add -A config/noctalia && git commit -m 'update noctalia state'"
