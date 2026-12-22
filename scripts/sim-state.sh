#!/usr/bin/env bash
# Save and restore the app's storage in the Connect IQ simulator, to start a run in a known state
# (first run, a city with cached readings, stale data) without clicking through to it.
#
#   scripts/sim-state.sh list            the saved states, with the device each was saved on
#   scripts/sim-state.sh save <name>     the simulator's app storage -> .sim-states/<name>/
#   scripts/sim-state.sh restore <name>  .sim-states/<name>/ -> the simulator's app storage
#   scripts/sim-state.sh clean           delete the app storage: the next run is a first run
#
# The simulator files an app's storage under its PRG's name: `scripts/ciq.sh sim` runs vozduh.prg,
# so VOZDUH.DAT/.IDX/.IMT (the .IMT holds the cached responses); tests run test.prg (TEST.*), which
# this leaves alone. Restore while no app runs (scripts/ciq.sh sim-stop), on the device the state
# was saved on, then start the app with scripts/ciq.sh sim. A device switch empties the storage.
# .sim-states/ is gitignored and kept.
#
# Environment: CIQ_DEVICE (default fr955), recorded with a saved state.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STATES="$ROOT/.sim-states"
DATA="$(getconf DARWIN_USER_TEMP_DIR)com.garmin.connectiq/GARMIN/APPS/DATA"
FILES="VOZDUH.DAT VOZDUH.IDX VOZDUH.IMT"
DEVICE="${CIQ_DEVICE:-fr955}"

fail() { echo "sim-state: $*" >&2; exit 1; }

name_arg() {
  [ -n "${1:-}" ] || fail "give a state name"
  case "$1" in */* | .*) fail "a state name is one word: $1" ;; esac
}

case "${1:-}" in
  list)
    [ -d "$STATES" ] || exit 0
    for d in "$STATES"/*/; do
      [ -d "$d" ] || continue
      echo "$(basename "$d") ($(cat "$d/device" 2>/dev/null || echo '?'), $(date -r "$d" '+%Y-%m-%d %H:%M'))"
    done
    ;;
  save)
    name_arg "${2:-}"
    [ -f "$DATA/VOZDUH.DAT" ] || fail "no app storage in the simulator ($DATA): run the app first"
    rm -rf "${STATES:?}/$2"
    mkdir -p "$STATES/$2"
    for f in $FILES; do [ ! -f "$DATA/$f" ] || cp -p "$DATA/$f" "$STATES/$2/"; done
    echo "$DEVICE" >"$STATES/$2/device"
    echo "sim-state: saved '$2' ($DEVICE)"
    ;;
  restore)
    name_arg "${2:-}"
    [ -d "$STATES/$2" ] || fail "no state '$2' (scripts/sim-state.sh list)"
    saved="$(cat "$STATES/$2/device" 2>/dev/null || echo '?')"
    [ "$saved" = "$DEVICE" ] || echo "sim-state: '$2' was saved on $saved, not $DEVICE: a device switch empties it"
    mkdir -p "$DATA"
    for f in $FILES; do rm -f "$DATA/$f"; done
    for f in $FILES; do [ ! -f "$STATES/$2/$f" ] || cp -p "$STATES/$2/$f" "$DATA/"; done
    echo "sim-state: restored '$2'; start the app with scripts/ciq.sh sim"
    ;;
  clean)
    [ -z "${2:-}" ] || fail "clean takes no name: it deletes the simulator's app storage, not a saved state"
    for f in $FILES; do rm -f "$DATA/$f"; done
    echo "sim-state: app storage cleared; the next run is a first run"
    ;;
  *)
    sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
    [ -z "${1:-}" ] || exit 1
    ;;
esac
