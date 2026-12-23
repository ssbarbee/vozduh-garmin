#!/usr/bin/env bash
# Install a build on a watch over USB, and read its logs, for watches that mount nothing on macOS
# (MTP only, like the fr955). Needs libmtp's tools (`brew install libmtp`).
#
#   scripts/sideload.sh install [prg]  build for $CIQ_DEVICE (default fr955) unless a PRG is given,
#                                      wait for the watch, replace a copy it hasn't installed yet,
#                                      send GARMIN/Apps/<NAME>.PRG and check its size; the watch
#                                      installs it when unplugged
#   scripts/sideload.sh logs [dir]     copy Apps/LOGS/<NAME>.TXT (a debug build's developer log)
#                                      and CIQ_LOG.YML (crashes), default pulse-eco/bin/watch-logs
#   scripts/sideload.sh wait           wait until the watch answers over MTP
#
# Environment: SIDELOAD_NAME (default skopjepulseeco, the name this app was first sideloaded under:
# the watch files the app's storage and log under it, and another name installs a second copy),
# SIDELOAD_WAIT (seconds to wait for the watch, default 180), CIQ_DEVICE.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NAME="${SIDELOAD_NAME:-skopjepulseeco}"
WAIT="${SIDELOAD_WAIT:-180}"

say() { echo "sideload: $*"; }
fail() { echo "sideload: $*" >&2; exit 1; }

command -v mtp-detect >/dev/null || fail "libmtp not found: brew install libmtp"

# mtp <tool> [args]: one libmtp call (each opens the device). Right after the watch appears it may
# not answer yet ("No Devices have been found"): try again once.
mtp() {
  local out
  out="$(timeout 120 "$@" 2>&1 || true)"
  if grep -qiE "No devices|No raw devices found" <<<"$out"; then
    sleep 5
    out="$(timeout 120 "$@" 2>&1 || true)"
    if grep -qiE "No devices|No raw devices found" <<<"$out"; then
      echo "sideload: the watch stopped answering ($1): unplug it, plug it in again and rerun" >&2
      return 1
    fi
  fi
  printf '%s\n' "$out"
}

# Read a command's whole output before matching it: `cmd | grep -q` closes the pipe at the first match,
# the command dies of SIGPIPE, and pipefail turns the match into a failure.
watch_answers() {
  local out
  out="$(timeout 30 mtp-detect 2>&1 || true)"
  grep -q "VID=091e" <<<"$out"
}

watch_on_usb() {
  local out
  out="$(ioreg -p IOUSB -l -w0 2>/dev/null || true)"
  grep -q '"idVendor" = 2334' <<<"$out"
}

wait_for_watch() {
  local waited=0 state="" now
  while ! watch_answers; do
    if watch_on_usb; then
      now="usb"
    else
      now="none"
    fi
    if [ "$now" != "$state" ]; then
      state="$now"
      if [ "$now" = usb ]; then
        say "the watch is on USB but doesn't answer over MTP: unplug it and plug it in again"
        if pgrep -f "Garmin Express" >/dev/null; then say "Garmin Express is running and can hold the watch: quit it"; fi
      else
        say "waiting for the watch: plug it in over USB"
      fi
    fi
    [ "$waited" -lt "$WAIT" ] || fail "no watch after ${WAIT}s"
    sleep 5
    waited=$((waited + 5))
  done
  sleep 2
}

# folder_id <path...>: the numeric id of a folder (MTP sends need ids, not paths), e.g. GARMIN Apps.
folder_id() {
  mtp mtp-folders | python3 -I -c '
import re, sys
want = sys.argv[1:]
stack = []  # (depth, name) of the folders above the current line
for line in sys.stdin:
    m = re.match(r"^(\d+)\s(\s*)(\S.*?)\s*$", line)
    if not m:
        continue
    fid, depth, name = m.group(1), len(m.group(2)), m.group(3)
    while stack and stack[-1][0] >= depth:
        stack.pop()
    stack.append((depth, name))
    if [n for _, n in stack] == want:
        print(fid)
        break
' "$@"
}

