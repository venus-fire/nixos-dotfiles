#!/usr/bin/env bash
# =============================================================================
# nixos-rebuild.sh — rebuild venus with a progress bar and a desktop notification
# =============================================================================
# Wrapped as the `rebuild` zsh alias (home/maintenance.nix).
#
# What it adds over typing `sudo nixos-rebuild switch`:
#
#   * the hardware-config input is overridden with the live
#     /etc/nixos/hardware-configuration.nix, so a flake.lock whose locked hash for
#     that file has drifted (it happens whenever the file is regenerated) cannot
#     fail the build, and never has to be bumped on this host;
#   * a progress bar: how much work is pending comes from a --dry-build pass, and
#     the bar counts "building" / "copying path" lines off the real run's stream,
#     so it tracks actual derivations rather than spinning;
#   * a Noctalia notification on success or failure, for when the terminal is not
#     focused or the run takes minutes;
#   * a preflight free-space check — a rebuild is the one command that needs
#     several GiB of store space at once, and running out mid-build is ugly.
#
# Usage:
#   rebuild                     # switch the system
#   rebuild --dry-build         # any extra args are passed to nixos-rebuild
#
# Last run's full log: ~/.local/state/nixos-rebuild/last.log
#
# No `set -e`: sudo's exit status has to be captured so the failure notification
# still goes out instead of the script dying silently.
set -uo pipefail

REPO="${DOTFILES_REPO:-$HOME/Documents/nixos-dotfiles}"
FLAKE="$REPO#venus"
HWCONF="path:/etc/nixos/hardware-configuration.nix"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/nixos-rebuild"
LOG="$STATE/last.log"
MIN_FREE_GIB="${REBUILD_MIN_FREE_GIB:-6}"

mkdir -p "$STATE"
: > "$LOG"

# ---- UI ---------------------------------------------------------------------
# `noctalia msg` locates the shell through WAYLAND_DISPLAY; without it the CLI
# reports "noctalia is not running" even when the shell is up (a systemd user
# service or a bare ssh shell has no session env). Resolve it from the runtime
# dir when it is missing so notifications work in both cases.
session_env() {
  : "${XDG_RUNTIME_DIR:=/run/user/$(id -u)}"
  export XDG_RUNTIME_DIR
  [ -n "${WAYLAND_DISPLAY:-}" ] && return 0
  for sock in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
    [ -S "$sock" ] || continue
    WAYLAND_DISPLAY=$(basename "$sock")
    export WAYLAND_DISPLAY
    return 0
  done
  return 1
}

# A missing or stopped shell must never turn a successful build into a failed
# command, hence the `|| true`.
notify() {
  session_env || return 0
  noctalia msg notification-show "$1" "${2:- }" >/dev/null 2>&1 || true
}
say() { printf '\033[1m%s\033[0m\n' "$*"; }

die() {
  say "error: $*"
  notify "Rebuild not started" "$*"
  exit 1
}

free_gib() {
  # -B1 keeps the arithmetic integral; the second line is the filesystem row.
  df -B1 --output=avail /nix 2>/dev/null | sed -n '2p' |
    awk '{ printf "%d", $1 / 1024 / 1024 / 1024 }'
}

# ---- Preflight --------------------------------------------------------------
[ -f "$REPO/flake.nix" ] || die "no flake.nix under $REPO (set DOTFILES_REPO)"

free=$(free_gib)
[ -n "$free" ] || die "could not read free space for /nix"
if [ "$free" -lt "$MIN_FREE_GIB" ]; then
  die "only ${free} GiB free on the Nix store, need ${MIN_FREE_GIB} (try: sudo nix-collect-garbage -d)"
fi

# ---- Pending work -----------------------------------------------------------
# dry-build evaluates against the current store and needs neither root nor
# activation. Counts are advisory — a fetch that falls back to a source build can
# add derivations mid-run — so the bar clamps at 99% until the run ends.
say "evaluating…"
dry=$(nixos-rebuild dry-build --flake "$FLAKE" --override-input hardware-config "$HWCONF" 2>&1)

dcount=$(printf '%s\n' "$dry" | grep -oE 'these [0-9]+ derivations? will be built'   | grep -oE '^these [0-9]+' | grep -oE '[0-9]+' | head -1)
pcount=$(printf '%s\n' "$dry" | grep -oE 'these [0-9]+ paths? will be fetched'       | grep -oE '^these [0-9]+' | grep -oE '[0-9]+' | head -1)
total=$(( ${dcount:-0} + ${pcount:-0} ))
done_n=0

if [ "$total" -eq 0 ]; then
  say "nothing to build — the store is current"
else
  say "pending: ${dcount:-0} derivation(s), ${pcount:-0} path(s) to fetch"
fi

# ---- Progress bar (stderr, so the log on stdout stays clean) ----------------
bar() {
  local label="${1:-}" pct=0 filled=0 hashes="" dots=""
  if [ "$total" -gt 0 ]; then
    pct=$(( done_n * 100 / total ))
    [ "$pct" -gt 99 ] && pct=99
    filled=$(( pct * 24 / 100 ))
    printf -v hashes '%*s' "$filled" ''
    printf -v dots '%*s' "$(( 24 - filled ))" ''
    printf '\r\033[K  [%s%s] %3d%%  %d/%d  %s' \
      "${hashes// /#}" "${dots// /.}" "$pct" "$done_n" "$total" "$label" >&2
  else
    printf '\r\033[K  %d built or fetched  %s' "$done_n" "$label" >&2
  fi
}

# ---- Rebuild ----------------------------------------------------------------
# Authenticate up front: inside the output pipeline below, sudo's prompt would be
# captured into the log and the user would just see a stalled bar.
say "authenticating…"
sudo -v || die "sudo authentication failed"

say "switching…"
start=$(date +%s)

sudo nixos-rebuild switch --flake "$FLAKE" --override-input hardware-config "$HWCONF" \
    --print-build-logs "$@" 2>&1 | while IFS= read -r line; do
  # The counter lives in this subshell; that is fine, the bar is drawn here too.
  case "$line" in
    "building '"*|"copying path '"*)
      done_n=$(( done_n + 1 ))
      bar "working…"
      ;;
  esac
  printf '%s\n' "$line" >> "$LOG"
done
rc=${PIPESTATUS[0]}

elapsed=$(( $(date +%s) - start ))
if [ "$elapsed" -lt 60 ]; then
  took="${elapsed}s"
else
  took="$(( elapsed / 60 ))m$(printf '%02d' $(( elapsed % 60 )))s"
fi

printf '\r\033[K' >&2
# The counter in the loop above lives in the pipeline's subshell, so recover the
# real total from the log instead of trusting a variable that was never updated.
done_total=$(grep -cE "^(building '|copying path ')" "$LOG" 2>/dev/null || true)
done_total=${done_total:-0}

if [ "$rc" -eq 0 ]; then
  if [ "$total" -gt 0 ]; then
    printf -v full '%*s' 24 ''
    printf '  [%s] 100%%  %d/%d  done\n' "${full// /#}" "$done_total" "$total" >&2
  fi
  gen=$(basename "$(readlink /run/current-system)" | cut -c1-8)
  say "done in $took — generation ${gen}"
  notify "Rebuild finished" "venus switched in $took (generation ${gen})"
  exit 0
fi

say "build FAILED (exit $rc) after $took — log: $LOG"
tail -n 15 "$LOG" >&2 || true
notify "Rebuild FAILED" "exit $rc after $took — see $LOG"
exit "$rc"
