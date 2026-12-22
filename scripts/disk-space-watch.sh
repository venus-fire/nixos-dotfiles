#!/usr/bin/env bash
# =============================================================================
# disk-space-watch.sh — notify when free space on a filesystem gets low
# =============================================================================
# Run by the disk-space-watch systemd user timer every 30 minutes
# (home/maintenance.nix). Also safe to run by hand:
#
#   disk-space-watch            # check, notify if the level changed
#   disk-space-watch --print    # just print the numbers, never notify
#
# Thresholds (GiB free), override in the environment if wanted:
#   WARN_GIB=10  CRIT_GIB=4
#
# Notifications fire on TRANSITIONS only — ok -> warn -> crit, and back up again
# when space is recovered. A timer that re-announces "low disk space" every half
# hour is noise, so the last level is remembered in
# ~/.local/state/disk-space-watch/level.
#
# Filesystems are de-duplicated by device: on venus /home and /nix share /, and
# reporting the same 100G volume three times would be silly.
set -uo pipefail

WARN_GIB="${WARN_GIB:-10}"
CRIT_GIB="${CRIT_GIB:-4}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/disk-space-watch"
LEVEL_FILE="$STATE/level"
PATHS="${DISK_WATCH_PATHS:-/nix $HOME}"
PRINT=0
[ "${1:-}" = "--print" ] && PRINT=1

mkdir -p "$STATE"

# `noctalia msg` locates the shell through WAYLAND_DISPLAY; a systemd user timer
# has no session env, so resolve the socket from the runtime dir when it is
# absent, otherwise every check fails with "noctalia is not running".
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

notify() {
  session_env || return 0
  noctalia msg notification-show "$1" "${2:- }" >/dev/null 2>&1 || true
}

# ---- Worst filesystem across PATHS ------------------------------------------
# level: 0 = ok, 1 = warn, 2 = crit
level=0
worst=""
seen_dev=""

for path in $PATHS; do
  [ -e "$path" ] || continue
  # df -P: POSIX output, long device names stay on one line.
  read -r dev _size _used avail pct mount < <(df -P -B1 "$path" 2>/dev/null | sed -n '2p')
  [ -n "${dev:-}" ] || continue
  case " $seen_dev " in *" $dev "*) continue ;; esac
  seen_dev="$seen_dev $dev"

  avail_gib=$(( avail / 1024 / 1024 / 1024 ))

  if [ "$avail_gib" -lt "$CRIT_GIB" ]; then
    this=2
  elif [ "$avail_gib" -lt "$WARN_GIB" ]; then
    this=1
  else
    this=0
  fi

  [ "$PRINT" -eq 1 ] && printf '%s: %s GiB free (%s used) -> level %s\n' \
    "${mount:-$path}" "$avail_gib" "${pct%\%}" "$this"

  if [ "$this" -gt "$level" ]; then
    level=$this
    worst="${mount:-$path}|$avail_gib|${pct%\%}"
  fi
done

[ "$PRINT" -eq 1 ] && exit 0

# ---- Notify on transition only ----------------------------------------------
last=0
[ -r "$LEVEL_FILE" ] && read -r last < "$LEVEL_FILE"
last=${last:-0}
[ "$last" -eq "$level" ] && exit 0

printf '%s\n' "$level" > "$LEVEL_FILE"

IFS='|' read -r mount avail_gib pct <<< "${worst:-unknown|0|0}"

case "$level" in
  2)
    notify "Disk space CRITICAL" "${mount}: only ${avail_gib} GiB free (${pct}% used). Run: sudo nix-collect-garbage -d"
    ;;
  1)
    notify "Disk space low" "${mount}: ${avail_gib} GiB free (${pct}% used). Old generations can be collected with: sudo nix-collect-garbage -d"
    ;;
  0)
    [ "$last" -gt 0 ] && notify "Disk space recovered" "${mount}: ${avail_gib} GiB free (${pct}% used)"
    ;;
esac

exit 0