# find_files <parent id> <file name>: "<id> <size>" for each such file in that folder.
find_files() {
  mtp mtp-files | python3 -I -c '
import re, sys
parent, name = sys.argv[1], sys.argv[2]
rec = {}
def done():
    if rec.get("name") == name and rec.get("parent") == parent:
        print(rec["id"], rec.get("size", "?"))
for line in sys.stdin:
    m = re.match(r"\s*File ID:\s*(\d+)", line)
    if m:
        done()
        rec = {"id": m.group(1)}
        continue
    m = re.match(r"\s*Filename:\s*(.+?)\s*$", line)
    if m:
        rec["name"] = m.group(1)
    m = re.match(r"\s*File size\s+(\d+)", line)
    if m:
        rec["size"] = m.group(1)
    m = re.match(r"\s*Parent ID:\s*(\d+)", line)
    if m:
        rec["parent"] = m.group(1)
done()
' "$1" "$2"
}

case "${1:-}" in
  install)
    prg="${2:-}"
    if [ -z "$prg" ]; then
      "$ROOT/scripts/ciq.sh" build "${CIQ_DEVICE:-fr955}"
      prg="$ROOT/pulse-eco/bin/vozduh.prg"
    fi
    [ -f "$prg" ] || fail "no PRG at $prg"
    size="$(stat -f %z "$prg")"
    wait_for_watch
    apps="$(folder_id GARMIN Apps)"
    [ -n "$apps" ] || fail "GARMIN/Apps not found on the watch"
    # A copy sent earlier stays in Apps until the watch installs it on unplug; it would block this one.
    for id in $(find_files "$apps" "$NAME.PRG" | awk '{print $1}'); do
      mtp mtp-delfile -n "$id" >/dev/null
      say "removed a copy the watch hadn't installed yet (file $id)"
    done
    # mtp-sendfile names the file on the watch after the local one, whatever the target path says: send
    # a copy named $NAME.PRG (as vozduh.prg the watch would install a second app).
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    cp "$prg" "$tmp/$NAME.PRG"
    out="$(mtp mtp-sendfile "$tmp/$NAME.PRG" "$apps/$NAME.PRG")"
    grep -q "New file ID" <<<"$out" || fail "send failed: $(printf '%s\n' "$out" | tail -2)"
    got="$(find_files "$apps" "$NAME.PRG" | awk '{print $2}' | head -1)"
    [ "$got" = "$size" ] || fail "the watch has ${got:-no file} where the build has $size bytes"
    say "sent $NAME.PRG ($size bytes, size checked): unplug the watch to install it"
    ;;
  logs)
    dir="${2:-$ROOT/pulse-eco/bin/watch-logs}"
    mkdir -p "$dir"
    wait_for_watch
    logs="$(folder_id GARMIN Apps LOGS)"
    [ -n "$logs" ] || fail "GARMIN/Apps/LOGS not found on the watch"
    failed=""
    for f in "$NAME.TXT" CIQ_LOG.YML; do
      found="$(find_files "$logs" "$f" | head -1)"
      id="${found%% *}"
      if [ -z "$id" ]; then
        say "no $f on the watch"
        continue
      fi
      # mtp-getfile exits 0 even when it copied nothing: copy to a new file and check its size, so a
      # log from an earlier run is never taken for this one.
      rm -f "$dir/$f.part"
      mtp mtp-getfile "$id" "$dir/$f.part" >/dev/null
      if [ -f "$dir/$f.part" ] && [ "$(stat -f %z "$dir/$f.part")" = "${found##* }" ]; then
        mv "$dir/$f.part" "$dir/$f"
        say "$f -> $dir/$f ($(wc -l <"$dir/$f" | tr -d ' ') lines)"
      else
        rm -f "$dir/$f.part"
        failed="$failed $f"
      fi
    done
    [ -z "$failed" ] || fail "couldn't copy:$failed (any copy in $dir is from an earlier run)"
    ;;
  wait)
    wait_for_watch
    say "the watch answers over MTP"
    ;;
  *)
    sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
    [ -z "${1:-}" ] || exit 1
    ;;
esac
