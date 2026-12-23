#!/usr/bin/env bash
# =============================================================================
# noctalia-backup.sh — move noctalia runtime state between the repo and a machine
# =============================================================================
# Noctalia keeps runtime state (written by the Settings UI, not by a rebuild)
# under ~/.local/state/noctalia. Two things travel:
#
#   config/noctalia/settings.toml   merged settings, from `config export merged`
#   config/noctalia/plugins/        installed plugins (…/plugins/materialized)
#
# Neither is symlinked into the repo, deliberately: noctalia rewrites
# settings.toml with temp+rename (which replaces a symlink with a real file),
# and plugins are managed by `noctalia msg plugins`. So the repo carries a
# SNAPSHOT.
#
# home/noctalia.nix seeds the live paths from that snapshot, but ONLY on a
# machine that has no settings.toml yet — the live file always wins afterwards,
# because the Settings UI owns it and a rebuild must never clobber GUI edits.
#
# That is why `--restore` exists: on a machine that already has a live
# settings.toml (every machine but a brand-new one), pulling the repo changes
# nothing. --restore applies the snapshot deliberately, keeping a timestamped
# backup of what it replaced.
#
# Usage:
#   noctalia-backup                 # snapshot this machine -> repo  (then commit)
#   noctalia-backup --restore       # repo snapshot -> this machine
#   noctalia-backup --status        # compare the two sides, write nothing
#
#   NOCTALIA_REPO=/path/to/repo     # override the checkout
#   XDG_STATE_HOME=/path            # override the state root (used by tests)
#
# After a snapshot: git add -A config/noctalia && git commit
# =============================================================================

set -euo pipefail

REPO="${NOCTALIA_REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
if [ ! -f "$REPO/flake.nix" ]; then
  echo "error: dotfiles repo not found (no flake.nix under $REPO)" >&2
  echo "hint: run from the checkout, or set NOCTALIA_REPO to the repo path" >&2
  exit 1
fi

SNAPSHOT_SETTINGS="$REPO/config/noctalia/settings.toml"
SNAPSHOT_PLUGINS="$REPO/config/noctalia/plugins"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/noctalia"
LIVE_SETTINGS="$STATE/settings.toml"
LIVE_PLUGINS="$STATE/plugins"

mode="${1:-}"

# noctalia holds settings in memory and rewrites settings.toml on the next
# settings change, so a restore under a running shell can be undone silently.
# Matching is awkward: the binary runs as `.noctalia-wrapp` (comm) inside a
# store path ending in `-noctalia-<version>/bin/noctalia`, so neither a plain
# name match nor a bare `noctalia` pattern finds it. Check all three spellings —
# reporting "not running" wrongly is what makes a restore get clobbered later.
shell_running() {
  local uid
  uid=$(id -u)
  pgrep -u "$uid" -x noctalia >/dev/null 2>&1 && return 0
  pgrep -u "$uid" -x '.noctalia-wrapp' >/dev/null 2>&1 && return 0
  pgrep -u "$uid" -f -- '-noctalia-[0-9.]+/bin/noctalia' >/dev/null 2>&1
}

# ---- --status ---------------------------------------------------------------
if [ "$mode" = "--status" ]; then
  printf 'repo snapshot : %s\n' "$(ls -l --time-style=+%Y-%m-%d\ %H:%M "$SNAPSHOT_SETTINGS" 2>/dev/null | awk '{print $6" "$7" ("$5" bytes)"}' || echo missing)"
  printf 'live state    : %s\n' "$(ls -l --time-style=+%Y-%m-%d\ %H:%M "$LIVE_SETTINGS" 2>/dev/null | awk '{print $6" "$7" ("$5" bytes)"}' || echo missing)"
  if [ -f "$LIVE_SETTINGS" ] && cmp -s "$SNAPSHOT_SETTINGS" "$LIVE_SETTINGS"; then
    echo "identical — nothing to restore"
  elif [ -f "$LIVE_SETTINGS" ]; then
    echo "they differ; the live file wins at runtime. Run --restore to apply the snapshot."
  else
    echo "no live settings yet; a rebuild (home/noctalia.nix seeding) will install the snapshot."
  fi
  exit 0
fi

