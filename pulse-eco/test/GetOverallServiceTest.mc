import Toybox.Application.Storage;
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
function errorCodes_plainMessages(logger as Test.Logger) as Boolean {
    Test.assertEqual("No phone connection", errorCodeMessage(-104));
    Test.assertEqual("Connection timed out", errorCodeMessage(-300));
    Test.assertEqual("pulse.eco sent bad data", errorCodeMessage(-400));
    Test.assertEqual("pulse.eco sent bad data", errorCodeMessage(200));
    Test.assertEqual("City not found on pulse.eco", errorCodeMessage(404));
    Test.assertEqual("pulse.eco is down (502)", errorCodeMessage(502));
    Test.assertEqual("pulse.eco error (403)", errorCodeMessage(403));
    Test.assertEqual("Connection failed (-101)", errorCodeMessage(-101));
    Test.assertEqual("Something went wrong (0)", errorCodeMessage(0));
    return true;
}

(:test)
function errorCodes_toastsFitAToast(logger as Test.Logger) as Boolean {
    Test.assertEqual("Offline", errorToast(-104));
    Test.assertEqual("Update failed", errorToast(500));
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

(:test)
function overallCache_fallsBackOnlyToReadings(logger as Test.Logger) as Boolean {
    // Saved while the city was quiet: after a failed fetch the error says more than
    // "No readings right now".
    var city = "test-city";
    saveOverallCache(city, { "cityName" => city, "values" => { "pm10" => "N/A" } }, 1000);
    var quiet = loadOverallCache(city);
    saveOverallCache(city, { "cityName" => city, "values" => { "pm25" => "12" } }, 1000);
    var model = loadOverallCache(city);
    Storage.deleteValue(overallCacheDataKey(city));
    Storage.deleteValue(overallCacheDateKey(city));
    Test.assert(quiet == null);
    Test.assert(model != null);
    if (model != null) {
        Test.assertEqual("12", model.values.pm25);
    }
    return true;
}
