import Toybox.Application.Storage;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! How far back an area's sensors are read: two readings of the slowest ones (every 15 minutes).
(:glance)
const AREA_WINDOW_SECONDS = 30 * 60;

//! A sensor's whole response (every type it measures: up to 3.5 KB of JSON, about 8 KB parsed,
//! held until the next one replaces it) needs this much free memory. Below it, as in a 64 KB
//! widget (fr245: 11 KB free), an area asks for one type at a time (~350 bytes) from its
//! AREA_SPLIT_SENSORS best sensors.
(:glance)
const AREA_SPLIT_MEMORY = 24 * 1024;
(:glance)
const AREA_SPLIT_SENSORS = 2;

//! The sensors an area reads: all of them, or with `split` (low memory) the first
//! AREA_SPLIT_SENSORS (scripts/areas.py lists the best first).
(:glance)
function areaSensorsFor(sensors as Array<String>, split as Boolean) as Array<String> {
    return split && sensors.size() > AREA_SPLIT_SENSORS
        ? sensors.slice(0, AREA_SPLIT_SENSORS)
        : sensors;
}

//! The readings an area averages, by index: 0 PM10, 1 PM2.5, 2 temperature (pulse.eco's types).
(:glance)
function areaReadingType(k as Number) as String {
    return k == 0 ? "pm10" : k == 1 ? "pm25" : "temperature";
}

//! True for an area id ("skopje:karposh"); a city id ("skopje") has no colon.
(:glance)
function isArea(id as String) as Boolean {
    return id.find(":") != null;
}

//! The pulse.eco city of a place: "skopje" for "skopje:karposh" and for "skopje".
(:glance)
function placeCity(id as String) as String {
    var colon = id.find(":");
    return colon == null ? id : id.substring(0, colon) as String;
}

//! Comma-separated ids as an array ("a,b" -> ["a", "b"]); empty parts are skipped.
(:glance)
function splitIds(csv as String) as Array<String> {
    var ids = [] as Array<String>;
    var rest = csv;
    while (rest.length() > 0) {
        var comma = rest.find(",");
        var part = (comma == null ? rest : rest.substring(0, comma)) as String;
        if (part.length() > 0) {
            ids.add(part);
        }
        rest = (comma == null ? "" : rest.substring(comma + 1, rest.length())) as String;
    }
    return ids;
}

//! A moment as pulse.eco's query time, in UTC: "2026-12-20T10:32:32+00:00".
(:glance)
function isoUtc(moment as Time.Moment) as String {
    var i = Gregorian.utcInfo(moment, Time.FORMAT_SHORT);
    return (
        i.year +
        "-" +
        (i.month as Number).format("%02d") +
        "-" +
        i.day.format("%02d") +
        "T" +
        i.hour.format("%02d") +
        ":" +
        i.min.format("%02d") +
        ":" +
        i.sec.format("%02d") +
        "+00:00"
    );
}

//! Start fetching a place's readings and call callback(responseCode, data) once, like
//! makeWebRequest: a city's /rest/overall response, or for an area an AreaRequest's average in the
//! same shape. The pending request's callback keeps an AreaRequest alive between its requests.
(:glance)
function requestPlace(
    id as String,
    callback as (Method(responseCode as Number, data as Dictionary or String or Null) as Void)
) as Void {
    if (isArea(id)) {
        var sensors = Storage.getValue("AppSettings.sensors");
        var area = new AreaRequest(
            id,
            splitIds(sensors instanceof String ? sensors : ""),
            callback,
            Time.now(),
            System.getSystemStats().freeMemory < AREA_SPLIT_MEMORY
        );
        area.start();
        return;
    }
    var url = "https://" + id + ".pulse.eco/rest/overall";
    DevLog.log("http", "GET " + url);
    Communications.makeWebRequest(
        url,
        null,
        {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
        },
        callback
    );
}

