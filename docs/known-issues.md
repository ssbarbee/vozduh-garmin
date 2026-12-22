# Known issues

Delete each entry when it is fixed, or move it to a GitHub issue. The bugs found when this file was
started (2026-12-19) are fixed, each with a unit test; see `git log --grep fix:`.

## Gaps

- **Glances that don't update live show only what the widget fetched.** fr245, fr55, fenix 6/6S,
  enduro, MARQ (Gen 1), Instinct 2/2S/2X/Crossover and Descent G1 (`glance.liveUpdates` false in
  the device files) refresh glances in the background: the system starts the glance, draws it and
  can stop it before a web request answers. Their glance shows the last data the widget
  fetched, or "No data yet". A background service (`Toybox.Background`, temporal events) would
  keep it current, at the cost of a new permission.
- **The simulator can only be driven from the Claude desktop app.** Unit tests cover models,
  layouts and menu builders; screen taps and swipes need computer use (CLAUDE.md), and
  button-only watches (Instinct, most Forerunners in their button paths) are checked by hand.
- **Unused data:** `no2`, `o3`, `humidity`, `pressure` and `noiseDba` are parsed but not shown.
- **Instinct Crossover hands, unverified on a watch.** The layouts keep a strip clear for the
  hands held at 9:15 (`parkHands`); the simulator draws them there. Nobody has checked a real
  Crossover. 1-bit watches show no toasts: the Crossover simulator crashes drawing one.
- **"Select a city!" still toasts on 1-bit watches.** Leaving the first-run menu without a city
  calls `WatchUi.showToast` behind `has :showToast` only (`SettingsDelegateSettingDelegate.onBack`),
  so the Instinct Crossover (API 3.4) gets the toast its simulator crashes drawing.

## API quirks to keep in mind

- `String.substring(start, null)` (to the end) needs API 3.3.2, and `WatchUi.showToast` API 3.4.
  `minApiLevel` is 3.2.0, and some watches still run 3.3.1 (fr245), so use
  `substring(start, s.length())` and guard newer calls with `WatchUi has :name`.
- The widget carousel never sends up/down to a widget's base view: Start or a tap must open
  everything (here the details pages).
