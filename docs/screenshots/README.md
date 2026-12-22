# Screenshots

Baselines of the main screen states, taken in the Connect IQ simulator (SDK 9.3.1) on 2026-12-20 from
the build at the commit that added them (03-08, 11, 12, `fr255s/dashboard-hazardous` and
`venusq2` retaken for 1.1.0: title time, "Outdated data", exercise advice, Skopje areas; 01 for the Vozduh
name; 03 again for 1.1.4: the list is titled Macedonia; the Instincts and the Crossover on 2026-12-23 for 1.1.6). Compare against them after a UI change: retake the
state and put the two side by side. Each image is the watch screen only, at the device's own
resolution.

Readings, times and cities are whatever pulse.eco sent that morning; layout, fonts, colors and
wording are what these are for.

## fr955 (260 px round, touch; the author's watch)

| File | State |
| --- | --- |
| `00-glance.png` | Glance: city and time over both readings |
| `01-first-run.png` | First run, before a city is picked |
| `02-settings.png` | Settings menu (City / Done) on first run |
| `03-city-list.png` | City list: Skopje first, then its areas ("Skopje - Aerodrom"...), then A-Z |
| `04-dashboard.png` | Dashboard: the time in the title, both readings, level word, temperature; no footer on fresh data |
| `05-details-pm10.png` | PM10 details (tap or swipe up from the dashboard) |
| `06-details-pm25.png` | PM2.5 details (next page) |
| `07-offline-old-readings.png` | No phone, last readings shown: their time in the title, amber "Outdated data" footer |
| `08-offline-toast.png` | The same, with the "Offline" toast still up |
| `09-no-phone.png` | No phone and nothing cached: the error alone, no city |
| `10-no-readings.png` | A quiet city (Bogdanci): its name over "No readings right now" |
| `11-area-dashboard.png` | Skopje - Karposh: the average of its sensors, labeled "Karposh" |
| `12-area-glance.png` | The glance for Karposh |

## Other screens

| File | State |
| --- | --- |
| `fr255s/dashboard-hazardous.png` | 218 px round, buttons: three-digit readings, Hazardous |
| `fr255s/no-phone.png` | The error wraps "No phone / connection", hint for buttons |
| `venusq2/offline-old-readings.png` | 320x360 rectangle: outdated readings, no gauges |
| `venusq2/offline-toast.png` | The same with the toast (this simulator dismisses it on its own) |
| `instinct2/glance.png` | 1-bit, subscreen: both rows stop left of its ring, compact readings |
| `instinct2/dashboard.png` | The temperature inside the subscreen, the title beside its ring |
| `instinctcrossover/dashboard.png` | 1-bit with physical hands: the rows split above and below them |
| `instinct2s/glance.png` | The narrowest glance beside a subscreen |

## Taking them

The simulator can only be driven from the Claude desktop app (see `docs/simulator.md`): `app_zoom` on the screen's rectangle (`display.location` in the device's
`simulator.json`, 28 px lower for the window's title bar), scaled to the screen's resolution
with `sips`. File > Save Screen Capture saves the whole device, skin included, through a save
panel that background control can't use. States: the BLE menu for "No phone", a copy of the
app's storage for old or quiet-city readings (`scripts/sim-state.sh`), Glance Launch Mode for the
glance.
