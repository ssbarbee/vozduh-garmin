import Toybox.Lang;

//! Details pages, in display order.
const DETAILS_PM10 = 0;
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
