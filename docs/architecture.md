# Architecture

The app is a Garmin Connect IQ **widget** written in Monkey C. It reads the city-wide averages from
the [pulse.eco](https://pulse.eco) REST API and shows PM10, PM2.5 and temperature, color-coded by
severity.

## Source layout

```
pulse-eco/
├── manifest.xml            app id, type="widget", entry="App", products, permissions
├── monkey.jungle           build config (points at manifest.xml)
├── resources/              strings, launcher icon, (empty) main layout
└── source/
    ├── App.mc              AppBase: lifecycle, owns the ViewModel, handles service callbacks
    ├── AppView.mc          main screen: ViewModel → lines of text, progress bar
    ├── models/
    │   ├── services/       API response models (OverallModel, SensorModel)
    │   └── view/           ViewModel (screen state), LineModel (one rendered line)
    ├── screens/
    │   ├── details/        DetailsView: one pollutant + a health message
    │   └── settings/       input delegates: main-screen input, settings menu, city picker
    └── services/           HTTP services, Storage-backed settings, colors, text rendering, error codes,
                            developer logging (DevLog, debug builds only)
```

Every `.mc` file compiles into one global namespace. Free functions and global variables defined
in one file (for example `getCitySettingValue()` or `ERROR_CODE_MESSAGES`) are used in others
without imports. Only `Toybox.*` modules need `import`.

## Startup and data flow

```mermaid
sequenceDiagram
    participant App
    participant Svc as GetOverallService
    participant Store as Application.Storage
    participant API as pulse.eco /rest/overall
    participant View as AppView

    App->>App: onStart()
    alt not onboarded
        App->>View: updateView(showOnboarding = true)
    else onboarded
        App->>Svc: makeRequest()
        Svc->>Store: is cachedDate for this city fresh?
        alt cache hit
            Svc-->>App: onSuccess(model, cached=true, cachedDate)
        else cache miss / expired
            Svc-->>App: onLoading() → queue progress bar
            Svc->>API: makeWebRequest (GET, JSON)
            API-->>Svc: onReceive(code, data)
            alt 200
                Svc->>Store: save cachedDate + cachedData for this city
                Svc-->>App: onSuccess(model, cached=false, now)
            else error
                Svc-->>App: onError(ERROR_CODE_MESSAGES[code] or fallback)
            end
        end
        App->>View: updateView(viewModel)
    end
```

`App` owns a single `ViewModel` (`loading`, `showOnboarding`, `error`, `overallModel`, `cachedDate`).
Service callbacks mutate it and call `AppView.updateView()`. That rebuilds an `Array<LineModel>` and
calls `WatchUi.requestUpdate()`. `AppView.onUpdate` then draws the lines vertically centered with
`renderText()`, which can draw a line as three differently colored parts (prefix, value, suffix).

### Progress bar

Connect IQ won't push a view before the main view is on screen. `showProgressBar()` only sets
`_queuedProgressBar`. `AppView.onShow()` does the actual `WatchUi.pushView(ProgressBar)`, and
`hideProgressBar()` pops it.

## Screens and input

```mermaid
flowchart LR
    Main[AppView<br/>SettingsDelegate] -- Menu --> Menu[Menu2: City / Done<br/>SettingsDelegateSettingDelegate]
    Menu -- City --> Pick[CheckboxMenu: cities<br/>Menu2SampleSubMenuDelegate]
    Pick -- back --> Menu
    Menu -- Done / back --> Main
    Main -- Next page --> Det[DetailsView pm10/pm25<br/>DetailsDelegate]
    Det -- Next / Previous --> Det
    Det -- back --> Main
```

- **Main screen input** is `SettingsDelegate`. Despite its name, it also handles `onNextPage` into
  the details screens.
- **City selection** is stored in the global `selectedCity`. The menu items are the global
  `cityItems` array, so their checked state lasts across menu openings.
- **Applying settings:** when the settings menu closes, `SettingsDelegateSettingDelegate.onBack`
  saves the city and sets the `AppSettings.refreshOverall` flag. On first run it also sets
  `AppSettings.onboarded`. The refetch happens later, in `AppView.onShow`, which checks that flag.
  The settings code never calls the service directly.
- **Details:** `DetailsView(0)` shows PM10 and `DetailsView(1)` shows PM2.5, each with a health
  message picked from the same thresholds as the colors.

## Persistence

All state lives in `Application.Storage`:

| Key | Type | Written by |
| --- | --- | --- |
| `AppSettings.city` | String (pulse.eco subdomain) | settings menu |
| `AppSettings.onboarded` | Boolean | settings menu, first run |
| `AppSettings.refreshOverall` | Boolean (one-shot flag) | settings menu; cleared by `AppView.onShow` |
| `GetOverallService.cachedDate.<city>` | Number (epoch seconds) | `GetOverallService` |
| `GetOverallService.cachedData.<city>` | Dictionary (raw API JSON) | `GetOverallService` |

Renaming a key silently resets that value for existing installs.

## pulse.eco API

- `GET https://{city}.pulse.eco/rest/overall` → `{ cityName, values: { no2, o3, pm25, pm10,
  temperature, humidity, pressure, noise_dba } }`. Values arrive as **strings**. A missing value is
  `"N/A"` or absent. No authentication is needed: on 2026-12-19, `/rest/overall` and `/rest/sensor`
  both answered 200 without credentials, although the pulse.eco API docs still say a login is
  required.
- `GET https://{city}.pulse.eco/rest/sensor` → the sensor list. It is wired up in
  `GetAllSensorsService` but unused.

The city id doubles as the subdomain, so adding a city means adding a `CheckboxMenuItem` whose id is
its subdomain to `cityItems` (`screens/settings/SettingsDelegateSettingDelegate.mc`).

## Color scale

`services/ColorUtils.mc` converts a value to a percentage of a maximum bound and interpolates RGB
linearly within the matching gradient segment.

| Pollutant | Good ≤ | Moderate ≤ | Bad ≤ | Very bad ≤ | Above that |
| --- | --- | --- | --- | --- | --- |
| PM10 (µg/m³) | 20 | 50 | 100 | 180 | hazardous |
| PM2.5 (µg/m³) | 10 | 35 | 60 | 110 | hazardous |

Temperature maps −20…+40 °C onto a blue → green → red gradient.

## Error handling

`services/ErrorCodes.mc` maps HTTP status codes and Connect IQ communication codes to short
messages. For example, `-104` means the watch has no phone or Wi-Fi link. Codes not in the map
show `Oops! Somethings wrong! <code>`.
