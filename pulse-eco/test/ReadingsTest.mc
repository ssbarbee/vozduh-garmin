import Toybox.Lang;
import Toybox.Test;

(:test)
function readings_parsesNumbersAndMissingValues(logger as Test.Logger) as Boolean {
    Test.assertEqual(23, parseReading("23"));
    Test.assertEqual(-3, parseReading("-3"));
    Test.assert(parseReading("N/A") == null);
    Test.assert(parseReading(null) == null);
    return true;
}

(:test)
function readings_pagesLoopThroughTheMainScreen(logger as Test.Logger) as Boolean {
    // Next: main -> PM10 -> PM2.5 -> main.
    Test.assertEqual(0, pageAfter(MAIN_PAGE, 1, 2));
    Test.assertEqual(1, pageAfter(0, 1, 2));
    Test.assertEqual(MAIN_PAGE, pageAfter(1, 1, 2));
    // Previous: main -> PM2.5 -> PM10 -> main.
    Test.assertEqual(1, pageAfter(MAIN_PAGE, -1, 2));
    Test.assertEqual(0, pageAfter(1, -1, 2));
    Test.assertEqual(MAIN_PAGE, pageAfter(0, -1, 2));
    // One pollutant: main <-> its page. None: stay on main.
    Test.assertEqual(0, pageAfter(MAIN_PAGE, -1, 1));
    Test.assertEqual(MAIN_PAGE, pageAfter(0, 1, 1));
    Test.assertEqual(MAIN_PAGE, pageAfter(MAIN_PAGE, 1, 0));
    return true;
}

(:test)
function readings_detailsPagesOnlyForReportedPollutants(logger as Test.Logger) as Boolean {
    var both = availableDetailsIds(new OverallValuesModel("", "", "46", "76", "7", "", "", ""));
    Test.assertEqual(2, both.size());
    Test.assertEqual(DETAILS_PM10, both[0]);
    Test.assertEqual(DETAILS_PM25, both[1]);

    var pm25Only = availableDetailsIds(
        new OverallValuesModel("", "", "46", "N/A", "7", "", "", "")
    );
    Test.assertEqual(1, pm25Only.size());
    Test.assertEqual(DETAILS_PM25, pm25Only[0]);

    Test.assertEqual(0, availableDetailsIds(null).size());
    return true;
}

(:test)
function readings_levelsFollowTheBounds(logger as Test.Logger) as Boolean {
    var pm10 = [0, 20, 21, 50, 51, 100, 101, 180, 181, 900];
    var pm10Levels = [0, 0, 1, 1, 2, 2, 3, 3, 4, 4];
    for (var i = 0; i < pm10.size(); i++) {
        Test.assertEqual(pm10Levels[i], airQualityLevel(DETAILS_PM10, pm10[i]));
    }
    var pm25 = [10, 11, 35, 36, 60, 61, 110, 111];
    var pm25Levels = [0, 1, 1, 2, 2, 3, 3, 4];
    for (var i = 0; i < pm25.size(); i++) {
        Test.assertEqual(pm25Levels[i], airQualityLevel(DETAILS_PM25, pm25[i]));
    }
    Test.assertEqual("Good", levelName(airQualityLevel(DETAILS_PM10, 5)));
    Test.assertEqual("Very bad", levelName(airQualityLevel(DETAILS_PM25, 100)));
    Test.assertEqual("Hazardous", levelName(airQualityLevel(DETAILS_PM10, 888)));
    Test.assertEqual(2, worseLevel(60, 20));
    Test.assertEqual(3, worseLevel(60, 100));
    Test.assertEqual(1, worseLevel(null, 20));
    Test.assertEqual(0, worseLevel(5, null));
    Test.assertEqual("Very bad", levelName(worseLevel(60, 100)));
    return true;
}
