import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

// Level colors (services/ColorUtils.mc): one fixed 0xRRGGBB color per level, chosen for contrast
// on black and for color blindness (scripts/color-audit.py).

//! The channel step of the screen's palette: 00, 55, AA, FF on 64-color screens; the fr55 has only
//! 00 and FF.
(:test, :colors64)
const PALETTE_STEP = 0x55;
(:test, :colors8)
const PALETTE_STEP = 0xff;

(:test)
function colorUtils_eachLevelHasItsColor(logger as Test.Logger) as Boolean {
    Test.assertEqual(levelColor(0), getPollutionPM10ColorValue(0));
    Test.assertEqual(levelColor(0), getPollutionPM10ColorValue(PM10_GOOD_AIR_QUALITY_UPPER_BOUND));
    Test.assertEqual(
        levelColor(1),
        getPollutionPM10ColorValue(PM10_GOOD_AIR_QUALITY_UPPER_BOUND + 1)
    );
    Test.assertEqual(levelColor(2), getPollutionPM10ColorValue(PM10_BAD_AIR_QUALITY_UPPER_BOUND));
    Test.assertEqual(
        levelColor(3),
        getPollutionPM10ColorValue(PM10_VERY_BAD_AIR_QUALITY_UPPER_BOUND)
    );
    Test.assertEqual(levelColor(4), getPollutionPM10ColorValue(1000));
    Test.assertEqual(levelColor(0), getPollutionPM25ColorValue(-5));
    Test.assertEqual(
        levelColor(1),
        getPollutionPM25ColorValue(PM25_MODERATE_AIR_QUALITY_UPPER_BOUND)
    );
    Test.assertEqual(
        levelColor(4),
        getPollutionPM25ColorValue(PM25_VERY_BAD_AIR_QUALITY_UPPER_BOUND + 1)
    );
    for (var level = 1; level < 5; level++) {
        Test.assert(levelColor(level) != levelColor(level - 1));
    }
    return true;
}

//! WCAG relative luminance of one 0..255 channel.
function linearChannel(c as Number) as Float {
    var v = c / 255.0;
    return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4).toFloat();
}

//! WCAG contrast of color against black.
function contrastOnBlack(color as Number) as Float {
    var l =
        0.2126 * linearChannel((color >> 16) & 0xff) +
        0.7152 * linearChannel((color >> 8) & 0xff) +
        0.0722 * linearChannel(color & 0xff);
    return (l + 0.05) / 0.05;
}

(:test)
function colorUtils_levelColorsReadOnBlackAndOnMip(logger as Test.Logger) as Boolean {
    for (var level = 0; level < 5; level++) {
        var color = levelColor(level);
        // A color made of the palette's channel values shows exactly as chosen; another would be
        // rounded, maybe to its neighbor's.
        for (var shift = 0; shift <= 16; shift += 8) {
            var channel = (color >> shift) & 0xff;
            Test.assertMessage(
                channel % PALETTE_STEP == 0,
                "not a palette color: " + color.format("%06X")
            );
        }
        var contrast = contrastOnBlack(color);
        logger.debug(
            levelName(level) + " #" + color.format("%06X") + " " + contrast.format("%.1f") + ":1"
        );
        // WCAG AA asks 4.5:1 for small text; the level word is small.
        Test.assertMessage(
            contrast >= (PALETTE_STEP == 0x55 ? 6.5 : 4.5),
            levelName(level) + " contrast " + contrast.format("%.1f")
        );
    }
    // The other text colors on black: labels and footer, hints, old-data time.
    Test.assert(contrastOnBlack(Graphics.COLOR_LT_GRAY) >= 4.5);
    Test.assert(contrastOnBlack(HINT_COLOR) >= 4.5);
    Test.assert(contrastOnBlack(STALE_COLOR) >= 4.5);
    Test.assert(contrastOnBlack(BRAND_COLOR) >= 4.5);
    return true;
}