//! An area's readings. pulse.eco has no areas, only sensors: this reads each of the area's sensors
//! in turn (/rest/dataRaw, its last AREA_WINDOW_SECONDS), takes each one's latest PM10, PM2.5 and
//! temperature, and hands their averages to `done` as an /rest/overall-shaped response:
//! done.invoke(200, {"cityName" => id, "values" => {"pm10" => "43", ...}}). A value no sensor
//! reported is left out, as /rest/overall does. When a request failed and PM10 or PM2.5 is missing,
//! `done` gets the first error code instead: half an answer would be saved over the last good one
//! and read as the whole air. A connection error before any answer stops there (the rest would
//! fail the same way). With `split` (low memory) it asks for one type per request from fewer sensors.
(:glance)
class AreaRequest {
    private var _id as String;
    private var _sensors as Array<String>;
    private var _done as Method;
    private var _from as String;
    private var _to as String;
    private var _next as Number;
    private var _answered as Number;
    private var _error as Number;
    //! One type per request (low memory, AREA_SPLIT_MEMORY): request i is sensor i / 3, type i % 3.
    private var _split as Boolean;
    //! Per value (pm10, pm25, temperature): the sum of the sensors' latest readings and how many.
    private var _sums as Array<Number>;
    private var _counts as Array<Number>;

    public function initialize(
        id as String,
        sensors as Array<String>,
        done as Method,
        now as Time.Moment,
        split as Boolean
    ) {
        _id = id;
        _split = split;
        _sensors = areaSensorsFor(sensors, split);
        _done = done;
        _from = isoUtc(now.subtract(new Time.Duration(AREA_WINDOW_SECONDS)) as Time.Moment);
        _to = isoUtc(now);
        _next = 0;
        _answered = 0;
        _error = 0;
        _sums = [0, 0, 0];
        _counts = [0, 0, 0];
    }

    public function start() as Void {
        requestNext();
    }

    private function requestNext() as Void {
        var count = _split ? _sensors.size() * 3 : _sensors.size();
        if (_next >= count) {
            finish();
            return;
        }
        var url = "https://" + placeCity(_id) + ".pulse.eco/rest/dataRaw";
        var params = {
            "sensorId" => _sensors[_split ? _next / 3 : _next],
            "from" => _from,
            "to" => _to,
        };
        if (_split) {
            params["type"] = areaReadingType(_next % 3);
        }
        if (DevLog.ON) {
            DevLog.log(
                "http",
                "GET " + url + " request " + _next + "/" + count + (_split ? " (one type)" : "")
            );
            DevLog.memory("http");
        }
        Communications.makeWebRequest(
            url,
            params,
            {
                :method => Communications.HTTP_REQUEST_METHOD_GET,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
            },
            method(:onReceive)
        );
    }

    //! One sensor's readings (one type of them when split): an array of {"type", "value",
    //! "stamp", ...}, oldest first.
    public function onReceive(
        responseCode as Number,
        data as Dictionary or String or Null
    ) as Void {
        DevLog.log("http", "area response " + responseCode + " request " + _next);
        // A JSON array, which the declared response types leave out.
        var readings = data as Object?;
        if (responseCode == 200 && readings instanceof Array) {
            _answered++;
            addReadings(readings);
        } else if (_error == 0) {
            _error = responseCode;
        }
        _next++;
        if (responseCode < 0 && _answered == 0) {
            finish();
            return;
        }
        requestNext();
    }

    //! Add a sensor's latest PM10, PM2.5 and temperature (the last of each type: oldest first).
    public function addReadings(data as Array) as Void {
        var latest = [null, null, null] as Array<String?>;
        for (var i = 0; i < data.size(); i++) {
            var entry = data[i];
            if (!(entry instanceof Dictionary)) {
                continue;
            }
            var type = entry["type"];
            var k = -1;
            if (type instanceof String) {
                for (var t = 0; t < 3; t++) {
                    if (type.equals(areaReadingType(t))) {
                        k = t;
                    }
                }
            }
            var value = entry["value"];
            if (k >= 0 && value instanceof String) {
                latest[k] = value;
            }
        }
        for (var k = 0; k < 3; k++) {
            var reading = parseReading(latest[k]);
            if (reading != null) {
                _sums[k] += reading;
                _counts[k] += 1;
            }
        }
    }

    public function finish() as Void {
        if (_answered == 0 || (_error != 0 && (_counts[0] == 0 || _counts[1] == 0))) {
            _done.invoke(_error != 0 ? _error : -1, null);
            return;
        }
        var values = ({}) as Dictionary<String, String>;
        for (var k = 0; k < 3; k++) {
            if (_counts[k] > 0) {
                values[areaReadingType(k)] = Math.round(_sums[k].toFloat() / _counts[k])
                    .toNumber()
                    .toString();
            }
        }
        DevLog.log("http", "area " + _id + " from " + _answered + " sensors");
        _done.invoke(200, { "cityName" => _id, "values" => values });
    }
}
