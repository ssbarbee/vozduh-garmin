# Connect IQ Store listing: eco.vozduh

Everything the Store's upload form asks for, ready to paste. The app type (widget) is fixed by
the first upload: it can't change later without a new listing.

## Basics

| Field | Value |
| --- | --- |
| Name | eco.vozduh (`AppName` in `pulse-eco/resources/strings/strings.xml`) |
| Type | Widget (from the `.iq`) |
| Version | 1.0.0 (the manifest has no version field; the Store keeps one per upload) |
| Price | Free |
| Languages | English |
| Cities | The 20 North Macedonian pulse.eco cities (other countries may come in a later version) |
| Devices | 119, from the `.iq` (`pulse-eco/manifest.xml`) |
| Icon | `store/icon-500.png` (500x500, sRGB), drawn by `scripts/make-icon.py` |
| Package | `pulse-eco/bin/pulseeco.iq` from `npm run package` |

## Description

> Air quality for your Macedonian city on your wrist: PM10, PM2.5 and temperature from pulse.eco's
> sensor network, one scroll from the watch face.
>
> - Big PM10 and PM2.5 numbers, colored by level, with the level spelled out (Good, Moderate,
>   Bad, Very bad, Hazardous), and the temperature.
> - A glance with both readings and when they're from.
> - Details for PM10 and PM2.5 with a short health note.
> - 20 cities across North Macedonia: Skopje, Bitola, Kumanovo, Ohrid, Tetovo, Shtip, Strumica,
>   Veles and more. Pick one in the menu.
> - Colors are chosen for high contrast on black and stay distinct with color blindness; the
>   level word means you never depend on color alone.
> - Works on 119 watches, including black-and-white Instincts.
>
> Needs the Garmin Connect app on a paired phone (or Wi-Fi) to fetch data. Readings are cached
> for 15 minutes; offline, the last readings stay on screen, marked "old".
>
> Data comes from pulse.eco, a crowdsourced network of sensors, as published: its accuracy isn't
> guaranteed, and some cities have no live readings at times. eco.vozduh is an independent app, not
> affiliated with pulse.eco. Health notes are for information only, not medical advice.
>
> Privacy: eco.vozduh collects no personal data and uses no location. It saves your chosen city and
> the last readings on the watch. To fetch readings it requests that city's averages from
> pulse.eco through your phone; pulse.eco sees that request like any web visit.
>
> Support and source code: https://github.com/ssbarbee/pulse-eco-garmin-widget/issues

Check the city list line against `allCities()` (`pulse-eco/source/services/Cities.mc`) before
pasting, if cities changed since.

## What's new (1.0.0)

> First Store release.

## Screenshots

Take them in the simulator (`CIQ_DEVICE=<device> npm run sim`) with a city that has readings,
such as Skopje: press Command-Shift-4, then Space, and click the simulator window. Suggested set:

1. fr955: the dashboard (on glance watches the simulator starts in the glance; click it to open
   the full app).
2. fr955: a details page (Start).
3. fr955: the glance.
4. venu3: the dashboard on an AMOLED screen.
5. instinct2: the dashboard in black and white.
6. Optional: the city picker (Menu, City).

## Upload steps

1. `npm run package`, which builds `pulse-eco/bin/pulseeco.iq` for every product.
2. Sign in at https://apps.garmin.com/developer/upload with your Garmin developer account and
   upload the `.iq`. After it validates, fill in the fields above, the icon and the screenshots.
3. Submit. The app stays hidden until Garmin approves it; you can preview and download it
   meanwhile.
4. After approval, link the Store page in the README.

Every later update must be signed with the same developer key (`~/.garmin/developer_key.der`).
Back it up before the first upload: without it, the listing can never be updated.
