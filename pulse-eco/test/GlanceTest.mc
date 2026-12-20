import Toybox.Lang;
import Toybox.Test;

// buildGlanceModel(onboarded, cityLabel, cachedData, cachedDate, now) is what the glance draws.

(:test)
function glance_beforeOnboardingAsksToPickACity(logger as Test.Logger) as Boolean {
    var model = buildGlanceModel(false, "skopje", null, null, 1797690797);
    Test.assertEqual("ECO.VOZDUH", model.title);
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
