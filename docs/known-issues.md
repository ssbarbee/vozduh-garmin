# Known issues

Found while reading the code on 2026-12-19. None of these has been reproduced in the simulator yet.
Delete each entry when it is fixed, or move it to a GitHub issue.

## Bugs

1. **The cache is effectively off.** `_CACHE_DURATION_SECONDS = 1` sits next to a "15 Minutes"
   comment (`pulse-eco/source/services/GetOverallService.mc:15`), so every open hits the network.
   Fix #2 before raising it back to 15 minutes.
2. **The progress bar sticks on a cache hit after settings.** `AppView.onShow` queues the progress
   bar *before* calling the fetch (`AppView.mc:31`). On a cache hit, `App.handleOnGetOverallSuccess`
   skips `hideProgressBar()` because `cached == true` (`App.mc:86`). `onShow` then pushes
   "Fetching..." and nothing pops it. The 1-second cache hides this, which is probably why it was
   lowered.
3. **PM2.5 colors use the wrong max.** `getPollutionPM25ColorValue` calls
   `getColorValue(SEGMENTS, 0, 200, value)`, but its segments are built on
   `PM25_MAX_UPPER_BOUND` (110) (`services/ColorUtils.mc:113`). PM2.5 shows greener than its
   thresholds; for example, 60 µg/m³ ("bad") renders orange.
4. **The PM2.5 details screen uses the PM10 color function** (`screens/details/DetailsView.mc:113`).
5. **"Previous page" from the first details screen shows a blank screen.** `(0 - 1) % 2` is `-1`
   in Monkey C (`screens/settings/SettingsDelegate.mc:93`). `DetailsView(-1)` matches neither
   pollutant, so it draws nothing. `(detailsId + 1) % 2` gives the right wrap for two pages.
6. **Details can crash on missing values.** `DetailsView.getMessage` calls `.toNumber()` on both
   `pm10` and `pm25` whatever page is shown (`DetailsView.mc:21-22`). A city that reports only one
   of them would crash on `null`.
7. **The `ViewModel` constructor self-assigns.** It takes `overAllModel` but writes
   `self.overallModel = overallModel` (`models/view/ViewModel.mc:20`). It's harmless today because
   `App` passes `null`, but it is wrong.
8. **`renderText` drops prefix + text with no suffix.** Only three prefix/text/suffix combinations
   are drawn (`services/TextRender.mc:39-61`).
9. **Typo:** "powerd by" (`AppView.mc:204`).
10. **The noise key never matches.** The API sends `noise_dba`, but `mapToOverallModel` reads
    `values["noiseDba"]` (`services/GetOverallService.mc:34`), so noise is always `null`. It isn't
    shown today.
11. **"N/A" values aren't handled.** The API sends the string `"N/A"` for missing values: `no2` and
    `o3` were `"N/A"` for both Skopje and Strumica on 2026-12-19. `AppView` only null-checks, and
    `"N/A".toNumber()` is `null`, so a city reporting `"N/A"` for pm10, pm25 or temperature would
    likely crash in the color functions.

## Gaps

- **No glance view.** On Connect IQ 4+ devices (most of the products in `manifest.xml`), a
  `widget` is compiled as a device app. Without `getGlanceView()` it does not show in the glance
  loop.
- **Device list from 2023.** Newer products are missing from `manifest.xml`.
- **No tests; CI checks formatting only.** See [development.md](development.md#unit-tests).
- **Dead code:** `GetAllSensorsService` and `SensorModel` are unused, and `launcher_icon1.png` is
  unreferenced.
- **Unused data:** `no2`, `o3`, `humidity`, `pressure` and `noiseDba` are parsed but not shown.
