# Architecture

The app, **Vozduh**, is a Garmin Connect IQ **widget** written in Monkey C. It reads the city-wide averages from
the [pulse.eco](https://pulse.eco) REST API and shows PM10, PM2.5 and temperature, color-coded by
severity, for one of the 20 Macedonian cities. It has a full screen (dashboard, details, settings) and a glance.

## Source layout

```
pulse-eco/
├── manifest.xml            app id, type="widget", entry="App", 119 products, permissions
├── monkey.jungle           build config; sourcePath = source;test
├── resources/              strings (AppName), launcher icon (drawn by scripts/make-icon.py)
├── source/
│   ├── App.mc              AppBase (glance-safe): lifecycle, getGlanceView, creates Widget
│   ├── Widget.mc           the full widget: ViewModel, main view, service callbacks
│   ├── AppView.mc          main screen: dashboard or messages, laid out once per change
│   ├── models/
│   │   ├── services/       API response model (OverallModel)
│   │   └── view/           ViewModel (screen state), LineModel (one message line)
│   ├── screens/
│   │   ├── MainInput.mc    what Start/tap does on the main screen (mainSelectAction), hints
│   │   ├── ScreenLayout.mc layouts as text boxes, fit checks, gauges, readable colors
│   │   ├── details/        DetailsView: one pollutant + a health message
│   │   ├── glance/         GlanceView and its model (runs in the glance process)
│   │   └── settings/       input delegates: main-screen input, settings menu, country/city picker
│   └── services/           HTTP service + cache, Skopje areas (Areas, AreaRequest), settings in
│                           Storage, cities, readings, colors, error codes, idle close,
│                           developer logging (DevLog, DevLogUi)
└── test/                   Run No Evil unit tests ((:test) functions; stripped from app builds)
```

Every `.mc` file compiles into one global namespace. Free functions and global variables defined
in one file (for example `getCitySettingValue()` or `errorCodeMessage()`) are used in others
without imports. Only `Toybox.*` modules need `import`.

## Two processes: widget and glance

On watches with a glance list, the system runs the app in **glance mode**: a separate process
with 32-64 KB that loads only code annotated `(:glance)`. It constructs `App`, calls
`initialize`, `onStart`, `getGlanceView` and `onStop`, and nothing else. That is why:

- Global array and dictionary literals are created at startup in every process, the glance
  included, whether or not they are annotated. Tables therefore live inside functions
  (`allCities()`, `errorCodeMessage()`, `levelName()`): the 35-city constant used to take about
  7 KB of fr245's 28 KB glance, and the glance went from 22 KB to 15.5 KB (debug) without it.
- `App` is `(:glance)` and small: lifecycle logging, `getGlanceView`, and `getInitialView`, which
  creates `Widget` (`Widget.mc`). `Widget` owns the ViewModel, `AppView`, the delegates and the
  service callbacks, so none of that loads in the glance process. Strict lint reports `App`'s use
  of `Widget` as three "not available in all function scopes" errors (`Widget`, `initialize`,
  `start`; `LINT_ALLOWED` in `scripts/ciq.sh`), which is expected.
- Everything the glance calls is `(:glance)`: `DevLog`, the colors, `parseReading`, the settings
  getters, the cache helpers in `GetOverallService.mc`, `requestPlace` and `AreaRequest`, and
  `GlanceView.mc` itself. Calling
  non-glance code from the glance crashes with "symbol not found", and only at run time.
- The glance doesn't load the city table. The settings menu stores the display name in
  `AppSettings.cityName` for it.

The glance shows the cached readings of the selected city, with the time they are from, or the
day ("17 Dec") when they aren't from today, so days-old readings don't pass for current ones.
`fitGlance` fits both lines once per model: glances run from 110 px wide (Instinct Crossover),
and on round screens the circle cuts the title row's right end (the simulator draws the glance
at the top), so the title gets 90% of the width there and cuts the city short ("STAR DOJR.
08:10"), never the time; the readings row narrows its gap, then shrinks its font
("PM10 189 PM2.5 187" in FONT_XTINY on fr955). On the Instincts with a subscreen and the
Descent G1, the subscreen window and the ring around it cover the right end of both rows
(Instinct 2: from 94 of 164 px), so both get only the width left of the ring (`glanceClearWidth`,
from `WatchUi.getSubscreen()`; the glance's own position isn't exposed, so it is taken as
centered, with a margin). There the readings need 155 px even in the smallest font, so the row falls back
to a compact form, "PM 189/187" (PM10 first, as on the dashboard), and messages to a short one
("Pick a city", "No data now").
The glance model is built from Storage when the glance appears and after its fetch, not on
every draw. When the cache is stale it fetches,
at most once per cache period (`shouldGlanceFetch`). Watches whose glance doesn't update live
(`glance.liveUpdates` false: fr245, fr55, fenix 6/6S, enduro, MARQ Gen 1, Instinct
2/2S/2X/Crossover, Descent G1) refresh glances in the background and can stop them before a
response arrives, so there the glance shows what the widget last fetched. On API 4+ watches, an app without
`getGlanceView()` doesn't appear in the glance list at all. On API 3.x carousel watches (venu,
venusq, fr645m, vivoactive 4) the glance is never used.

