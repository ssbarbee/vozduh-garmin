import Toybox.Lang;
import Toybox.Test;

// Colors are 0xRRGGBB numbers. Gradient ends: dark green 0x006400, dark red 0x8b0000,
// dark blue 0x00008b (see services/ColorUtils.mc).

(:test)
function colorUtils_pm10AtZeroIsDarkGreen(logger as Test.Logger) as Boolean {
    Test.assertEqual(0x006400, getPollutionPM10ColorValue(0));
    return true;
}

(:test)
function colorUtils_pm10BelowZeroIsClamped(logger as Test.Logger) as Boolean {
    Test.assertEqual(0x006400, getPollutionPM10ColorValue(-5));
    return true;
}

(:test)
function colorUtils_pm10AtMaxIsDarkRed(logger as Test.Logger) as Boolean {
    Test.assertEqual(0x8b0000, getPollutionPM10ColorValue(PM10_MAX_UPPER_BOUND));
    return true;
}

(:test)
function colorUtils_pm10AboveMaxIsClamped(logger as Test.Logger) as Boolean {
    Test.assertEqual(0x8b0000, getPollutionPM10ColorValue(1000));
    return true;
}

(:test)
function colorUtils_temperatureEndsOfRange(logger as Test.Logger) as Boolean {
    Test.assertEqual(0x00008b, getTemperatureColorValue(-20));
    Test.assertEqual(0x8b0000, getTemperatureColorValue(40));
    return true;
}
