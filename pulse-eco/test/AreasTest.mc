import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;

//! Takes an AreaRequest's result.
(:test)
class AreaCapture {
    public var code as Number? = null;
    public var data as Dictionary? = null;

    function initialize() {}

    function done(code as Number, data as Dictionary or String or Null) as Void {
        self.code = code;
        self.data = data as Dictionary?;
    }
}

//! A JSON array response, typed as the callback declares it (makeWebRequest's types leave
//! arrays out, but pulse.eco's /rest/dataRaw sends one).
function arrayResponse(readings as Array) as Dictionary {
    return (readings as Object) as Dictionary;
}

(:test)
function areas_idsNameTheirCity(logger as Test.Logger) as Boolean {
    Test.assert(isArea("skopje:karposh"));
    Test.assert(!isArea("skopje"));
    Test.assertEqual("skopje", placeCity("skopje:karposh"));
    Test.assertEqual("skopje", placeCity("skopje"));
    Test.assertEqual("Karposh", placeLabel("skopje:karposh"));
    Test.assertEqual("Skopje", placeLabel("skopje"));
    Test.assertEqual("Skopje - Karposh", cityName("skopje:karposh"));
    var ids = splitIds("a,b,,c");
    Test.assertEqual(3, ids.size());
    Test.assertEqual("c", ids[2]);
    Test.assertEqual(0, splitIds("").size());
    Test.assertEqual("1970-01-01T00:00:00+00:00", isoUtc(new Time.Moment(0)));
    return true;
}

(:test)
function areas_followTheirCityInTheList(logger as Test.Logger) as Boolean {
    var cities = allCities();
    Test.assertEqual("skopje", cities[0][0]);
    var i = 1;
    while (i < cities.size() && isArea(cities[i][0])) {
        Test.assertEqual("skopje", placeCity(cities[i][0]));
        Test.assertEqual("Macedonia", cities[i][2]);
        Test.assert(areaSensors(cities[i][0]) != null);
        if (i > 1) {
            Test.assert(alphabeticallyBefore(cities[i - 1][1], cities[i][1]));
        }
        i++;
    }
    Test.assertMessage(i > 1, "no Skopje areas");
    Test.assertEqual("bitola", cities[i][0]);
    Test.assert(areaSensors("skopje") == null);
    return true;
}

(:test)
function areas_averageTheSensorsLatestReadings(logger as Test.Logger) as Boolean {
    var capture = new AreaCapture();
    var area = new AreaRequest(
        "skopje:karposh",
        ["a", "b"],
        capture.method(:done),
        new Time.Moment(0),
        false
    );
    // Oldest first: the second PM10 of sensor a is its latest.
    area.onReceive(
        200,
        arrayResponse([
            { "type" => "pm10", "value" => "30" },
            { "type" => "pm25", "value" => "20" },
            { "type" => "temperature", "value" => "9" },
            { "type" => "pm10", "value" => "40" },
            { "type" => "humidity", "value" => "80" },
        ])
    );
    Test.assert(capture.code == null);
    area.onReceive(
        200,
        arrayResponse([
            { "type" => "pm10", "value" => "44" },
            { "type" => "temperature", "value" => "11" },
        ])
    );
    Test.assertEqual(200, capture.code);
    var data = capture.data;
    Test.assert(data != null);
    if (data != null) {
        Test.assertEqual("skopje:karposh", data["cityName"]);
        var values = data["values"] as Dictionary;
        Test.assertEqual("42", values["pm10"]);
        Test.assertEqual("20", values["pm25"]);
        Test.assertEqual("10", values["temperature"]);
    }
    return true;
}

