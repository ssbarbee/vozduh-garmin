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
#   scripts/ciq.sh sim [device] --until <regex> [--timeout <s>]
#                                        the same, detached: returns once the log has a matching
#                                        line (default timeout 60 s), the app keeps running;
#                                        --release builds without the developer logs (memory checks)
#   scripts/ciq.sh sim-stop              stop this repo's simulator runs (the simulator stays up)
#   scripts/ciq.sh sim-restart           quit the simulator and start it again (a stuck simulator)
#   scripts/ciq.sh sim-quit              stop this repo's runs and quit the simulator
#   scripts/ciq.sh package               release .iq for every product -> pulse-eco/bin/vozduh.iq
#
# test, test-devices and sim restart a simulator that is stuck (a run that prints nothing in
# CIQ_START_TIMEOUT seconds, default 30, or ends without a word) and try once more. The simulator
# is shared with other projects' sessions: restart and quit act only on one these scripts started.
#
# Environment: CIQ_DEVICE (default fr955), CIQ_DEV_KEY (default ~/.garmin/developer_key.der),
# CIQ_TYPECHECK (lint level, default 3), CIQ_TEST_TIMEOUT (seconds per test run, default 180),
# CIQ_START_TIMEOUT. The SDK comes from SDK Manager's current-sdk.cfg.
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

