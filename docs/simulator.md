# The Connect IQ simulator

How to share, run and recover the Connect IQ simulator on this Mac, for people and for Claude
sessions. The **shared notes** below are the same in this repo (pulse-eco-garmin-widget, the Vozduh
widget) and in garmin-habbits (the Groove app): both projects' sessions use the one simulator, so
whatever either learns about it goes into both. Change one copy, change the other.

## Shared notes

### One simulator, several sessions

- There is one simulator on this Mac, and every project's test runs, sim runs and screenshots use
  it. Before starting it, or a stretch of runs, tell the other project's session; say so again
  when you're done.
- Run one command on it at a time, across every session and its reviewers: a second run while one
  is going loses its results or never ends.
- Quit only a simulator you started. Its start time, `ps -o pid,lstart -p <pid>`, should match a
  run of yours that printed that it was starting the simulator. Stop it by its process id
  (`pgrep -f "ConnectIQ.app/Contents/MacOS/simulator"`, then `kill <pid>`), never with a `pkill`
  that would also end another session's. A stuck simulator answers no one, and a restart is the
  fix (below); if another session started it, ask that session to restart it, or ask the user.
- Quit yours when you're done: it holds a lot of memory and CPU. The scripts start it again when
  needed.

### When a run gets no answer

- A sim run's output streams as the app logs. A test run's may come only when the run ends (Groove
  saw that), so a quiet test run is normal for as long as its suite takes: under a minute here
  (Groove's 190 tests: 17 to 52 s; Vozduh's 73: about 5 s), one test with its build well under
  30 s.
- The first run after the simulator switches devices, or switches to another PRG (a test build
  after an app run, another project's app), sometimes never starts: it prints nothing, or ends at
  once without a word. Running it again usually fails the same way; quitting the simulator and
  running again works, in about 30 s.
- Stopping a `monkeydo` run doesn't end its app in the simulator, and the next run of another PRG
  is the one that tends not to start.
- A run still quiet after a few minutes has stalled: the build succeeded, the simulator stopped
  answering. It happened twice on 2026-12-22, each time after the simulator had been up a while,
  and the same tests then passed in a fresh simulator.
- Fix for both: quit that simulator if it is yours (above; if not, ask its session), check that
  `pgrep` lists none, then run again: the script starts a fresh one. Runs started while the old one
  was still going away failed at once with no result; run those again. Opening it by hand
  (`open -a .../bin/ConnectIQ.app`) can still fail with error -600 once `pgrep` lists none: wait
  about 3 s after the quit, and about 8 s more before the first run.
- Give every run a time limit so a stall can't hang a session: `timeout 300` for one test,
  `timeout 590` for a suite (a Claude tool call stops at 600 s).
- A Claude shell command's leftover background processes end when the command returns. A run meant
  to outlive the command (an app left running for screenshots) needs a process session of its own:
  `python3 -I -c 'import os, sys; os.setsid(); os.execvp(sys.argv[1], sys.argv[1:])' monkeydo ...`.

### Running tests

- `monkeydo` exits 1 even when every test passes. Judge a run by its summary line:
  `PASSED (passed=N, failed=0, errors=0)` or `FAILED (...)`. A failed assertion counts as an error.
- `monkeydo` and `monkeyc` aren't on PATH: the SDK is the folder named in
  `~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg`, and the scripts run its
  `bin/` tools.
- Only running tests needs the simulator. Compiling a test build (`monkeyc ... --unit-test`) or a
  release doesn't, so many copies (each commit of a series, mutants) can be checked to compile
  while the simulator is busy.
- The test runner has no watchdog. In the app, a callback that runs too long is killed ("Watchdog
  Tripped Error - Code Executed Too Long"), at the `watchdogCount` in the device's `simulator.json`
  (120000 on the Instinct 2, fr245, fr255 and some others, 240000 on most). Tests of slow code pass
  while the app crashes, so open changed screens in the app, on a watch with the low limit, in a
  release build (a debug build can run out of memory there first).
- Compile one build after another. Four at once failed every time with "A critical error has
  occurred" in Groove's tries, each from its own copy but into one output folder; two at once
  passed. Never build one source tree twice at once for the same device.
- To see how close a callback comes to the watchdog: in a release build of a copy, run it once on
  worst-case data, then a loop that prints a counter until the app is killed. The last number
  against the same loop run alone gives the share of the limit it used.
- A test must not end with a toast on screen (`WatchUi.showToast`): the simulator crashes (macOS
  says it quit unexpectedly). Crash reports: `~/Library/Logs/DiagnosticReports/simulator-*.ips`.
- An app may run three timers at once (measured on the simulated fr955, December 2026; the SDK's
  Timer page says the limit depends on the device). Starting a fourth ends the app with "Too Many
  Timers Error", and `try`/`catch` doesn't stop it. A test run has the same limit, so a test can
  start a screen's timers beside the app-wide ones to see they fit. When one screen replaces
  another, the old one's `onHide` runs before the new one's `onShow`, so timers stopped in `onHide`
  don't add up.
- An app that ends with `System.exit()` leaves the simulator hanging on the next launch (Vozduh saw
  it). One that closes its last view with `WatchUi.popView` starts again normally.
- App storage: the simulator files it under the PRG's file name, as `<NAME>.DAT` and `.IDX` (and
  `.IMT`) in `$(getconf DARWIN_USER_TEMP_DIR)com.garmin.connectiq/GARMIN/APPS/DATA/`. Test runs run
  `test.prg`, so `TEST.*`, which every project's tests share (check the dates); a run under a new
  file name starts with empty storage. Deleting a name's files while its app isn't running gives a
  first run; copying saved files back restores everything, cached data included. Storage is kept
  per device and reset when the device changes.
- zsh doesn't split an unquoted variable into words: an unquoted `$flags` stays one word, so write
  compiler flags out, and pass a list of files with `xargs`.

### Driving it by hand

- Only from the Claude desktop app, with computer use: the background `app_*` tools on
  `com.garmin.connectiq.simulator`. Ask the user first, when the task starts rather than halfway
  through: the request waits until they answer, and they may be away. `app_screenshot` and
  `app_zoom` see every screen.
- A click on the watch's screen is a tap, and an `app_drag` path a swipe (up or down pages, right
  goes back), so touch watches such as the fr955 can be walked through.