# ---- --restore --------------------------------------------------------------
if [ "$mode" = "--restore" ]; then
  [ -f "$SNAPSHOT_SETTINGS" ] || { echo "error: no snapshot at $SNAPSHOT_SETTINGS" >&2; exit 1; }

  # A snapshot that does not validate would leave the shell unbootable-looking on
  # next start, so check before touching anything.
  if command -v noctalia >/dev/null 2>&1; then
    if ! noctalia config validate "$SNAPSHOT_SETTINGS" >/dev/null 2>&1; then
      echo "error: the snapshot does not validate; not restoring" >&2
      noctalia config validate "$SNAPSHOT_SETTINGS" >&2 || true
      exit 1
    fi
  fi

  mkdir -p "$STATE"

  if [ -f "$LIVE_SETTINGS" ]; then
    backup="$LIVE_SETTINGS.bak-$(date +%Y%m%d-%H%M%S)"
    cp -f "$LIVE_SETTINGS" "$backup"
    echo "kept the live file: $backup"
  fi

  cp -f "$SNAPSHOT_SETTINGS" "$LIVE_SETTINGS"
  echo "restored settings -> $LIVE_SETTINGS ($(wc -l < "$LIVE_SETTINGS") lines)"

  if [ -d "$SNAPSHOT_PLUGINS/materialized" ]; then
    mkdir -p "$LIVE_PLUGINS"
    cp -R "$SNAPSHOT_PLUGINS/." "$LIVE_PLUGINS/"
    echo "restored plugins  -> $LIVE_PLUGINS ($(find "$LIVE_PLUGINS" -type f | wc -l) files)"
  fi

  if shell_running; then
    cat >&2 <<'EOF'

noctalia is running. It keeps settings in memory and rewrites settings.toml on
the next settings change, which would undo this restore. Log out and back in
(`noctalia msg session logout`) so the restored file is what the shell starts on.
EOF
  else
    echo "noctalia is not running — the next start uses the restored file."
  fi
  exit 0
fi

if [ -n "$mode" ]; then
  echo "error: unknown option '$mode' (expected --restore, --status, or nothing)" >&2
  exit 2
fi

# ---- snapshot (default) -----------------------------------------------------
# Only one machine authors the snapshot. Two authors is how this file ends up
# being replaced by a machine with fewer settings configured, after which
# --restore elsewhere faithfully restores that machine's own config back onto
# itself. Override deliberately with NOCTALIA_FORCE_SNAPSHOT=1.
SNAPSHOT_HOST="${NOCTALIA_SNAPSHOT_HOST:-venus}"
if [ "$(hostname -s)" != "$SNAPSHOT_HOST" ] && [ "${NOCTALIA_FORCE_SNAPSHOT:-0}" != "1" ]; then
  cat >&2 <<EOF
error: this machine ($(hostname -s)) does not author the noctalia snapshot.

The snapshot is written from $SNAPSHOT_HOST only. On this machine use:

  $(basename "$0") --restore    apply the snapshot here

If you really mean to take over as the author, run:
  NOCTALIA_FORCE_SNAPSHOT=1 $(basename "$0")
EOF
  exit 3
fi

mkdir -p "$(dirname "$SNAPSHOT_SETTINGS")"

noctalia config export merged > "$SNAPSHOT_SETTINGS"

echo "snapshotted noctalia settings -> $SNAPSHOT_SETTINGS ($(wc -l < "$SNAPSHOT_SETTINGS") lines)"

# Plugins: snapshot only the materialized (installed) plugin tree. plugins/
# sources/ is just a cache of upstream registry clones — it carries its own .git
# per source and would drag megabytes of git objects into the dotfiles repo, so
# it is deliberately skipped; noctalia re-fetches it on demand.
# Clear the destination first so a removed plugin disappears from git.
if [ -d "$LIVE_PLUGINS/materialized" ]; then
  rm -rf "$SNAPSHOT_PLUGINS"
  mkdir -p "$SNAPSHOT_PLUGINS"
  cp -R "$LIVE_PLUGINS/materialized" "$SNAPSHOT_PLUGINS/materialized"
  echo "snapshotted noctalia plugins -> $SNAPSHOT_PLUGINS ($(find "$SNAPSHOT_PLUGINS" -type f | wc -l) files)"
else
  echo "no plugins dir at $LIVE_PLUGINS — skipped"
fi

echo "review:  noctalia config validate $SNAPSHOT_SETTINGS"
echo "commit:  git add -A config/noctalia && git commit -m 'update noctalia state'"
