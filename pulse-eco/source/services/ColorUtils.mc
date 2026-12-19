import Toybox.Lang;
import Toybox.Math;

(:glance)
function convertToPercentage(value as Number, maxValue as Number) as Number {
    return ((value * 100) / maxValue).toNumber();
}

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
(:glance)
function getPollutionPM10ColorValue(value as Number) as Number {
    // Define color 'constants'
    var DARK_GREEN = [0x00, 0x64, 0x00];
    var GREEN = [0x00, 0x80, 0x00];
    var ORANGE = [0xff, 0xa5, 0x00];
    var RED = [0xff, 0x00, 0x00];
    var DARK_RED = [0x8b, 0x00, 0x00];

    // Define gradient segments
    var SEGMENTS = [
        {
            :start => 0,
            :end => convertToPercentage(PM10_GOOD_AIR_QUALITY_UPPER_BOUND, PM10_MAX_UPPER_BOUND),
            :startColor => DARK_GREEN,
            :endColor => GREEN,
        },
        {
            :start => convertToPercentage(PM10_GOOD_AIR_QUALITY_UPPER_BOUND, PM10_MAX_UPPER_BOUND),
            :end => convertToPercentage(
                PM10_MODERATE_AIR_QUALITY_UPPER_BOUND,
                PM10_MAX_UPPER_BOUND
            ),
            :startColor => GREEN,
            :endColor => ORANGE,
        },
        {
            :start => convertToPercentage(
                PM10_MODERATE_AIR_QUALITY_UPPER_BOUND,
                PM10_MAX_UPPER_BOUND
            ),
            :end => convertToPercentage(PM10_BAD_AIR_QUALITY_UPPER_BOUND, PM10_MAX_UPPER_BOUND),
            :startColor => ORANGE,
            :endColor => RED,
        },
        {
            :start => convertToPercentage(PM10_BAD_AIR_QUALITY_UPPER_BOUND, PM10_MAX_UPPER_BOUND),
            :end => convertToPercentage(
                PM10_VERY_BAD_AIR_QUALITY_UPPER_BOUND,
                PM10_MAX_UPPER_BOUND
            ),
            :startColor => RED,
            :endColor => DARK_RED,
        },
    ];

    return getColorValue(SEGMENTS, 0, PM10_MAX_UPPER_BOUND, value);
}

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
(:glance)
function getPollutionPM25ColorValue(value as Number) as Number {
    // Define color 'constants'
    var DARK_GREEN = [0x00, 0x64, 0x00];
    var GREEN = [0x00, 0x80, 0x00];
    var ORANGE = [0xff, 0xa5, 0x00];
    var RED = [0xff, 0x00, 0x00];
    var DARK_RED = [0x8b, 0x00, 0x00];

    // Define gradient segments
    var SEGMENTS = [
        {
            :start => 0,
            :end => convertToPercentage(PM25_GOOD_AIR_QUALITY_UPPER_BOUND, PM25_MAX_UPPER_BOUND),
            :startColor => DARK_GREEN,
            :endColor => GREEN,
        },
        {
            :start => convertToPercentage(PM25_GOOD_AIR_QUALITY_UPPER_BOUND, PM25_MAX_UPPER_BOUND),
            :end => convertToPercentage(
                PM25_MODERATE_AIR_QUALITY_UPPER_BOUND,
                PM25_MAX_UPPER_BOUND
            ),
            :startColor => GREEN,
            :endColor => ORANGE,
        },
        {
            :start => convertToPercentage(
                PM25_MODERATE_AIR_QUALITY_UPPER_BOUND,
                PM25_MAX_UPPER_BOUND
            ),
            :end => convertToPercentage(PM25_BAD_AIR_QUALITY_UPPER_BOUND, PM25_MAX_UPPER_BOUND),
            :startColor => ORANGE,
            :endColor => RED,
        },
        {
            :start => convertToPercentage(PM25_BAD_AIR_QUALITY_UPPER_BOUND, PM25_MAX_UPPER_BOUND),
            :end => convertToPercentage(
                PM25_VERY_BAD_AIR_QUALITY_UPPER_BOUND,
                PM25_MAX_UPPER_BOUND
            ),
            :startColor => RED,
            :endColor => DARK_RED,
        },
    ];

    return getColorValue(SEGMENTS, 0, PM25_MAX_UPPER_BOUND, value);
}

function getTemperatureColorValue(value as Number) as Number {
    // Define new color 'constants'
    var DARK_BLUE = [0x00, 0x00, 0x8b];
    var BLUE = [0x00, 0x00, 0xff];
    var DARK_GREEN = [0x00, 0x64, 0x00];
    var GREEN = [0x00, 0x80, 0x00];
    var ORANGE = [0xff, 0xa5, 0x00];
    var RED = [0xff, 0x00, 0x00];
    var DARK_RED = [0x8b, 0x00, 0x00];

    // Update gradient segments
    var SEGMENTS = [
        { :start => 0, :end => 38, :startColor => DARK_BLUE, :endColor => BLUE },
        { :start => 38, :end => 52, :startColor => BLUE, :endColor => DARK_GREEN },
        { :start => 52, :end => 65, :startColor => DARK_GREEN, :endColor => GREEN },
        { :start => 65, :end => 77, :startColor => GREEN, :endColor => ORANGE },
        { :start => 77, :end => 88, :startColor => ORANGE, :endColor => RED },
        { :start => 88, :end => 100, :startColor => RED, :endColor => DARK_RED },
    ];
    // range is -20, 40... doing some offsetting to adjust
    // basically -20 => 0
    // basically +40 => 60
    return getColorValue(SEGMENTS, 0, 60, value + 20);
}

(:glance)
function getColorValue(
    segments as
        Array<
            {
                :start as Number,
                :end as Number,
                :startColor as Array<Number>,
                :endColor as Array<Number>,
            }
        >,
    minValue as Number,
    maxValue as Number,
    value as Number
) as Number {
    var percent =
        ((value > maxValue ? maxValue : value < minValue ? minValue : value) / maxValue.toFloat()) *
        100;
    var r = 0,
        g = 0,
        b = 0;

    for (var i = 0; i < segments.size(); i++) {
        var segment = segments[i];
        var end = segment.get(:end) as Number;
        var start = segment.get(:start) as Number;
        var startColor = segment.get(:startColor) as Array<Number>;
        var endColor = segment.get(:endColor) as Array<Number>;
        if (percent <= end) {
            var factor = (percent - start) / (end - start);
            r = interpolate(startColor[0], endColor[0], factor);
            g = interpolate(startColor[1], endColor[1], factor);
            b = interpolate(startColor[2], endColor[2], factor);

            // Ensure r, g, b are integers
            r = r.toNumber();
            g = g.toNumber();
            b = b.toNumber();
            break;
        }
    }
    // Combine RGB into hex
    return (r << 16) + (g << 8) + b;
}

(:glance)
function interpolate(startValue as Number, endValue as Number, factor as Float) as Numeric {
    return startValue + Math.round((endValue - startValue) * factor);
}