- A click on one of the drawn device's buttons presses it: START and BACK reached the app from the
  background (found 2026-12-22; older notes said buttons couldn't be pressed).
- The menus work: File > Kill App, Settings > Connection Type, Glance Launch Mode. The storage
  editor (File > Edit Persistent Storage) can't be typed into from the background. Glance Launch
  Mode is kept per device.
- Where the drawn buttons are: `keys[].location` in the device's `simulator.json` (the window's y
  is 28 px more). A drag can't hold a button, so no long press on MENU.

## In this repo (Vozduh)

- `scripts/ciq.sh` (the npm scripts call it) runs every simulator command, and handles the cases
  above itself: a run that prints nothing in 30 s (`CIQ_START_TIMEOUT`) or ends without a word gets
  the simulator restarted and one more try, and a test run stops after 180 s
  (`CIQ_TEST_TIMEOUT`). It restarts or quits only a simulator these scripts started (its process id
  and start time are in `$(getconf DARWIN_USER_TEMP_DIR)vozduh-simulator`, shared by every copy of the repo); for a stuck one another session started it
  says to ask that session or the user. A release run (`sim --release`) logs nothing of its own,
  so its silence isn't taken for a stuck simulator.
- `npm test` takes about 5 s, `npm run test:devices` (18 devices) 2 to 5 min.
- `npm run sim` runs the app in the foreground, its log teed to `pulse-eco/bin/sim.log`. For an
  agent, `scripts/ciq.sh sim [device] --until '<regex>'` starts it detached and returns as soon as
  the log has a matching line (e.g. `'\[screen:main\] +[0-9]'`, the first screen line), the app
  still running for taps and screenshots. `scripts/ciq.sh sim-stop` stops this repo's runs,
  `sim-restart` restarts a stuck simulator, `sim-quit` stops the runs and quits it (both only one
  these scripts started).
- The log says what every screen shows (`[screen:*]` lines: each text, its box and color) and where
  input went (`[input]`): read it before taking a screenshot.
- `scripts/sim-state.sh save <name>` keeps the app's storage (`VOZDUH.*`, from `vozduh.prg`) in the
  gitignored `.sim-states/`; `restore <name>` puts it back, `clean` gives a first run, `list` shows
  them. Stop the run first, and start the next with `scripts/ciq.sh sim`:

  ```sh
  scripts/ciq.sh sim-stop && scripts/sim-state.sh restore skopje \
    && scripts/ciq.sh sim --until '\[screen:main\] +[0-9]'
  ```

- `scripts/sideload.sh install` puts a build on the watch over USB; it doesn't need the simulator
  (`docs/development.md`, *Sideload to a real watch*).
