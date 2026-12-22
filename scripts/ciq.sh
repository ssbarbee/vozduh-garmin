#!/usr/bin/env bash
# Connect IQ helper for this repo: build, lint, test, run in the simulator, package.
#
#   scripts/ciq.sh build   [device]      debug build  -> pulse-eco/bin/vozduh.prg
#   scripts/ciq.sh lint    [device]      strict type check + warnings (CIQ_TYPECHECK=0..3, default 3);
#                                        fails on any error but the expected ones (LINT_ALLOWED);
#                                        no device: the default one and LINT_FLOOR_DEVICE (API 3.2.0)
#   scripts/ciq.sh test    [testName]    Run No Evil unit tests in the simulator (all, or one)
#   scripts/ciq.sh test-devices [dev..]  unit tests (layout fit included) on one device per screen
#                                        size class; logs -> pulse-eco/bin/test-<device>.log
#   scripts/ciq.sh sim     [device]      build, start the simulator, run; logs -> pulse-eco/bin/sim.log
#   scripts/ciq.sh package               release .iq for every product -> pulse-eco/bin/vozduh.iq
#
# Environment: CIQ_DEVICE (default fr955), CIQ_DEV_KEY (default ~/.garmin/developer_key.der),
# CIQ_TYPECHECK (lint level, default 3), CIQ_TEST_TIMEOUT (seconds per test run, default 180).
# The SDK comes from SDK Manager's current-sdk.cfg.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
JUNGLE="$ROOT/pulse-eco/monkey.jungle"
OUT="$ROOT/pulse-eco/bin"
DEVICE="${CIQ_DEVICE:-fr955}"
KEY="${CIQ_DEV_KEY:-$HOME/.garmin/developer_key.der}"

fail() { echo "ciq: $*" >&2; exit 1; }

# Strict-lint errors that are expected (see the lint command).
LINT_ALLOWED="source/App\.mc:[0-9,]+: Value '(Widget|initialize|start)' not available in all function scopes"
# The layout tests' bitmap helper guards createBufferedBitmap with `has`; pre-4.0 devices flag it.
LINT_ALLOWED="$LINT_ALLOWED|test/LayoutTest\.mc:[0-9,]+: Value '\\$\.Toybox\.Graphics\.ResourceReference\.get' is not supported for device"
# The subscreen's BoundingBox is read only behind `has :getSubscreen`; devices below API 3.2.7 flag it.
LINT_ALLOWED="$LINT_ALLOWED|source/screens/(ScreenLayout|glance/GlanceView)\.mc:[0-9,]+: Value '\\$\.Toybox\.Graphics\.BoundingBox\.(x|y|width|height)' is not supported for device"
# Lint also runs on the manifest's lowest API level (3.2.0), where a newer call without its `has`
# guard shows up as "not supported for device".
LINT_FLOOR_DEVICE="vivoactive3m"

CFG="$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg"
[ -f "$CFG" ] || CFG="$HOME/.Garmin/ConnectIQ/current-sdk.cfg"
[ -f "$CFG" ] || fail "Connect IQ SDK not found: install one in SDK Manager and set it as current"
SDK="$(tr -d '\n' < "$CFG")"
BIN="${SDK%/}/bin"
[ -x "$BIN/monkeyc" ] || fail "monkeyc not found in $BIN"
[ -f "$KEY" ] || fail "developer key not found: $KEY (set CIQ_DEV_KEY; see docs/development.md)"

mkdir -p "$OUT"

compile() { # compile <output> [extra monkeyc args...]
  local output="$1"; shift
  "$BIN/monkeyc" -f "$JUNGLE" -o "$output" -y "$KEY" "$@"
}

simulator_running() {
  pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" >/dev/null 2>&1 || pgrep -f "$BIN/simulator" >/dev/null 2>&1
}

ensure_simulator() {
  if ! simulator_running; then
    echo "ciq: starting the simulator"
    "$BIN/connectiq"
    sleep 5
  fi
}

