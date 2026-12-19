# Known issues

Delete each entry when it is fixed, or move it to a GitHub issue. The bugs found when this file was
started (2026-12-19) are fixed, each with a unit test; see `git log --grep fix:`.

## Gaps

- **Monochrome watches aren't supported.** The Instinct 2/2S/2X/3 Solar/E/Crossover and
  Descent G1 have 1-bit displays, where the air-quality colors (dark green, dark red) come out
  black on black. They need a palette that doesn't rely on color before they go into
  `manifest.xml`.
- **Glances on low-memory watches show only what the widget fetched.** fr245, fr55, fenix 6,
  enduro and MARQ (Gen 1) refresh glances in the background: the system starts the glance, draws it
  and stops it before a web request can answer. Their glance shows the last data the widget
  fetched, or "No data yet". A background service (`Toybox.Background`, temporal events) would
  keep it current, at the cost of a new permission.
- **The simulator can't be driven from scripts.** Unit tests cover models, layouts and menu
  builders, but the menu flow (tap City, pick a country, pick a city) and paging are checked by
  hand.
- **Lint (`npm run lint`, strict) isn't clean.** See the roadmap epic, PE-7.
- **Dead code:** `GetAllSensorsService` and `SensorModel` are unused, and `launcher_icon1.png` is
  unreferenced.
- **The launcher icon is 16x16** and gets scaled up to 26-70 px, depending on the watch.
- **Unused data:** `no2`, `o3`, `humidity`, `pressure` and `noiseDba` are parsed but not shown.

## API quirks to keep in mind

- `String.substring(start, null)` (to the end) needs API 3.3.2, and `WatchUi.showToast` API 3.4.
  `minApiLevel` is 3.2.0, and some watches still run 3.3.1 (fr245), so use
  `substring(start, s.length())` and guard newer calls with `WatchUi has :name`.
- The widget carousel never sends up/down to a widget's base view: Start or a tap must open
  everything (here the details pages).
