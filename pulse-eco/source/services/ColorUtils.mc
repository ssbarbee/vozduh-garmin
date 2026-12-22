import Toybox.Lang;

// Level bounds in µg/m3: a reading on a bound belongs to the lower level (airQualityLevel).
// The same bounds drive the colors, the level words and the details messages.

// pm10
(:glance)
var PM10_GOOD_AIR_QUALITY_UPPER_BOUND as Number = 20;
(:glance)
var PM10_MODERATE_AIR_QUALITY_UPPER_BOUND as Number = 50;
(:glance)
var PM10_BAD_AIR_QUALITY_UPPER_BOUND as Number = 100;
(:glance)
var PM10_VERY_BAD_AIR_QUALITY_UPPER_BOUND as Number = 180;
(:glance)
var PM10_MAX_UPPER_BOUND as Number = PM10_VERY_BAD_AIR_QUALITY_UPPER_BOUND;

// pm25
(:glance)
var PM25_GOOD_AIR_QUALITY_UPPER_BOUND as Number = 10;
(:glance)
var PM25_MODERATE_AIR_QUALITY_UPPER_BOUND as Number = 35;
(:glance)
var PM25_BAD_AIR_QUALITY_UPPER_BOUND as Number = 60;
(:glance)
var PM25_VERY_BAD_AIR_QUALITY_UPPER_BOUND as Number = 110;
(:glance)
var PM25_MAX_UPPER_BOUND as Number = PM25_VERY_BAD_AIR_QUALITY_UPPER_BOUND;

//! The color of an air-quality level (airQualityLevel): Good, Moderate, Bad, Very bad, Hazardous.
//! One fixed color per level, as AQI scales do: mint, light yellow, orange, light red, magenta.
//! - Each is a color Garmin's 64-color MIP screens show exactly (every channel 00, 55, AA or FF),
//!   so what the fr955 draws is what was chosen.
//! - Each has at least 6.7:1 contrast on black (WCAG AA asks 4.5:1 for small text).
//! - Neighbors stay apart under protan, deutan and tritan simulation (CIEDE2000 >= 12.5). Mint,
//!   not pure green, keeps Good apart from Moderate for red-green color blindness, and magenta
//!   keeps Hazardous bright where AQI maroon or dark red read badly on black.
//! scripts/color-audit.py computes all of this; docs/architecture.md has the numbers. Color never
//! carries the level alone: the dashboard and details pages also say it in words.
(:glance, :colors64)
function levelColor(level as Number) as Number {
    return ([0x00ffaa, 0xffff55, 0xffaa00, 0xff5555, 0xff55ff] as Array<Number>)[level];
}

//! The fr55's screen has 8 colors, where light yellow and orange are the same yellow. Cyan, yellow,
//! red, magenta, white: at least 5.2:1 on black, and neighbors stay apart for color blindness
//! (CIEDE2000 >= 26).
(:glance, :colors8)
function levelColor(level as Number) as Number {
    return ([0x00ffff, 0xffff00, 0xff0000, 0xff00ff, 0xffffff] as Array<Number>)[level];
}

(:glance)
function getPollutionPM10ColorValue(value as Number) as Number {
    return levelColor(airQualityLevel(DETAILS_PM10, value));
}

(:glance)
function getPollutionPM25ColorValue(value as Number) as Number {
    return levelColor(airQualityLevel(DETAILS_PM25, value));
}