## Startup and data flow

```mermaid
sequenceDiagram
    participant App as Widget
    participant Svc as GetOverallService
    participant Store as Application.Storage
    participant API as pulse.eco
    participant View as AppView

    App->>App: start(): ViewModel, AppView, SettingsDelegate
    alt not onboarded
        App->>View: updateView(showOnboarding = true)
    else onboarded
        App->>Svc: makeRequest(force = false)
        Svc->>Store: cachedDate for this city younger than 15 min?
        alt fresh
            Svc-->>App: onSuccess(model, cached=true, cachedDate)
        else stale, missing or forced
            Svc-->>App: onLoading() → last readings, "updating..."
            Svc->>API: requestPlace: /rest/overall, or /rest/dataRaw per sensor (AreaRequest)
            API-->>Svc: onReceive(code, data)
            alt 200
                Svc->>Store: save cachedDate + cachedData for this city
                Svc-->>App: onSuccess(model, cached=false, now)
            else error
                Svc-->>App: onError(code)
            end
        end
        App->>View: updateView(viewModel)
    end
```

`Widget` owns a single `ViewModel` (`loading`, `showOnboarding`, `error`, `overallModel`,
`cachedDate`, `updateFailed`). Service callbacks mutate it and call `AppView.updateView()`, which turns it into
one of two things:

- a `DashboardModel` (`buildDashboardModel`) when there is at least one PM reading, or
- messages (`buildMainLines`): onboarding, an error (`errorCodeMessage`), or the city's name over
  "No readings right now" for a quiet city (errors aren't about the city, so they don't name it),
  each with a hint for
  Start/tap ("Tap to retry" on touch screens, "Press Start to retry" otherwise, with the name
  printed at that button: GPS on the 1-bit Instincts except the Crossover and on the Descent G1, Enter on the Instinct
  Crossover AMOLED, `startButtonName`), laid out by
  `layoutMessages`: word-wrapped to the circle's width at each row, no lone last word, fonts
  shrinking until it fits with every word whole; Instinct screens drop the hint, then the city, before the message.

A stale cache entry stays in Storage until a new response replaces it, so the glance always has
something to show. When a fetch fails, `Widget.handleOnGetOverallError` shows that last response
(`loadOverallCache`) instead of the error, plus a short toast on API 3.4+ color watches
("Offline" or "Update failed", `errorToast`: toasts cut off at about 17 characters). The toast
waits for the main view's next draw (`AppView.showToastLater`): with no phone the request fails
at once, inside `getInitialView`, before any view is up. 1-bit watches get no toast at all
(`canShowToast`): the Instinct Crossover crashes drawing any toast, with or without an icon. Where
there are no toasts, a failed refresh of readings still fresh puts "Update failed" in the footer
(`ViewModel.updateFailed`); older readings say "Outdated data" there anyway. The
dashboard marks data older than the cache period (`DashboardModel.stale`): its footer says
"Outdated data" in amber (`STALE_TEXT`), so the words say it as well as the color, and the title
keeps the time it is from ("Skopje 22:49", or "Skopje 28 Sep" when it isn't from today,
`dataTimeLabel`). A city with
nothing cached, or whose last response had no PM reading, shows the error. An area whose requests
partly failed counts as a failed fetch when PM10 or PM2.5 is missing from the rest
(`AreaRequest.finish`).

### Loading

