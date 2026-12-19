# Garmin Widget for Pulse.eco – Pollution Level

A Garmin Connect IQ widget that shows live air quality from [pulse.eco](https://pulse.eco), a
crowdsourcing platform for environmental data such as air pollution, humidity, temperature and noise.

## Features

- PM10, PM2.5 and temperature for the selected city, color-coded from good (green) to hazardous
  (dark red).
- Details screens for PM10 and PM2.5 with a short health message.
- City selection: Skopje, Strumica.
- Responses are cached per city, and the screen shows when the data was last updated.
- Clear messages when the watch has no connection or the server returns an error.

## Usage

1. Open the widget. On first launch it asks you to **hold the Menu button**.
2. Choose **City**, pick a city, and go back to **Done**.
3. Scroll down from the main screen to open the PM10 / PM2.5 details.

The widget needs a phone connection (Bluetooth) or Wi-Fi to fetch data.

## Supported devices

Forerunner 55, 245/245M, 255 family, 265/265S, 645M, 745, 945/945 LTE, 955, 965, and the Venu, Venu 2,
Venu 3, Venu Sq and Venu D families. The full list is in [`pulse-eco/manifest.xml`](pulse-eco/manifest.xml).
Requires Connect IQ API level 3.2.0 or later.

## Development

Quick start, after installing the Connect IQ SDK and creating a developer key (see
[docs/development.md](docs/development.md)):

```sh
monkeyc -f pulse-eco/monkey.jungle -d fr255 -o pulse-eco/bin/pulseeco.prg -y ~/.garmin/developer_key.der -w
connectiq &
monkeydo pulse-eco/bin/pulseeco.prg fr255
```

- [docs/development.md](docs/development.md): prerequisites, build, simulator, sideloading,
  formatting, type checking, unit tests
- [docs/architecture.md](docs/architecture.md): how the app is put together
- [docs/known-issues.md](docs/known-issues.md): known bugs and gaps

Format code with `npm ci && npm run prettier:fix`. Commits follow conventional commits
(`feat:`, `fix:`, `docs:`, …).

## License

MIT, see [LICENSE](LICENSE).

## Acknowledgments

- The pulse.eco team for the REST API and environmental data.
- Garmin Connect IQ for the widget platform.
