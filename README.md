# Vozduh – air quality in Macedonia on Garmin watches

Vozduh is a Garmin Connect IQ widget that shows live air quality from
[pulse.eco](https://pulse.eco), a crowdsourcing platform for environmental data such as air
pollution, humidity, temperature and noise. It is an independent app, not affiliated with
pulse.eco.

**Get it on the [Connect IQ Store](https://apps.garmin.com/apps/4677986b-4b6e-4571-b9a8-07746c9b21a0)** (free, 119 watches).

<p>
  <img src="docs/screenshots/fr955/04-dashboard.png" width="200" alt="Dashboard: Skopje 12:23, PM10 38 and PM2.5 24 in yellow, Moderate, 10°C">
  <img src="docs/screenshots/fr955/05-details-pm10.png" width="200" alt="PM10 details: 38, Moderate air quality, most can exercise outside">
  <img src="docs/screenshots/fr955/00-glance.png" width="200" alt="Glance: SKOPJE 10:04, PM10 87, PM2.5 54">
</p>

## Features

- PM10, PM2.5 and temperature for the selected city as large numbers, the PM readings
  color-coded by level and the level spelled out ("Good" to "Hazardous"), with level gauges
  along the edge of round screens. The colors are chosen for contrast on black and for color
  blindness (`docs/architecture.md`).
- A glance with the city's PM10 and PM2.5 for the glance list on newer watches.
- Details screens for PM10 and PM2.5: the level and whether to exercise outside.
- The 20 Macedonian pulse.eco cities, Skopje first, then A-Z, and Skopje's areas
  ("Skopje - Karposh"), each averaged from up to four pulse.eco sensors in that municipality. A city whose sensors are
  quiet says so instead of showing readings. (pulse.eco also covers cities in 14 other
  countries; a later version may add them.)
- Data is cached per city for 15 minutes; **Refresh** in the menu fetches new data. The screen
  shows when the data was fetched.
- Offline or on a server error it keeps showing the last readings with their time in the title,
  marked "Outdated data" in amber once they are over 15 minutes old; with nothing saved yet it says what went wrong, and Start or a tap retries.

## Usage

1. Open the widget. On first launch, press **Start** or tap (or hold the Menu button; on watches
   without one, swipe in the menu) to open the settings. The start button is printed GPS or Enter
   on some watches; the screen names it.
2. Choose **City**, then a city, and go back to **Done**.
3. Press **Start** or tap (or scroll down, when opened from the glance list) for the PM10 / PM2.5
   details; up and down switch between them. After an error, Start or a tap retries.

The widget needs a phone connection (Bluetooth) or Wi-Fi to fetch data. It closes itself after
90 seconds without a touch or button press (scrolling inside a menu doesn't count).

## Supported devices

119 watches with Connect IQ API level 3.2.0 or later: Forerunner 55 to 970, fēnix 5 Plus to 9,
epix, enduro, Venu (all families, including Venu 4 and X1), vivoactive 3 Music to 6, Approach
S50/S70/S72, D2 Air and Mach, Descent Mk2/Mk3/G1/G2, MARQ, the Legacy Hero/Saga editions and every Instinct
from the Instinct 2 on. On the
black-and-white Instincts and Descent G1 the level word stands alone, without color, and the
layout keeps clear of the subscreen. The full list is in
[`pulse-eco/manifest.xml`](pulse-eco/manifest.xml).

## Privacy

Vozduh collects no personal data and uses no location. It saves the chosen city and the last
readings on the watch. To fetch readings it requests `https://<city>.pulse.eco/rest/overall`
(for a Skopje area, `/rest/dataRaw` for each of its sensors) through the phone's Garmin Connect
app or over Wi-Fi; pulse.eco sees that request like any web visit. There
are no accounts, analytics or ads.

## Support

Report problems and ideas in [GitHub issues](https://github.com/ssbarbee/vozduh-garmin/issues).
Readings come from pulse.eco's crowdsourced sensors as published; their accuracy isn't
guaranteed. Health notes are for information only, not medical advice.

## Development

Quick start, after installing the Connect IQ SDK and creating a developer key (see
[docs/development.md](docs/development.md)):

```sh
npm ci                 # Prettier and its Monkey C plugin
npm run sim            # build and run in the simulator (CIQ_DEVICE=venu3 npm run sim for another watch)
npm test               # unit tests; npm run test:devices runs them on every screen size
```

- [docs/development.md](docs/development.md): prerequisites, build, simulator, sideloading,
  formatting, type checking, unit tests
- [docs/architecture.md](docs/architecture.md): how the app is put together
- [docs/known-issues.md](docs/known-issues.md): known bugs and gaps
- [store/listing.md](store/listing.md): the Connect IQ Store listing and upload steps

Format code with `npm ci && npm run prettier:fix`. Commits follow conventional commits
(`feat:`, `fix:`, `docs:`, …).

## License

MIT, see [LICENSE](LICENSE).

## Acknowledgments

- The pulse.eco team for the REST API and environmental data.
- Garmin Connect IQ for the widget platform.