(:test)
function areas_reportTheErrorWhenNoSensorAnswers(logger as Test.Logger) as Boolean {
    // No phone: it stops at the first sensor.
    var capture = new AreaCapture();
    var area = new AreaRequest(
        "skopje:chair",
        ["a", "b"],
        capture.method(:done),
        Time.now(),
        false
    );
    area.onReceive(-104, null);
    Test.assertEqual(-104, capture.code);
    Test.assert(capture.data == null);
    // Sensors that answer with nothing recent: no values, like a quiet city.
    var quiet = new AreaCapture();
    var empty = new AreaRequest("skopje:chair", ["a"], quiet.method(:done), Time.now(), false);
    empty.onReceive(200, arrayResponse([]));
    Test.assertEqual(200, quiet.code);
    var data = quiet.data;
    if (data != null) {
        Test.assertEqual(0, (data["values"] as Dictionary).size());
    }
    return true;
}

(:test)
function areas_aPollutantLostToAnErrorFailsTheFetch(logger as Test.Logger) as Boolean {
    // One type per request: PM10 answers, PM2.5 times out. PM10 alone would read as the whole air.
    var capture = new AreaCapture();
    var area = new AreaRequest("skopje:chair", ["a"], capture.method(:done), Time.now(), true);
    area.onReceive(200, arrayResponse([{ "type" => "pm10", "value" => "45" }]));
    area.onReceive(-300, null);
    area.onReceive(200, arrayResponse([{ "type" => "temperature", "value" => "9" }]));
    Test.assertEqual(-300, capture.code);
    Test.assert(capture.data == null);
    // The first sensor has nothing recent, then the phone goes: not a quiet area.
    var lost = new AreaCapture();
    var dropped = new AreaRequest(
        "skopje:chair",
        ["a", "b"],
        lost.method(:done),
        Time.now(),
        false
    );
    dropped.onReceive(200, arrayResponse([]));
    dropped.onReceive(-104, null);
    Test.assertEqual(-104, lost.code);
    return true;
}

(:test)
function areas_averageWithoutASensorThatFails(logger as Test.Logger) as Boolean {
    // Both pollutants came from the other sensor: its readings stand.
    var capture = new AreaCapture();
    var area = new AreaRequest(
        "skopje:chair",
        ["a", "b"],
        capture.method(:done),
        Time.now(),
        false
    );
    area.onReceive(
        200,
        arrayResponse([
            { "type" => "pm10", "value" => "45" },
            { "type" => "pm25", "value" => "30" },
        ])
    );
    area.onReceive(500, null);
    Test.assertEqual(200, capture.code);
    var data = capture.data;
    Test.assert(data != null);
    if (data != null) {
        Test.assertEqual("45", (data["values"] as Dictionary)["pm10"]);
    }
    return true;
}

(:test)
function areas_lowMemoryAsksTheBestSensorsOneTypeAtATime(logger as Test.Logger) as Boolean {
    Test.assertEqual(2, areaSensorsFor(["a", "b", "c", "d"], true).size());
    Test.assertEqual("b", areaSensorsFor(["a", "b", "c", "d"], true)[1]);
    Test.assertEqual(4, areaSensorsFor(["a", "b", "c", "d"], false).size());
    Test.assertEqual(1, areaSensorsFor(["a"], true).size());
    // One sensor, split: PM10, PM2.5 and temperature in three requests. (More would fill the
    // test runner's request queue: it never answers them.)
    var capture = new AreaCapture();
    var area = new AreaRequest(
        "skopje:chair",
        ["a"],
        capture.method(:done),
        new Time.Moment(0),
        true
    );
    area.onReceive(200, arrayResponse([{ "type" => "pm10", "value" => "30" }]));
    area.onReceive(200, arrayResponse([{ "type" => "pm25", "value" => "20" }]));
    Test.assert(capture.code == null);
    area.onReceive(200, arrayResponse([{ "type" => "temperature", "value" => "9" }]));
    Test.assertEqual(200, capture.code);
    var data = capture.data;
    if (data != null) {
        var values = data["values"] as Dictionary;
        Test.assertEqual("30", values["pm10"]);
        Test.assertEqual("20", values["pm25"]);
        Test.assertEqual("9", values["temperature"]);
    }
    return true;
}
