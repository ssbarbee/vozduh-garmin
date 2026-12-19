import Toybox.Lang;
import Toybox.Test;

// A real /rest/overall payload for Skopje, captured 2026-12-19.

(:test)
function getOverallService_mapsApiPayload(logger as Test.Logger) as Boolean {
    var service = new GetOverallService(null, null, null, "skopje");
    var model = service.mapToOverallModel({
        "cityName" => "skopje",
        "values" => {
            "no2" => "N/A",
            "o3" => "N/A",
            "pm25" => "46",
            "pm10" => "76",
            "temperature" => "7",
            "humidity" => "66",
            "pressure" => "984",
            "noise_dba" => "57",
        },
    });
    Test.assertEqual("skopje", model.cityName);
    Test.assertEqual("76", model.values.pm10);
    Test.assertEqual("46", model.values.pm25);
    Test.assertEqual("7", model.values.temperature);
    Test.assertEqual("66", model.values.humidity);
    Test.assertEqual("984", model.values.pressure);
    Test.assertEqual("N/A", model.values.no2);
    return true;
}

(:test)
function getOverallService_mapsNoiseDba(logger as Test.Logger) as Boolean {
    var service = new GetOverallService(null, null, null, "skopje");
    var model = service.mapToOverallModel({
        "cityName" => "skopje",
        "values" => { "noise_dba" => "57" },
    });
    Test.assertEqual("57", model.values.noiseDba);
    return true;
}

(:test)
function getOverallService_responseWithoutValuesHasNoReadings(logger as Test.Logger) as Boolean {
    var missing = mapOverall({ "cityName" => "skopje" });
    Test.assert(missing.values.pm10 == null);
    var wrongType = mapOverall({ "cityName" => "skopje", "values" => "N/A" });
    Test.assert(wrongType.values.pm25 == null);
    return true;
}

(:test)
function errorCodes_noConnectionMessage(logger as Test.Logger) as Boolean {
    Test.assertEqual("Connect WiFi or Bluetooth!", errorCodeMessage(-104));
    Test.assert(errorCodeMessage(999) == null);
    return true;
}

(:test)
function overallCache_freshForFifteenMinutes(logger as Test.Logger) as Boolean {
    Test.assert(!isCacheFresh(null, 1000));
    Test.assert(isCacheFresh(1000, 1000));
    Test.assert(isCacheFresh(1000, 1000 + 15 * 60 - 1));
    Test.assert(!isCacheFresh(1000, 1000 + 15 * 60));
    // A cache date in the future (clock moved back) is not trusted.
    Test.assert(!isCacheFresh(2000, 1000));
    return true;
}
