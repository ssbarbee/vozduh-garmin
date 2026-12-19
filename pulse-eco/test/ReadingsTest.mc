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
function readings_wrapIndexWrapsBothWays(logger as Test.Logger) as Boolean {
    Test.assertEqual(1, wrapIndex(0, -1, 2));
    Test.assertEqual(0, wrapIndex(1, 1, 2));
    Test.assertEqual(1, wrapIndex(0, 1, 2));
    Test.assertEqual(0, wrapIndex(0, 1, 1));
    Test.assertEqual(0, wrapIndex(0, -1, 0));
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