cmd="${1:-}"
[ $# -gt 0 ] && shift

case "$cmd" in
  build)
    compile "$OUT/vozduh.prg" -d "${1:-$DEVICE}" -w
    ;;
  lint)
    log="$OUT/lint.log"
    : >"$log"
    for d in ${1:-$DEVICE $LINT_FLOOR_DEVICE}; do
      compile "$OUT/lint.prg" -d "$d" -l "${CIQ_TYPECHECK:-3}" -w 2>&1 | tee -a "$log" || true
    done
    # By design: App is (:glance) and its getInitialView creates the non-glance Widget, which
    # strict checking reports as "not available in all function scopes". Anything else fails.
    unexpected="$(grep '^ERROR' "$log" | grep -vE "$LINT_ALLOWED" || true)"
    [ -z "$unexpected" ] || fail "lint: $(printf '%s\n' "$unexpected" | wc -l | tr -d ' ') error(s)"
    echo "ciq: lint clean (only the expected errors, see LINT_ALLOWED)"
    ;;
  test)
    compile "$OUT/test.prg" -d "$DEVICE" -w --unit-test
    ensure_simulator
    log="$OUT/test.log"
    # monkeydo's exit code means nothing here (it exits 1 even when every test passes):
    # judge the run by its RESULTS summary instead.
    if [ -n "${1:-}" ]; then
      { "$BIN/monkeydo" "$OUT/test.prg" "$DEVICE" -t "$1" || true; } | tee "$log"
    else
      { "$BIN/monkeydo" "$OUT/test.prg" "$DEVICE" -t || true; } | tee "$log"
    fi
    grep -q '^RESULTS' "$log" || fail "no test RESULTS in output (did the simulator start?)"
    grep -qE '^PASSED' "$log" || fail "tests failed"
    ;;
  test-devices)
    # One device per screen size and shape in the manifest: round 208..466, then rectangles, the
    # Instincts, and both Instinct Crossovers (layouts split around their hands).
    devices="${*:-fr55 fr255s fr245 fr255 enduro3 fr265s venu3s fr265 fr965 fenix9pro51mm venusq venusq2 venux1 instinct2 instinct2s instincte40mm instinctcrossover instinctcrossoveramoled}"
    failed=""
    for d in $devices; do
      log="$OUT/test-$d.log"
      ok=""
      # The first run after the simulator switches devices sometimes never starts, and the
      # simulator then stays stuck: restart it and retry once.
      for attempt in 1 2; do
        if CIQ_DEVICE="$d" timeout "${CIQ_TEST_TIMEOUT:-180}" "$0" test >"$log" 2>&1; then
          ok=1
          break
        fi
        grep -q '^RESULTS' "$log" && break
        if [ "$attempt" = 1 ]; then
          echo "ciq: $d never started, restarting the simulator"
          pkill -f "ConnectIQ.app/Contents/MacOS/simulator" 2>/dev/null
          sleep 3
        fi
      done
      if [ -n "$ok" ]; then
        echo "ciq: $d $(grep -E '^PASSED' "$log")"
      else
        echo "ciq: $d FAILED, see $log"
        grep -E 'ASSERTION|^ERROR|FAIL$' "$log" | head -5 | sed 's/^/ciq:   /'
        failed="$failed $d"
      fi
    done
    [ -z "$failed" ] || fail "tests failed on:$failed"
    ;;
  sim)
    # Empty the log first: tee only opens it after the build and the simulator start, and a reader
    # waiting for this run's lines must not see the last run's (or a failed build's) instead.
    : >"$OUT/sim.log"
    compile "$OUT/vozduh.prg" -d "${1:-$DEVICE}" -w
    ensure_simulator
    echo "ciq: running in the simulator, logs -> $OUT/sim.log (Ctrl-C to stop)"
    { "$BIN/monkeydo" "$OUT/vozduh.prg" "${1:-$DEVICE}" || true; } | tee "$OUT/sim.log"
    ;;
  package)
    compile "$OUT/vozduh.iq" -e -r -w
    ;;
  *)
    sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
    [ -z "$cmd" ] || exit 1
    ;;
esac
