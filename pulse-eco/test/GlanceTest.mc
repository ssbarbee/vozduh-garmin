import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

// buildGlanceModel(onboarded, cityLabel, cachedData, cachedDate, now) is what the glance draws.

(:test)
function glance_beforeOnboardingAsksToPickACity(logger as Test.Logger) as Boolean {
    var model = buildGlanceModel(false, "skopje", null, null, 1797690797);
    Test.assertEqual("VOZDUH", model.title);
    Test.assertEqual("Open to pick a city", model.message);
    return true;
}

(:test)
function glance_withoutCacheSaysNoDataYet(logger as Test.Logger) as Boolean {
    var model = buildGlanceModel(true, "Star Dojran", null, null, 1797690797);
    Test.assertEqual("STAR DOJRAN", model.title);
    Test.assertEqual("No data yet", model.message);
    return true;
}

(:test)
function glance_showsCachedReadings(logger as Test.Logger) as Boolean {
    var data = { "cityName" => "skopje", "values" => { "pm10" => "71", "pm25" => "44" } };
    var model = buildGlanceModel(true, "Skopje", data, 1797690797, 1797690797 + 600);
    Test.assertEqual("SKOPJE", model.title);
    Test.assert(model.message == null);
    Test.assertEqual(71, model.pm10);
    Test.assertEqual(44, model.pm25);
    Test.assert(model.time != null && model.time.length() == 5);
    return true;
}

(:test)
function glance_olderDataShowsItsDay(logger as Test.Logger) as Boolean {
    var data = { "cityName" => "skopje", "values" => { "pm10" => "71" } };
    var model = buildGlanceModel(true, "Skopje", data, 1797690797, 1797690797 + 3 * 86400);
    var time = model.time;
    Test.assert(time != null);
    if (time != null) {
        // "17 Dec", not a bare "16:29" that reads as today.
        Test.assert(time.find(":") == null);
        Test.assert(time.find(" ") != null);
    }
    Test.assertEqual("28 Sep", dayOrTime("28 Sep 23:59"));
    Test.assertEqual("23:59", dayOrTime("23:59"));
    return true;
}

(:test)
function glance_withoutReadingsSaysSo(logger as Test.Logger) as Boolean {
    var data = { "cityName" => "gostivar", "values" => { "pm10" => "N/A" } };
    var model = buildGlanceModel(true, "Gostivar", data, 1797690797, 1797690797);
    Test.assertEqual("No data right now", model.message);
    Test.assert(model.pm10 == null && model.pm25 == null);
    return true;
}

(:test)
function glance_responseWithoutAValuesObjectHasNoData(logger as Test.Logger) as Boolean {
    // Saved like any response, so a crash here would come back on every glance.
    var text = { "cityName" => "skopje", "values" => "N/A" };
    var model = buildGlanceModel(true, "Skopje", text, 1797690797, 1797690797);
    Test.assertEqual("No data right now", model.message);
    var list = { "cityName" => "skopje", "values" => [] as Array<String> };
    model = buildGlanceModel(true, "Skopje", list, 1797690797, 1797690797);
    Test.assertEqual("No data right now", model.message);
    return true;
}

(:test)
function glance_fetchesAtMostOncePerCachePeriod(logger as Test.Logger) as Boolean {
    var now = 100000;
    var stale = now - OVERALL_CACHE_SECONDS;
    Test.assert(!shouldGlanceFetch(false, null, null, now));
    Test.assert(shouldGlanceFetch(true, null, null, now));
    Test.assert(shouldGlanceFetch(true, stale, null, now));
    Test.assert(!shouldGlanceFetch(true, now - 60, null, now));
    // Watches that refresh glances in the background stop the glance before the response
    // arrives: don't retry on every refresh.
    Test.assert(!shouldGlanceFetch(true, stale, now - 60, now));
    Test.assert(shouldGlanceFetch(true, stale, stale, now));
    return true;
}

//! The widest glance content: the longest city, a day label, three-digit readings.
function worstCaseGlance() as GlanceModel {
    var model = new GlanceModel();
    model.title = "STAR DOJRAN";
    model.time = "17 Dec";
    model.pm10 = 888;
    model.pm25 = 888;
    return model;
}

