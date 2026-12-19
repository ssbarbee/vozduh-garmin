import Toybox.System;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Application.Storage;

//! How long a city's /rest/overall response is reused before the next fetch.
(:glance)
const OVERALL_CACHE_SECONDS = 15 * 60;

//! Storage keys of a city's cached /rest/overall response and its epoch-seconds date.
(:glance)
function overallCacheDataKey(city as String) as String {
    return "GetOverallService.cachedData." + city;
}

(:glance)
function overallCacheDateKey(city as String) as String {
    return "GetOverallService.cachedDate." + city;
}

(:glance)
function saveOverallCache(city as String, data as Dictionary, date as Number) as Void {
    DevLog.log("storage", "cache " + city + " date=" + date);
    Storage.setValue(overallCacheDateKey(city), date);
    Storage.setValue(
        overallCacheDataKey(city),
        data as Dictionary<Storage.KeyType, Storage.ValueType>
    );
}

//! True while a response cached at `cachedDate` is young enough to reuse at `now` (epoch seconds).
(:glance)
function isCacheFresh(cachedDate as Number?, now as Number) as Boolean {
    if (cachedDate == null) {
        return false;
    }
    var age = now - cachedDate;
    return age >= 0 && age < OVERALL_CACHE_SECONDS;
}

//! An /rest/overall response (live or cached) as a model. A response without a "values"
//! dictionary maps to no readings instead of crashing (it would be cached and crash every open).
function mapOverall(data as Dictionary) as OverallModel {
    var raw = data["values"];
    var values = (raw instanceof Dictionary ? raw : {}) as Dictionary;
    var overallValuesModel = new OverallValuesModel(
        values["no2"] as String?,
        values["o3"] as String?,
        values["pm25"] as String?,
        values["pm10"] as String?,
        values["temperature"] as String?,
        values["humidity"] as String?,
        values["pressure"] as String?,
        values["noise_dba"] as String?
    );
    return new OverallModel(data["cityName"] as String, overallValuesModel);
}

//! The last response saved for the city, whatever its age, or null. The widget falls back to it
//! when a fetch fails.
function loadOverallCache(city as String) as OverallModel? {
    var data = Storage.getValue(overallCacheDataKey(city));
    return data == null ? null : mapOverall(data as Dictionary);
}

class GetOverallService {
    public var onSuccess as Method;
    public var onError as Method;
    public var onLoading as Method;
    public var city as String;

    public function initialize(
        onSuccess as Method?,
        onError as Method?,
        onLoading as Method?,
        city as String
    ) {
        self.onSuccess = onSuccess as Method;
        self.onLoading = onLoading as Method;
        self.onError = onError as Method;
        self.city = city;
    }

    function mapToOverallModel(data as Dictionary) as OverallModel {
        return mapOverall(data);
    }

    function onReceive(responseCode as Number, data as Dictionary or String or Null) as Void {
        var timestampNow = Time.now().value();
        DevLog.log("http", "response " + responseCode + " city=" + self.city);
        DevLog.value("http", "body", data);
        // The city changed while this was in flight (the menu works during a fetch): keep a good
        // response in that city's cache, but don't show it under the new city's name.
        var current = self.city.equals(getCitySettingValue());
        if (responseCode == 200 && data instanceof Dictionary) {
            var overallModel = self.mapToOverallModel(data);
            saveOverallCache(self.city, data, timestampNow);
            if (!current) {
                DevLog.log("http", "dropped: the city is now " + getCitySettingValue());
                return;
            }
            self.onSuccess.invoke(overallModel, false, timestampNow);
        } else {
            var message = errorCodeMessage(responseCode);
            var errorMessage =
                message != null ? message : "Something went wrong (" + responseCode + ")";
            DevLog.log("http", "error -> '" + errorMessage + "'");
            if (!current) {
                DevLog.log("http", "dropped: the city is now " + getCitySettingValue());
                return;
            }
            self.onError.invoke(errorMessage);
        }
    }

    //! Report the cached response if it is fresh, otherwise fetch. A stale response stays in
    //! Storage until a new one replaces it.
    //! @param force fetch even when the cache is fresh
    function makeRequest(force as Boolean) as Void {
        var timestampNow = Time.now().value();
        var cachedDate = Storage.getValue(overallCacheDateKey(self.city)) as Number?;
        if (!force && cachedDate != null && isCacheFresh(cachedDate, timestampNow)) {
            var cachedData = Storage.getValue(overallCacheDataKey(self.city));
            if (cachedData != null) {
                DevLog.log(
                    "cache",
                    "hit " + self.city + " age=" + (timestampNow - cachedDate) + "s"
                );
                self.onSuccess.invoke(
                    self.mapToOverallModel(cachedData as Dictionary),
                    true,
                    cachedDate
                );
                return;
            }
        }

        DevLog.log("cache", (force ? "forced refresh " : "miss ") + self.city);
        self.onLoading.invoke();
        var url = "https://" + self.city + ".pulse.eco/rest/overall";
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
        };

        DevLog.log("http", "GET " + url);
        Communications.makeWebRequest(url, null, options, method(:onReceive));
    }
}
