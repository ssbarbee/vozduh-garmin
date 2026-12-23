# Development

## Prerequisites

| Tool | Why | Notes |
| --- | --- | --- |
| **Connect IQ SDK Manager** | installs the SDK (`monkeyc`, `monkeydo`, simulator) and device files | [developer.garmin.com/connect-iq/sdk](https://developer.garmin.com/connect-iq/sdk/) or `brew install --cask connectiq-sdk-manager`; needs a Garmin account |
| **Connect IQ SDK** | compiler, simulator, Run No Evil test runner | install the latest from SDK Manager and set it as current |
| **Device files** | one per product in `manifest.xml` | SDK Manager → Devices. The build fails for products you haven't downloaded |
| **Java (JDK)** | `monkeyc` is a Java tool | JDK 17 works |
| **Developer key** | every build is signed, simulator builds too | see below |
| **Node.js + npm** | runs the npm scripts; Prettier | any current LTS |
| **Python 3** | `color-audit`, `icon`, `scripts/areas.py` | standard library only |
| VS Code + *Monkey C* extension | optional: build/run wizards, manifest editors | the CLI below works without it |

### Developer key

Generate it once and keep it **outside** the repository:

```sh
mkdir -p ~/.garmin && cd ~/.garmin
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -out developer_key.pem
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
```

Back up the key. Updates to a Connect IQ Store listing must be signed with the same key as the
first upload.

### Shell setup

SDK Manager records the path of the active SDK in `current-sdk.cfg`:

```sh
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
export PATH="$SDK/bin:$PATH"
KEY="$HOME/.garmin/developer_key.der"
```

## npm scripts

`scripts/ciq.sh` wraps the SDK tools. It finds the SDK through `current-sdk.cfg` and the key through
`$CIQ_DEV_KEY` (default `~/.garmin/developer_key.der`), and it builds for `$CIQ_DEVICE` (default `fr955`).

| Command | Does |
| --- | --- |
| `npm run build` | debug build → `pulse-eco/bin/vozduh.prg` |
| `npm run lint` | strict type check + warnings (`CIQ_TYPECHECK=0..3`, default 3) on the default device and on `vivoactive3m` (API 3.2.0, the manifest's lowest); clean today, fails on any error not in `LINT_ALLOWED` (the glance-scope errors from `App` → `Widget`; the test bitmap helper on pre-4.0 devices; the `has`-guarded subscreen reads below API 3.2.7) |
| `npm test` / `npm test -- <name>` | unit tests in the simulator (starts it if needed, restarts a stuck one it started); exits non-zero when any test fails |
| `npm run test:devices` | unit tests on one device per screen size and shape (18 devices incl. 3 Instincts and both Instinct Crossovers, 2 to 5 min); logs in `pulse-eco/bin/test-<device>.log` |
| `npm run icon` | redraws the launcher icon and the Store's 500x500 icon (`store/icon-500.png`) from `scripts/make-icon.py` (Python 3, no packages) |
| `npm run color-audit` | contrast on black and color-blind distances of the level colors, as a 64-color MIP screen shows them (Python 3, no packages); fails under 4.5:1 or a distance of 10 |
| `npm run sim` | build, run in the simulator, logs to `pulse-eco/bin/sim.log`; `scripts/ciq.sh sim --until <regex>` runs it detached until the log matches, `sim-stop`/`sim-restart`/`sim-quit` (`docs/simulator.md`) |
| `scripts/sim-state.sh` | `save`/`restore`/`clean`/`list` the app's storage in the simulator, to start a run in a known state |
| `scripts/sideload.sh` | `install` a build on the watch over USB and check it, `logs` copies its log and crash log (below) |
| `npm run package` | release `.iq` for every product in the manifest |
| `npm run prettier:check` / `prettier:fix` | formatting |

The raw SDK commands below are what these scripts run.

## Build and run

Run by hand, the SDK tools need the `PATH` line above (`scripts/ciq.sh` finds them itself):

```sh
# compile for one device (any product id from manifest.xml)
monkeyc -f pulse-eco/monkey.jungle -d fr955 -o pulse-eco/bin/vozduh.prg -y "$KEY" -w

# run in the simulator
connectiq &
monkeydo pulse-eco/bin/vozduh.prg fr955
```

To replay onboarding, `scripts/sim-state.sh clean` while the app isn't running (or clear its data in
*File → Edit Persistent Storage*). Sharing the simulator with other projects, and what to do when a
run gets no answer: [`simulator.md`](simulator.md).

### Developer logs

Debug builds log what every screen shows and why to the simulator console, which is the output of
`monkeydo`. The logger is `DevLog` in `pulse-eco/source/services/DevLog.mc`. Release builds (`-r`)
compile a no-op version of it.

```sh
npm run sim                                              # build, start the simulator, tee the log
monkeydo pulse-eco/bin/vozduh.prg fr955 | tee pulse-eco/bin/sim.log   # the same, SDK on PATH
```

```
15:14:07 [http] GET https://skopje.pulse.eco/rest/overall
15:14:07 [http] response 200 city=skopje
15:14:07 [state] loading=false onboarding=false error='' hasData=true cachedDate=1797689647
15:14:07 [screen:main] 8 item(s)
15:14:07 [screen:main]   1: 'PM10' at 78,64 42x21 #AAAAAA
15:14:07 [screen:main]   2: '74' at 78,85 46x53 #FFAA00
```

| Tag | What it logs |
| --- | --- |
| `app` | lifecycle, fetch start/success/error |
| `state` | the shared `ViewModel` after every change |
| `screen:main`, `screen:details`, `screen:menu` | layout size, each text item with its box and color, details message, menus |
| `screen:glance` | the glance rows as fitted, memory used |
| `screen` | Crossover hands parked |
| `input` | button and menu input, and where it navigates |
| `cache` | per-city cache hit/miss/expired with age |
| `http` | request URL, status code, response body |
| `storage` | every `AppSettings.*` and cache write |

When adding a screen or feature, log what it renders under `screen:<name>` and its input under
`input`. Arguments are evaluated even in release builds, so keep call sites cheap and put heavier
formatting inside `DevLog`/`DevLogUi`. On a frequent path (a draw, a layout try, every process
start), wrap the call in `if (DevLog.ON) { ... }`: `ON` is false in release builds, so the
message isn't built there. Use single quotes inside log text, because Monkey C prints `\"`
literally.

### Sideload to a real watch

`scripts/sideload.sh install` does all of this for an MTP watch: it builds for `$CIQ_DEVICE`
(default `fr955`), waits for the watch (and says when it needs a replug), replaces a copy the watch
hasn't installed yet, sends the build and checks its size. `scripts/sideload.sh logs` copies the
developer log and the crash log. `SIDELOAD_NAME` is the `<NAME>` below (default `skopjepulseeco`, the
name this app was first sideloaded under). By hand:

1. Build for the watch's product id (as above).
2. Connect the watch over USB and copy `pulse-eco/bin/vozduh.prg` into `GARMIN/Apps/`, then
   unplug: the watch installs it. Watches that mount as a drive take a plain copy. MTP-only
   watches, such as the fr955, mount nothing on macOS: use an MTP client (OpenMTP, or libmtp's
   command line tools, `brew install libmtp`):

   ```sh
   mtp-folders                                               # the numeric id of GARMIN/Apps
   cp pulse-eco/bin/vozduh.prg /tmp/<NAME>.PRG               # the watch keeps the local file's name
   mtp-sendfile /tmp/<NAME>.PRG <AppsId>/<NAME>.PRG
   ```

   A path (`/GARMIN/Apps/<NAME>.PRG`) fails with "Parent folder could not be found": give the
   folder id.
3. Keep the same `<NAME>` for every build: the app's storage (`Apps/DATA/<NAME>.*`) and its log
   (`Apps/LOGS/<NAME>.TXT`, written when that file exists; a debug build's developer logs land
   there) go by it. Once installed, the PRG no longer shows over MTP; `DATA` and `LOGS` still do.
   To read the log, `mtp-files` lists each file's id, then `mtp-getfile <fileid> <local file>`.

With VS Code, *Monkey C: Build for Device* in the command palette builds for the watch.

### Store package

```sh
monkeyc -f pulse-eco/monkey.jungle -o pulse-eco/bin/vozduh.iq -y "$KEY" -e -r
```

`-e` exports an `.iq` with a build for every product in the manifest. `-r` strips debug code.
`npm run package` does the same. The listing text, icon and upload steps are in
[store/listing.md](../store/listing.md).

## Formatting

Prettier with [`@markw65/prettier-plugin-monkeyc`](https://www.npmjs.com/package/@markw65/prettier-plugin-monkeyc)
(print width 100, see `.prettierrc.json`):

```sh
npm ci
npm run prettier:check   # CI-style check
npm run prettier:fix     # rewrite files
```

The plugin parses Monkey C, so `prettier:check` also catches syntax errors. It and
`npm run color-audit` need no Garmin SDK; CI runs `prettier:check` on every push to `main` and on
every pull request (`.github/workflows/format.yml`).

## Lint / type checking

Monkey C has no standalone linter, but the compiler's type checker and warnings do the same job
with no extra dependencies:

```sh
monkeyc -f pulse-eco/monkey.jungle -d fr955 -o pulse-eco/bin/vozduh.prg -y "$KEY" -l 3 -w
```

`-l` sets the type-check level: `0` off, `1` gradual, `2` informative, `3` strict. Run `monkeyc -h`
to see every option. `npm run lint` runs this and is clean: it fails on any error outside
`LINT_ALLOWED` in `scripts/ciq.sh`. With no device named it also checks `vivoactive3m`, the
manifest's lowest API level (3.2.0): a newer call without a `has` guard in the `if` around
it shows up there as "not supported for device". The checker doesn't see a guard inside another
function, so keep the `has` at the call site.

## Unit tests

Connect IQ ships a unit test framework, Run No Evil (`Toybox.Test`). Tests are free functions
annotated `(:test)` that take a `Logger` and return `true` on success:

```monkeyc
import Toybox.Lang;
import Toybox.Test;

(:test)
function colorUtils_eachLevelHasItsColor(logger as Test.Logger) as Boolean {
    Test.assertEqual(0x00ffaa, getPollutionPM10ColorValue(0));
    Test.assertEqual(0xff55ff, getPollutionPM10ColorValue(1000));
    return true;
}
```

Build with `--unit-test` and run in the simulator. Tests run **only** in the simulator, and the
compiler strips `(:test)` code from non-test builds.

```sh
monkeyc -f pulse-eco/monkey.jungle -d fr955 -o pulse-eco/bin/test.prg -y "$KEY" -w --unit-test
connectiq &
monkeydo pulse-eco/bin/test.prg fr955 -t                                  # all tests
monkeydo pulse-eco/bin/test.prg fr955 -t colorUtils_eachLevelHasItsColor  # one test
```

Tests live in `pulse-eco/test/`, which is in `base.sourcePath` in `monkey.jungle`. Name them
`<area>_<behavior>` and put the expected value first (`Test.assertEqual(expected, actual)`). The runner
starts the whole app for every test and ignores web requests (`unit test: web request ignored`), so unit
tests cover pure logic and models; flows that need the network belong in the simulator.

A test must not end with a toast on screen: the simulator crashes (SIGSEGV, and macOS shows a
"quit unexpectedly" dialog) when the test app ends while a `WatchUi.showToast` is still up. No
test reaches a toast today: they come only from a fetch error in `Widget` (shown by `AppView`'s
next draw). A test that drives that path has to mute the toast. Crash reports are in `~/Library/Logs/DiagnosticReports/simulator-*.ips`; quitting
the simulator with `pkill` leaves none.

Layout tests (`test/LayoutTest.mc`) draw the worst case into a buffered bitmap the size of the
simulated screen and check that every text box is inside the visible area. They are only as good
as the device they run on, so `npm run test:devices` runs the suite on one device per screen size
and shape. The first run after the simulator switches devices sometimes never starts: a run that
prints nothing in `CIQ_START_TIMEOUT` seconds (default 30) or ends without a word gets the simulator
restarted and one more try, and each run stops after `CIQ_TEST_TIMEOUT` seconds (default 180).

`monkeydo`'s exit code means nothing for tests (it exits 1 even when all pass), so `scripts/ciq.sh`
reads the `RESULTS` summary instead.

## Common changes

- **Add a city:** add `[id, name, country]` to `allCities()` in `pulse-eco/source/services/Cities.mc`,
  where `id` is the pulse.eco subdomain, at its A-Z place in its country (a capital goes first,
  and into the capitals of `cities_orderMacedoniaThenCapitalsThenAlphabetical`). Check that
  `https://<id>.pulse.eco/rest/overall` returns PM values first; `https://pulse.eco/rest/city`
  lists every city.
- **Refresh the areas** (before a release; sensors come and go):
  `python3 -I scripts/areas.py && npm run prettier:fix`, then review the diff of
  `pulse-eco/source/services/Areas.mc`. An area id is stored on watches: never rename one.
- **Add a device:** add an `<iq:product id="…"/>` to `pulse-eco/manifest.xml` (or use *Monkey C:
  Edit Products*), then download that device in SDK Manager. Check its API level
  (`connectIQVersion` in `~/Library/Application Support/Garmin/ConnectIQ/Devices/<id>/compiler.json`)
  against the APIs the app uses, and if it has a new screen size, add it to `test-devices` in
  `scripts/ciq.sh` and run `npm run test:devices`. A 1-bit device (`bitsPerPixel` 1) also needs
  `<id>.excludeAnnotations = colors8;color;hands` in `pulse-eco/monkey.jungle`; one with physical hands
  (`analogHands` in its `simulator.json`) builds `(:hands)` instead (`...;nohands`).
- **Change a screen:** lay it out in `screens/ScreenLayout.mc` as `TextItem`s and keep a
  `layout_*` test for its worst case, so `npm run test:devices` catches text that leaves the screen.
- **Use something in the glance:** annotate it `(:glance)` and check memory on fr245 (32 KB): debug
  builds log `memory used=… total=…` under `screen:glance`.
- **Add an error message:** add the code to `errorCodeMessage` in
  `pulse-eco/source/services/ErrorCodes.mc` (plain words, short),
  and a case to `errorCodes_plainMessages`.

## Commits

History uses conventional commits: `feat:`, `fix:`, `refactor:`, `docs:`, `chore:`.
