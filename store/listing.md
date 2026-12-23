# Connect IQ Store listing: Vozduh

Everything the Store's upload form asks for, ready to paste. The app type (widget) is fixed by
the first upload: it can't change later without a new listing.

## Basics

| Field | Value |
| --- | --- |
| Name | Vozduh (`AppName` in `pulse-eco/resources/strings/strings.xml`), the name on the watch |
| Store title | Vozduh: Air Quality Macedonia (Step 2's Title, max 50; words people search for) |
| Type | Widget (from the `.iq`) |
| Version | 1.1.6 (the manifest has no version field; the Store keeps one per upload, and Step 1 alone uses a number up) |
| Price | Free |
| Languages | English |
| Cities | The 20 Macedonian pulse.eco cities and 8 Skopje areas (other countries may come in a later version) |
| Devices | 119, from the `.iq` (`pulse-eco/manifest.xml`) |
| Icon | `store/icon-500.png` (500x500, sRGB), drawn by `scripts/make-icon.py` |
| Package | `pulse-eco/bin/vozduh.iq` from `npm run package` |

## Description

> Air quality for your Macedonian city on your wrist: PM10, PM2.5 and temperature from pulse.eco's
> sensor network, one scroll from the watch face.
>
> - Big PM10 and PM2.5 numbers, colored by level, with the level spelled out (Good, Moderate,
>   Bad, Very bad, Hazardous), and the temperature.
> - A glance with both readings and when they're from.
> - Details for PM10 and PM2.5: the level and whether to exercise outside.
> - 20 cities across Macedonia: Skopje, Bitola, Kumanovo, Ohrid, Tetovo, Shtip, Strumica,
>   Veles and more. Pick one in the menu, or a part of Skopje (Karposh, Centar, Aerodrom and
>   more) for the sensors nearest you.
> - Colors are chosen for high contrast on black and stay distinct with color blindness; the
>   level word means you never depend on color alone.
> - Works on 119 watches, including black-and-white Instincts.
>
> Needs the Garmin Connect app on a paired phone (or Wi-Fi) to fetch data. Readings are cached
> for 15 minutes; offline, the last readings stay on screen with their time, marked "Outdated data"
> once they are older than that.
>
> Data comes from pulse.eco, a crowdsourced network of sensors, as published: its accuracy isn't
> guaranteed, and some cities have no live readings at times. Vozduh is an independent app, not
> affiliated with pulse.eco. Health notes are for information only, not medical advice.
>
> Privacy: Vozduh collects no personal data and uses no location. It saves your chosen city and
> the last readings on the watch. To fetch readings it requests that city's averages (for a part
> of Skopje, its sensors' latest readings) from pulse.eco through your phone or Wi-Fi; pulse.eco sees that
> request like any web visit.
>
> Support and source code: https://github.com/ssbarbee/vozduh-garmin/issues

Check the city list line against `allCities()` (`pulse-eco/source/services/Cities.mc`) before
pasting, if cities changed since.

## What's new

1.1.6 (submitted 2026-12-23; layout spread over several draws, which the watchdog killed in the simulator on the
Instinct 2 and Instinct Crossover):

> Fixes a crash on Instinct 2 and Instinct Crossover watches, and text hidden by the ring of the
> small round window. Clearer level colors on the Forerunner 55. The menu now opens with a swipe on
> watches without a menu button. Hints name the button printed on your watch, and a failed refresh
> says so on more watches. Skopje area sensors updated.

1.1.5 (public since 2026-12-22; no toast on the 1-bit watches' first-run menu, which the Instinct Crossover crashes drawing;
Skopje area sensors regenerated):

> Fix for black-and-white Instincts when the first-run menu is left without a city. Skopje area
> sensors updated.

1.1.4 (submitted 2026-12-22; the city list and the text say Macedonia, not North Macedonia):

> Copy fixes.

1.1.3 (submitted 2026-12-21, replacing 1.1.2 while it was in review; approved, the Store's initial release, dated 2026-12-21):

> The app closes itself after 90 seconds without a touch or button press.

1.1.2 (1.0.0 was never approved; 1.1.0 and 1.1.1 went up as eco.vozduh and vozduh.eco, replaced before review):

> Skopje areas: pick Karposh, Centar, Aerodrom and more for the sensors
> nearest you. The time now sits next to the city, the details say whether to exercise outside,
> and old readings are marked "Outdated data".

1.0.0:

> First Store release.

## Screenshots

The Store takes up to 5, each under 150 KB. 1.0.0 and 1.1.x (retaken) use, from
`docs/screenshots` (its README says how to retake them): `fr955/04-dashboard`,
`fr955/05-details-pm10`, `fr955/00-glance`, `fr955/03-city-list` and
`fr255s/dashboard-hazardous`.

## Upload steps

1. `npm run package`, which builds `pulse-eco/bin/vozduh.iq` for every product.
2. Sign in at https://apps.garmin.com/developer/upload with your Garmin developer account and
   upload the `.iq`. After it validates, fill in the fields above, the icon and the screenshots.
3. Submit. The app stays hidden until Garmin approves it; you can preview and download it
   meanwhile.

1.0.0 was submitted on 2026-12-20: https://apps.garmin.com/apps/4677986b-4b6e-4571-b9a8-07746c9b21a0 (category Weather,
contact email and review notifications set, App Migration on: the Store adds newly released
compatible watches by itself). The README and the repo's website link to it. Later versions:
**Upload New Version** on that page, then the version number and "What's new".

How the Store behaves (seen on this listing, 2026-12):

- Step 1, the upload, uses a version number up, even when Step 2 is never finished.
- Review takes up to 3 days (a day for 1.1.3). Before the first approval, the page shows only to
  the signed-in developer; a signed-out browser seeing it means the app is approved.
- On an approved app, Step 2's text, "What's new" and screenshots go live at once, under the
  current version number, while the new binary waits for review.
- The page's version line can lag behind a new upload; "Latest app version" on the Upload New
  Version form is right.
- A review can't be cancelled: a new upload replaces the one in review. The page offers Upload
  New Version, Edit Details, Remove and Download, and **Remove deletes the listing**.

Every later update must be signed with the same developer key (`~/.garmin/developer_key.der`).
Keep a backup of it: without it, the listing can never be updated.