There is no progress bar. When a fetch starts (`onLoading` → `Widget.handleOnGetOverallLoading`),
the city's last response, however old, goes on screen at once with "updating..." in the footer
(`DashboardModel.updating`); with nothing saved the screen says "Fetching <city>...". Start
still opens the details over the last readings. The response then replaces the numbers in
place, in the same fonts; the footer row goes and the stack re-centers by half a row. An earlier version pushed a `ProgressBar` view and popped it after every fetch:
for a fetch that takes under a second, that slid a view in and out on almost every open (the
cache lasts 15 minutes), which read as the screen jittering.

`AppView` lays the screen out once per change (`updateView` starts a search, the next `onUpdate`
runs it) and only draws on later frames, including those of the system's slide-in animation. On
watches with a subscreen or hands the search takes several draws (below); the old screen stays up
until it is over.

## Layout

Screens are laid out as `TextItem` boxes (`screens/ScreenLayout.mc`) before anything is drawn.
`layoutDashboard` and `layoutDetails` try their largest fonts first and keep the first
arrangement that `checkLayout` accepts: every box inside the safe area and no two overlapping. The
safe area is the circle minus the gauge ring on round screens, and the screen minus a margin on
rectangles. Stacks are placed as near the center as their top and bottom rows allow
(`placeStack`). When no number font fits (as on 208 px screens), the dashboard goes compact:
`FONT_SMALL` numbers and no gaps between rows.

