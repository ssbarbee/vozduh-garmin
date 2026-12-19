import Toybox.Lang;

//! Details pages, in display order; also which pollutant's bounds airQualityLevel uses.
(:glance)
const DETAILS_PM10 = 0;
(:glance)
const DETAILS_PM25 = 1;

//! Parse an API reading into a Number. The API sends numbers as strings ("23", "-3") and missing
//! values as "N/A" or not at all; both of those give null.
(:glance)
function parseReading(value as String?) as Number? {
    if (value == null) {
        return null;
    }
    return value.toNumber();
}

//! The details pages that have a reading to show, in display order.
function availableDetailsIds(values as OverallValuesModel?) as Array<Number> {
    var ids = [] as Array<Number>;
    if (values == null) {
        return ids;
    }
    if (parseReading(values.pm10) != null) {
        ids.add(DETAILS_PM10);
    }
    if (parseReading(values.pm25) != null) {
        ids.add(DETAILS_PM25);
    }
    return ids;
}

//! Move `step` pages from `index` through `count` pages, wrapping around in both directions.
function wrapIndex(index as Number, step as Number, count as Number) as Number {
    if (count <= 0) {
        return 0;
    }
    return (((index + step) % count) + count) % count;
}

//! Air-quality level of a reading: 0 good, 1 moderate, 2 bad, 3 very bad, 4 hazardous, by the
//! PM10_*/PM25_* upper bounds (ColorUtils.mc). A reading on a bound belongs to the lower level.
(:glance)
function airQualityLevel(detailsId as Number, value as Number) as Number {
    var bounds =
        detailsId == DETAILS_PM10
            ? [
                  PM10_GOOD_AIR_QUALITY_UPPER_BOUND,
                  PM10_MODERATE_AIR_QUALITY_UPPER_BOUND,
                  PM10_BAD_AIR_QUALITY_UPPER_BOUND,
                  PM10_VERY_BAD_AIR_QUALITY_UPPER_BOUND,
              ]
            : [
                  PM25_GOOD_AIR_QUALITY_UPPER_BOUND,
                  PM25_MODERATE_AIR_QUALITY_UPPER_BOUND,
                  PM25_BAD_AIR_QUALITY_UPPER_BOUND,
                  PM25_VERY_BAD_AIR_QUALITY_UPPER_BOUND,
              ];
    var level = 0;
    while (level < bounds.size() && value > bounds[level]) {
        level++;
    }
    return level;
}

//! One word per level, for screens that can't show the level colors.
function levelWord(detailsId as Number, value as Number) as String {
    return levelName(airQualityLevel(detailsId, value));
}

//! The worse level of the two readings (either may be missing).
function worseLevel(pm10 as Number?, pm25 as Number?) as Number {
    var level10 = pm10 != null ? airQualityLevel(DETAILS_PM10, pm10) : 0;
    var level25 = pm25 != null ? airQualityLevel(DETAILS_PM25, pm25) : 0;
    return level10 > level25 ? level10 : level25;
}

//! The word for a level (airQualityLevel).
function levelName(level as Number) as String {
    return (["Good", "Moderate", "Bad", "Very bad", "Hazardous"] as Array<String>)[level];
}