simulator_pids() {
  { pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" || true; pgrep -f "$BIN/simulator" || true; } | sort -u
}

simulator_running() { [ -n "$(simulator_pids)" ]; }

# The simulator is shared with other projects' sessions: these scripts quit or restart only one they
# started, recorded by process id and start time.
# Outside the checkout, so scratch copies of the repo (reviews, mutation checks) share the record.
SIM_STARTED="$(getconf DARWIN_USER_TEMP_DIR)vozduh-simulator"

ensure_simulator() {
  if ! simulator_running; then
    echo "ciq: starting the simulator"
    "$BIN/connectiq"
    sleep 5
    for pid in $(simulator_pids); do echo "$pid $(ps -o lstart= -p "$pid")"; done >"$SIM_STARTED"
  fi
}

# Quits the running simulator if these scripts started it; false (and running) if another did.
quit_own_simulator() {
  local pid any=""
  for pid in $(simulator_pids); do
    any=1
    grep -qxF "$pid $(ps -o lstart= -p "$pid")" "$SIM_STARTED" 2>/dev/null || return 1
  done
  [ -n "$any" ] || return 0
  for pid in $(simulator_pids); do kill "$pid" 2>/dev/null || true; done
  rm -f "$SIM_STARTED"
}

START_TIMEOUT="${CIQ_START_TIMEOUT:-30}"

restart_simulator() {
  if ! quit_own_simulator; then
    echo "ciq: the simulator is stuck and another session started it: ask that session, or the user, to restart it"
    return 1
  fi
  sleep 3
  ensure_simulator
}

# Stops this repo's monkeydo runs (by their PRG under $OUT), never another project's: the app runs
# (sim), and with `all` the test runs too.
stop_runs() {
  pkill -f "MonkeyDoDeux -f $OUT/vozduh.prg" 2>/dev/null || true
  pkill -f "monkeydo $OUT/vozduh.prg" 2>/dev/null || true
  [ "${1:-}" != all ] || pkill -f "$OUT/test.prg" 2>/dev/null || true
}

# run_watched <log> <prg> <cap seconds, 0 = none> <command...>: runs a monkeydo command with its
# output teed to the log. The first run after a device switch or another app sometimes never
# starts, and the simulator then stays stuck: a run that prints nothing in START_TIMEOUT seconds (or
# ends without a word) is stopped, the simulator restarted, and the run tried once more. A cap stops
# a run that takes longer.
run_watched() {
  local log="$1" prg="$2" cap="$3" flag="$1.never-started" attempt watcher
  shift 3
  for attempt in 1 2; do
    rm -f "$flag"
    : >"$log"
    (
      waited=0
      while [ "$waited" -lt "$START_TIMEOUT" ] && [ ! -s "$log" ]; do
        sleep 1
        waited=$((waited + 1))
      done
      if [ "$START_TIMEOUT" -gt 0 ] && [ ! -s "$log" ]; then
        touch "$flag"
        pkill -f "$prg" 2>/dev/null
        exit 0
      fi
      if [ "$cap" -gt 0 ]; then
        while [ "$waited" -lt "$cap" ]; do
          sleep 1
          waited=$((waited + 1))
        done
        echo "ciq: stopped after ${cap}s" >>"$log"
        pkill -f "$prg" 2>/dev/null
      fi
    ) &
    watcher=$!
    { "$@" 2>&1 || true; } | tee -a "$log"
    kill "$watcher" 2>/dev/null || true
    wait "$watcher" 2>/dev/null || true
    # A run that ended without a word never started either.
    [ "$START_TIMEOUT" = 0 ] || [ -s "$log" ] || touch "$flag"
    if [ -f "$flag" ] && [ "$attempt" = 1 ]; then
      echo "ciq: the run never started, restarting the simulator"
      restart_simulator || break
      continue
    fi
    [ ! -f "$flag" ] || echo "ciq: the run never started, even after a simulator restart"
    break
  done
  rm -f "$flag"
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
    run_watched "$log" "$OUT/test.prg" "${CIQ_TEST_TIMEOUT:-180}" \
      "$BIN/monkeydo" "$OUT/test.prg" "$DEVICE" -t ${1:+"$1"}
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
      # `test` restarts a stuck simulator itself (run_watched) and caps each run.
      CIQ_DEVICE="$d" "$0" test >"$log" 2>&1 && ok=1
      if grep -q '^ciq: the simulator is stuck and another session' "$log"; then
        echo "ciq: $d never started, and the simulator is another session's: not restarted"
      elif grep -q '^ciq: the run never started' "$log"; then
        echo "ciq: $d never started, restarted the simulator"
      fi
      if [ -n "$ok" ]; then
        echo "ciq: $d $(grep -E '^PASSED' "$log")"
      else
        echo "ciq: $d FAILED, see $log"
        grep -E 'ASSERTION|^ERROR|FAIL$|^ciq: ' "$log" | head -5 | sed 's/^/ciq:   /' || true
        failed="$failed $d"
      fi
    done
    [ -z "$failed" ] || fail "tests failed on:$failed"
    ;;
  sim)
    device="$DEVICE"
    until=""
    limit=60
    release=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --release)
          release="-r"
          shift
          ;;
        --until)
          [ $# -ge 2 ] || fail "--until needs a pattern"
          until="$2"
          shift 2
          ;;
        --timeout)
          [ $# -ge 2 ] || fail "--timeout needs seconds"
          limit="$2"
          shift 2
          ;;
        *)
          device="$1"
          shift
          ;;
      esac
    done
    log="$OUT/sim.log"
    # Empty the log first: a reader waiting for this run's lines must not see the last run's (or a
    # failed build's) instead.
    : >"$log"
    compile "$OUT/vozduh.prg" -d "$device" -w ${release:+"$release"}
    # A new run replaces this repo's last one. Keep the PRG's name: the simulator files the app's
    # storage under it (VOZDUH.*; tests run test.prg, so TEST.*).
    prg="$OUT/vozduh.prg"
    stop_runs
    ensure_simulator
    # A release build logs nothing of its own: its silence means nothing.
    [ -z "$release" ] || START_TIMEOUT=0
    if [ -z "$until" ]; then
      echo "ciq: running in the simulator, logs -> $log (Ctrl-C to stop)"
      run_watched "$log" "$prg" 0 "$BIN/monkeydo" "$prg" "$device"
      exit 0
    fi
    # Detached: the app keeps running and logging after this returns, for screenshots and clicks.
    # monkeydo gets its own session, so a caller that ends this command's process group (an agent's
    # shell tool does) doesn't end the run; sim-stop or the next sim run does.
    waited=0
    for attempt in 1 2; do
      : >"$log"
      python3 -I -c 'import os, sys; os.setsid(); os.execvp(sys.argv[1], sys.argv[1:])' \
        "$BIN/monkeydo" "$prg" "$device" >"$log" 2>&1 </dev/null &
      disown $! 2>/dev/null || true
      waited=0
      [ "$START_TIMEOUT" -gt 0 ] || break
      while [ "$waited" -lt "$START_TIMEOUT" ] && [ ! -s "$log" ] && pgrep -f "$prg" >/dev/null; do
        sleep 1
        waited=$((waited + 1))
      done
      [ ! -s "$log" ] || break
      pkill -f "$prg" 2>/dev/null || true
      [ "$attempt" = 1 ] || fail "the run never started, even after a simulator restart"
      echo "ciq: the run never started, restarting the simulator"
      restart_simulator || fail "no run"
    done
    while :; do
      if grep -qE -- "$until" "$log"; then
        echo "ciq: matched after ${waited}s; the app keeps running (scripts/ciq.sh sim-stop), logs -> $log"
        grep -E -- "$until" "$log" | tail -3
        exit 0
      fi
      if ! pgrep -f "$prg" >/dev/null; then
        tail -5 "$log" | sed 's/^/ciq:   /'
        fail "the run ended without a line matching '$until', see $log"
      fi
      [ "$waited" -lt "$limit" ] || fail "no line matching '$until' in ${limit}s (the app keeps running), see $log"
      sleep 1
      waited=$((waited + 1))
    done
    ;;
  sim-stop)
    stop_runs all
    echo "ciq: stopped this repo's simulator runs"
    ;;
  sim-restart)
    stop_runs all
    restart_simulator || exit 1
    echo "ciq: simulator restarted"
    ;;
  sim-quit)
    stop_runs all
    quit_own_simulator || fail "another session started this simulator: left running"
    echo "ciq: simulator quit (if one of ours was running)"
    ;;
  package)
    compile "$OUT/vozduh.iq" -e -r -w
    ;;
  *)
    sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'
    [ -z "$cmd" ] || exit 1
    ;;
esac