(:test)
function glance_fitKeepsEverythingWhenThereIsRoom(logger as Test.Logger) as Boolean {
    var fit = fitGlance(testScreenDc(), worstCaseGlance(), 10000, 10000);
    Test.assertEqual("STAR DOJRAN  17 Dec", fit.title);
    Test.assertEqual("  ", fit.gap);
    Test.assert(fit.font == Graphics.FONT_GLANCE);
    return true;
}

(:test)
function glance_fitShortensTheCityAndKeepsTheTime(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var width = dc.getTextWidthInPixels("STAR. 17 Dec", Graphics.FONT_GLANCE);
    var fit = fitGlance(dc, worstCaseGlance(), 10000, width);
    Test.assertEqual("STAR. 17 Dec", fit.title);
    // The readings row has its own, wider limit.
    Test.assertEqual("  ", fit.gap);
    // No time: only the name is cut.
    var model = worstCaseGlance();
    model.time = null;
    width = dc.getTextWidthInPixels("STAR.", Graphics.FONT_GLANCE);
    Test.assertEqual("STAR.", fitGlance(dc, model, 10000, width).title);
    return true;
}

(:test)
function glance_fitShrinksTheReadingsToTheWidth(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var model = worstCaseGlance();
    var width = dc.getTextWidthInPixels("PM10 888 PM2.5 888", Graphics.FONT_XTINY);
    var fit = fitGlance(dc, model, width, 10000);
    Test.assertEqual(" ", fit.gap);
    Test.assert(
        dc.getTextWidthInPixels(glanceSecondLine(model, fit.gap, fit.compact), fit.font) <= width
    );
    // A message line shrinks the same way.
    model.message = "Open to pick a city";
    width = dc.getTextWidthInPixels(model.message, Graphics.FONT_XTINY);
    fit = fitGlance(dc, model, width, 10000);
    Test.assert(dc.getTextWidthInPixels(model.message, fit.font) <= width);
    return true;
}

(:test)
function glance_secondLineSkipsAMissingReading(logger as Test.Logger) as Boolean {
    var model = worstCaseGlance();
    model.pm10 = null;
    Test.assertEqual("PM2.5 888", glanceSecondLine(model, "  ", false));
    model.pm10 = 12;
    model.pm25 = null;
    Test.assertEqual("PM10 12", glanceSecondLine(model, "  ", false));
    return true;
}

(:test)
function glance_clearWidthStopsLeftOfTheSubscreen(logger as Test.Logger) as Boolean {
    Test.assertEqual(164, glanceClearWidth(null, 164, 176));
    // Instinct 2: a 62 px window from x 113 on a 176 px screen, its ring from x 100; the glance,
    // 164 px wide, starts at x 6 (3 px of margin for that guess).
    Test.assertEqual(91, glanceClearWidth([113, 62], 164, 176));
    // Instinct 2S: 54 px from 108 on 163 px, ring from 97; glance 144 px from x 9.
    Test.assertEqual(85, glanceClearWidth([108, 54], 144, 163));
    Test.assertEqual(164, glanceClearWidth([500, 62], 164, 176));
    return true;
}

(:test)
function glance_fitFallsBackToTheCompactLine(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var model = worstCaseGlance();
    var width = dc.getTextWidthInPixels("PM 888/888", Graphics.FONT_XTINY);
    var fit = fitGlance(dc, model, width, 10000);
    Test.assert(fit.compact);
    Test.assertEqual("PM 888/888", glanceSecondLine(model, fit.gap, fit.compact));
    Test.assert(
        dc.getTextWidthInPixels(glanceSecondLine(model, fit.gap, fit.compact), fit.font) <= width
    );
    // One reading has no compact form: it is short already.
    model.pm25 = null;
    Test.assertEqual("PM10 888", glanceSecondLine(model, "", true));
    // Messages have a short one.
    model = buildGlanceModel(false, "", null, null, 0);
    Test.assertEqual("Pick a city", glanceSecondLine(model, "", true));
    model = buildGlanceModel(true, "Bogdanci", { "values" => {} }, 0, 0);
    Test.assertEqual("No data now", glanceSecondLine(model, "", true));
    return true;
}