**One try per draw.** The system kills an app whose callback runs too long ("Watchdog Tripped
Error"). The limit is per watch: `watchdogCount` in its `simulator.json`, 120000 on the Instinct
2/2S/2X, Instinct Crossover, Descent G1, fr55, fr245, fr255/255S, enduro and fenix 6/6S, 240000 on
the rest. One try costs up to about 30000 on the Crossover and 40000 on the Instinct 2 (release builds in
the simulator), and a search may need a dozen, so 1.1.5 and older crashed there in the simulator: the Instinct 2 when readings arrived, the
Crossover on its first draw. So a search is an object (`DashboardSearch`, `DetailsSearch`,
`MessagesSearch`) whose `next` tries one layout, and the views call `searchLayout` once per draw:
one try on watches with a subscreen or hands (`oneTryPerDraw`), the whole search on the others.
`layoutDashboard` and the other `layout*` functions run a search to its end, for the tests. The
unit-test runner has no watchdog, so a layout change is only proven by running a release build of
the app on `instinct2` and `instinctcrossover`.

Because the layouts are plain data, unit tests check them: `layout_*` tests build the worst case
(three-digit readings, the longest city name) on a buffered bitmap the size of the simulated
screen. `npm run test:devices` runs them on one device per screen size and shape.

- **Main screen (dashboard):** city and time ("Skopje 09:58", the city cut short to fit its row,
  never the time); PM10 and PM2.5 in columns, large and colored by level; the worse of the two
  levels in a word, in its color ("Bad"); temperature in white; a footer only for the state of
  the data ("updating...", "Outdated data"). Fonts are chosen with the footer row, so the numbers
  keep their size when a response lands; fresh data then drops the empty row and the stack
  re-centers, which gives the title more room. The whole title is tried before a cut one, and a
  cut one before a smaller number font. pulse.eco publishes no data license and asks for no on-screen credit; it is
  credited in the Store listing and the README. The unit is on the details title, not here. On
  round screens, edge gauges fill up the left edge (PM10) and the right edge (PM2.5) in
  proportion to their scale's top (`drawGauges`).
- **Details:** "PM2.5 (µg/m3)", the reading, then the health message word-wrapped under it: the
  level, then what it means for exercise outside (after the EPA's AQI activity guidance for
  particle pollution and the EEA's European Air Quality Index advice) (`layoutDetails`, rows
  from `wrapMessages`). The largest message font that shows every word
  wins, and the reading shrinks first. Screens under 240 px may show only the first sentence, the
  level ("Bad air quality."); `layout_detailsShowTheWholeMessage` checks every level on every
  test device, and fails if a 240 px or larger screen needs `FONT_XTINY`. Messages stay under ~50
  characters for that.
- Colors are checked for accessibility; see [Colors and accessibility](#colors-and-accessibility).

### Black-and-white watches

The Instinct 2/2S/2X/3 Solar/E/Crossover and Descent G1 have 1-bit screens. `monkey.jungle`
builds them with the `(:mono)` variants of a few functions and every other watch with `(:color)`
(`base.excludeAnnotations = colors8;mono;hands`, and `<device>.excludeAnnotations =
colors8;color;hands` for each 1-bit device, `colors8;color;nohands` for the Crossover; a device
line replaces the base value, so it repeats the `colors8` and `hands` choices). A new
1-bit device needs its own line there.

- `isMonochrome()` is true there. `displayColor` (used by `TextItem.draw` and the glance) turns
  every non-black color white, because the device rounds grays and dark level colors to black.
- No gauges (`hasGauges`). The level word every dashboard shows (`worseLevel`, `levelName`)
  carries the level here alone, in white.
- Their screens are semi-octagons: a square with 45° corner cuts of about 23% of the side
  (measured on the simulator skins), handled by `isOctagonScreen`, `boxInside`,
  `safeHalfWidth` and `fitHalfHeight`.
- Most have a subscreen window in the top-right corner (`WatchUi.getSubscreen()`, API 3.2.7).
  It hides what the main screen draws under it, and so does the ring drawn around it: together a
  circle with 5/7 of the window's width as its radius (`subscreenRadius`; 44 px for the Instinct
  2's 62 px window, measured on the simulator skins). `checkLayout` rejects boxes under it,
  `placeStack` and the details title move below it, and message rows beside it either end
  before it or skip below it. Where there is no height left below it, the right column (and the
  left one, as far as it must) or the details title slides left instead (`slideOffSubscreen`). If a message still doesn't fit, `layoutMessages` drops the hint
  line. The dashboard uses the window: the temperature goes inside it (`subscreenTemperature`)
  and the city and time beside it (`placeBesideSubscreen`), with the readings and level word below.

### Instinct Crossover hands

Both Instinct Crossovers (1-bit and AMOLED) have physical watch hands over the screen. Apps can't
hide them, only move them: the main and details views hold them at 9:15 when they show
(`parkHands`, `View.setClockHandPosition`, API 3.3), so they lie across the middle of the screen
with the round hub at the center. `monkey.jungle` builds the two with the `(:hands)` variants
(`<device>.excludeAnnotations = ...;nohands`, every other watch excludes `hands`).

- `handsShape` gives the hub's radius and the hands' half width, from the simulator's device
  files plus a margin: 22/12 px on the 176 px Crossover, 24/17 on the 390 px AMOLED.
  `underHands` and `handsClearance` turn that into the strip a box must stay out of: the hands'
  width beside the hub, the hub's height over it. `checkLayout` rejects boxes under the hands.
- `placeStack` splits the dashboard around them (`splitAroundHands`): the rows above some row
  end just above the hands, the rest start just below; of the splits that fit, the one that
  moves the rows least. A lone pollutant column keeps the left column's place, beside the hub,
  and the last fallback sets the temperature in the labels' font: the 176 px screen has 160 px
  of rows minus a 46 px strip.
- Messages split the same way (`messagesAroundHands`): the message above, the hint below,
  else fewer lines above. Details rows that would land under the hands move below them
  (`wrapLines`).
- The glance sits above the hands; it needs nothing.

## Screens and input

```mermaid
flowchart LR
    Main[AppView<br/>SettingsDelegate] -- Menu --> Menu[Menu2: City / Refresh, once a city is set / Done<br/>SettingsDelegateSettingDelegate]
    Menu -- City --> City[CheckboxMenu: cities<br/>CityMenuDelegate]
    Menu -. City, several countries .-> Country[Menu2: countries<br/>CountryMenuDelegate]
    Country -. country .-> City
    City -- pick --> Menu
    Menu -- Done / back --> Main
    Main -- Start, tap: first run --> Menu
    Main -- Start, tap: error --> Main
    Main -- Start, tap, next / previous page: readings --> Det[DetailsView pm10/pm25<br/>DetailsDelegate]
    Det -- Next / Previous --> Det
    Det -- back, next past PM2.5, previous before PM10 --> Main
```

- **Main screen input** is `SettingsDelegate`. Despite its name, Start or a tap (`onSelect`) does
  whatever the screen offers (`mainSelectAction`, `screens/MainInput.mc`): the menu on first run
  (touch watches may have no Menu button), a forced fetch after an error or with no readings, and
  the details when there are readings. In the widget carousel the base view never receives
  up/down, so Start/tap is the only way in there.
- **Watches without a menu button** (vivoactive 6, Venu 4, Venu X1, Approach S72: only select and
  back) open the settings with Garmin's action menu: `AppView` shows its hint at the screen's edge
  (`setActionMenuIndicator`, API 5.1.1) and `SettingsDelegate.onActionMenu` opens the menu.
- **While a fetch runs**, Start opens the details if the last readings are on screen, and does
  nothing on "Fetching <city>..." (see [Loading](#loading)).
- **Details** page only through pollutants the city reports right now (`availableDetailsIds`), in
  one loop through the main screen (`pageAfter`): next goes main -> PM10 -> PM2.5 -> main, previous
  the other way. `DetailsDelegate` keeps the open pollutant, not its position, so a refresh that
  adds or drops one doesn't change where next leads. Leaving the last page pops back to the main screen, so the stack is never more
  than one details view deep.
- **City selection:** City opens the city list (the country list is skipped while the table
  has one country). Picking a city sets the global `selectedCity`, relabels the City item and
  closes the lists. Leaving the settings menu (`onBack` or Done) saves it,
  together with its display name (shown on the main screen and the glance), and sets the
  in-memory refresh flag (`setRefreshOverall`). On first run it also sets `AppSettings.onboarded`;
  without a pick it just closes, back to the welcome screen.
  The refetch happens later, in `AppView.onShow`, which checks that flag. The settings code never
  calls the service directly.
- **City changed mid-fetch:** the menu works while a fetch runs, so a response can arrive for a
  city that is no longer selected. `GetOverallService.onReceive` still caches it for that city,
  but drops it instead of showing it under the new city's name.
- **Refresh** sets the same flag plus `refreshForced`, so the next fetch skips the cache.
- **Idle close:** 90 seconds without input (`IDLE_CLOSE_MS`, `services/IdleClose.mc`) close the
  app from any screen, so a forgotten one doesn't stay up. Every input handler and view `onShow`
  calls `userActive()`, which restarts a one-shot timer. Scrolling a system menu isn't reported to
  the app, so there the time runs from opening the menu or the last pick. A city picked in an
  open settings menu is saved first (`savePickedCity`). It leaves as Back does, popping one view
  at a time until the app ends: after `System.exit()` the simulator hangs on the next launch, so
  that is only the fallback. This is the app's only timer: a watch allows few at once (3 by
  default in the SDK docs), and in the fr955 simulator a fourth running one ends the app with
  "Too Many Timers Error", which `try`/`catch` doesn't catch (measured by the Groove project).

## Persistence

All state lives in `Application.Storage`:

| Key | Type | Written by |
| --- | --- | --- |
| `AppSettings.city` | String: a pulse.eco subdomain, or `<city>:<area>` for an area | settings menu; `Widget.start`, when a stored area is gone (falls back to its city) |
| `AppSettings.cityName` | String (label for the main screen and the glance: "Skopje", "Karposh") | settings menu; `Widget.start` keeps it in step (`refreshPlaceDetails`) |
| `AppSettings.sensors` | String: an area's sensor ids, comma-separated; absent for a city | settings menu; `Widget.start` keeps it in step with `Areas.mc` |
| `AppSettings.onboarded` | Boolean | settings menu, first run |
| `GetOverallService.cachedDate.<city>` | Number (epoch seconds) | `GetOverallService`, glance |
| `GetOverallService.cachedData.<city>` | Dictionary (raw API JSON) | `GetOverallService`, glance |
| `Glance.lastFetch` | Number (epoch seconds) | glance, to fetch at most once per 15 min; the settings menu clears it when the city changes |

Renaming a key silently resets that value for existing installs. `AppSettings.refreshOverall`,
an older one-shot flag, is no longer read or written: the flag now lives in memory.

## pulse.eco API

- `GET https://{city}.pulse.eco/rest/overall` → `{ cityName, values: { no2, o3, pm25, pm10,
  temperature, humidity, pressure, noise_dba } }`. Values arrive as **strings**. A missing value is
  `"N/A"` or absent, and a dormant city returns `"values": {}`. No authentication is needed: on
  2026-12-19, `/rest/overall` and `/rest/sensor` both answered 200 without credentials, although
  the pulse.eco API docs still say a login is required.
- `GET https://pulse.eco/rest/city` → every city (55 in 15 countries on 2026-12-19) with names,
  country and location. `allCities()` (`services/Cities.mc`) has the 20 Macedonian ones:
  Vozduh is Macedonia only. It leaves out `kocani`, a second Kochani site with one sensor
  that reported PM2.5 equal to PM10, next to `kochani` with the MOEPP station (both are
  "Kochani" in the API). The other 34 cities are in `Cities.mc` at commit d36c6cb. Quiet cities
  answer `"values": {}` and get the no-readings screen.
- `GET https://{city}.pulse.eco/rest/dataRaw?sensorId=…&from=…&to=…` → one sensor's readings in a
  time window, oldest first, as a JSON **array** of `{ sensorId, stamp, type, position, value }`
  (without `type`, every type: 1.5-4 KB for 40 minutes). Used for areas. One sensor per request:
  a comma-separated list returns `[]`.
- `GET https://{city}.pulse.eco/rest/sensor` (every sensor, 39 KB for Skopje) and
  `/rest/current` (every sensor's latest readings, also 39 KB): too large for a watch, used only
  by `scripts/areas.py`.

### Areas

pulse.eco has no areas, only sensors with positions. An area (`Skopje - Karposh`) is a
municipality: `scripts/areas.py` takes its boundary from OpenStreetMap (Nominatim) and keeps up to
four of the sensors in it with PM10 in the last 30 minutes (the app's own window), pulse.eco's own devices first,
then those that also report PM2.5 and temperature, then the nearest the middle. It writes `allAreas()` (`services/Areas.mc`, `[id, menu name,
sensor ids]`); an area with no sensor is left out (Saraj and Shuto Orizari on 2026-12-20).
Sensors come and go: rerun it before a release. `allCities()` lists a city's areas right after
it, so the menu reads "Skopje", "Skopje - Aerodrom", ...; the main screen and the glance show only
the area's own name ("Karposh"), where room is short (`placeLabel`).

`requestPlace` sends a city to `/rest/overall` and an area to `AreaRequest`, which reads its
sensors one after another (`/rest/dataRaw`, the last 30 minutes), takes each one's latest PM10,
PM2.5 and temperature, and hands the rounded averages on as an `/rest/overall`-shaped response,
so the cache, the screens and the glance treat areas like cities. A sensor with nothing recent
adds nothing; with no recent value at all the area gets the no-readings screen. A connection
error at the first sensor ends the fetch with that error. `makeWebRequest`'s documented response
types leave JSON arrays out; they arrive as `Array` in the simulator, and the callback checks
for one. The glance fetches an area only with `GLANCE_AREA_MEMORY` (20 KB) free; otherwise it
shows what the widget fetched.

Memory: a sensor's whole response (every type it measures, up to 3.5 KB of JSON) takes about
8 KB parsed, and the previous one is still held while the next request starts. The 64 KB
widgets (11 products: fr245, fr55, fenix 6/6S, enduro, venusq, Instinct 2/2S/2X/Crossover,
Descent G1) have only about 11 KB free in a
release build, so with less than `AREA_SPLIT_MEMORY` (24 KB) free an area asks for one type at
a time (`type=pm10`, ~350 bytes) from its two best sensors: 6 small requests instead of 4 large
ones. Release fr245 and fenix 6 peak at 53 KB of 61 KB that way (57.8 KB before, near a crash).
Debug builds on those watches don't fit at all (59 KB used at start): check their memory with a
release build and a temporary `System.println` of `getSystemStats()`.

To add a city, add `[id, name, country]` to `allCities()`, where `id` is its subdomain. Never rename an
id: it is what users have stored. Names are ASCII because watch fonts lack most diacritics. The
menus keep the table's order: the capital first, then A-Z. A row from another country brings
the country list back by itself; Macedonia stays first, then the other countries A-Z; in
each country the capital first, if pulse.eco has it, then A-Z
(`cities_orderMacedoniaThenCapitalsThenAlphabetical` holds the capitals). The city list shows
names only.

## Colors and accessibility

| Pollutant | Good ≤ | Moderate ≤ | Bad ≤ | Very bad ≤ | Above that |
| --- | --- | --- | --- | --- | --- |
| PM10 (µg/m³) | 20 | 50 | 100 | 180 | hazardous |
| PM2.5 (µg/m³) | 10 | 35 | 60 | 110 | hazardous |

`airQualityLevel` (`services/Readings.mc`) turns a reading into a level, and `levelColor`
(`services/ColorUtils.mc`) gives each level one fixed color, as AQI scales do: numbers, gauges,
the glance and the level word all use it. `scripts/color-audit.py` (`npm run color-audit`)
checks the palette as the fr955's 64-color MIP screen shows it (every channel snaps to
00/55/AA/FF), and `colorUtils_levelColorsReadOnBlackAndOnMip` checks contrast in the tests.

| Level | Color | Contrast on black | Why this color |
| --- | --- | --- | --- |
| Good | `#00FFAA` mint | 15.9:1 | a bluish green stays apart from yellow for red-green color blindness |
| Moderate | `#FFFF55` light yellow | 19.7:1 | AQI yellow |
| Bad | `#FFAA00` orange | 11.0:1 | AQI orange |
| Very bad | `#FF5555` light red | 6.7:1 | pure red is only 5.3:1 |
| Hazardous | `#FF55FF` magenta | 8.0:1 | AQI purple and maroon are 4.6:1 and 1.4:1 on black |

The fr55's screen has only 8 colors (each channel 00 or FF), where light yellow and orange would
be the same yellow. It builds its own `levelColor` (`(:colors8)` in `monkey.jungle`): cyan
`#00FFFF`, yellow `#FFFF00`, red `#FF0000`, magenta `#FF00FF`, white `#FFFFFF`. The lowest contrast
is 5.3:1 and neighbors stay at least 26.8 CIEDE2000 apart; the audit checks both palettes.

Rules behind it (December 2026 review):

- **Contrast (WCAG 1.4.3 / 1.4.11):** small text needs 4.5:1, large text and graphics 3:1. Every
  text color is at least 6.7:1 as the fr955's MIP screen shows it. The old gradients failed: dark red
  (very bad and hazardous) showed as `#AA0000`, 2.7:1, and identical for both; cold temperatures
  showed as `#0000AA`, 1.6:1; the unit and footer gray `#555555`, 2.8:1. The gauge track
  (`#333333`, shown as `#555555`) is below 3:1, but the number next to it carries the value.
- **Color blindness:** neighboring levels keep a CIEDE2000 distance of at least 12.5 under
  simulated protanopia, deuteranopia and tritanopia (Machado et al. 2009). The US EPA colors fall
  to 4.3 (green against yellow for protanopes, orange against red for deuteranopes); the old
  palette had 7.1 between good green and moderate orange for protanopes, and 0 between its top
  two levels.
- **Not by color alone (WCAG 1.4.1):** the dashboard names the level in a word, the details
  message starts with it, and old data says "Outdated data". 1-bit watches rely on those words only.
- **Fixed colors, not gradients:** a gradient adds no information, and on MIP screens its
  in-between colors snap to unrelated ones (an olive `#AAAA00` at 25 °C).
- **Temperature is white:** it isn't a health level, and green-to-red temperatures read like
  pollution levels next to the PM numbers.
- **The official scales don't fit a black watch face:** they were made for white map
  backgrounds. EPA's purple and maroon and the European index's dark red and violet
  (`#960032`, `#7D2181`) fall to 1.4–4.6:1 on black.

Sources: [WCAG 2.1 contrast](https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum),
[non-text contrast](https://www.w3.org/WAI/WCAG21/Understanding/non-text-contrast), the EPA and
EEA scales as published in Google's [air quality index list](https://developers.google.com/maps/documentation/air-quality/laqis),
South Coast AQMD's [accessible AQI scale](https://www.aqmd.gov/home/research/publications/may-june-july-2022/accessible-aqi-scale),
and the [MIP palette](https://forums.garmin.com/developer/connect-iq/f/discussion/236814/64-color-8-bit-rgb222-palette-hex-values).

## Error handling

`services/ErrorCodes.mc` maps HTTP status codes and Connect IQ communication codes to short,
plain messages: `-104` (no phone or Wi-Fi link) is "No phone
connection", timeouts "Connection timed out", 5xx "pulse.eco is down (502)", a body that isn't
JSON "pulse.eco sent bad data", `-402`/`-403` "Not enough memory", 404 "City not found on
pulse.eco", 429 "pulse.eco is busy, try later", other 3xx/4xx `pulse.eco error (<code>)`. Other
negative codes show `Connection failed (<code>)`, anything else `Something went wrong (<code>)`. `errorToast` is the short toast over cached readings.
