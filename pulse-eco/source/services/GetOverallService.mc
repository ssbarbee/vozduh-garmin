import Toybox.System;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Application.Storage;

//! How long a city's /rest/overall response is reused before the next fetch.
const OVERALL_CACHE_SECONDS = 15 * 60;

//! True while a response cached at `cachedDate` is young enough to reuse at `now` (epoch seconds).
function isCacheFresh(cachedDate as Number?, now as Number) as Boolean {
    if (cachedDate == null) {
        return false;
    }
    var age = now - cachedDate;
    return age >= 0 && age < OVERALL_CACHE_SECONDS;
}

class GetOverallService {
    public var onSuccess as Method;
    public var onError as Method;
    public var onLoading as Method;
    public var city as String;
    private var _CACHED_DATE_KEY = "GetOverallService.cachedDate";
    private var _CACHED_DATA_KEY = "GetOverallService.cachedData";

    public function initialize(onSuccess, onError, onLoading, city) {
        self.onSuccess = onSuccess as Method;
        self.onLoading = onLoading as Method;
        self.onError = onError as Method;
        self.city = city as String;
    }

    function mapToOverallModel(data as Dictionary) as OverallModel {
        var values = data["values"] as Dictionary;
        var overallValuesModel = new OverallValuesModel(
            values["no2"],
            values["o3"],
            values["pm25"],
            values["pm10"],
            values["temperature"],
            values["humidity"],
            values["pressure"],
            values["noise_dba"]
        );
        return new OverallModel(data["cityName"], overallValuesModel);
    }

    function onReceive(responseCode as Number, data as Dictionary?) as Void {
        var timestampNow = Time.now().value();
        DevLog.log("http", "response " + responseCode + " city=" + self.city);
        DevLog.value("http", "body", data);
        if (responseCode == 200 and data != null) {
            Storage.setValue(self._CACHED_DATE_KEY + "." + self.city, timestampNow);
            Storage.setValue(self._CACHED_DATA_KEY + "." + self.city, data);
            var overallModel = self.mapToOverallModel(data);
            self.onSuccess.invoke(overallModel, false, timestampNow);
        } else {
            var message = ERROR_CODE_MESSAGES.get(responseCode);
            var errorMessage =
                message != null ? message : "Oops! Somethings wrong! " + responseCode;
            DevLog.log("http", "error -> '" + errorMessage + "'");
            self.onError.invoke(errorMessage);
        }
    }

    //! Report the cached response if it is fresh, otherwise fetch. A stale response stays in
    //! Storage until a new one replaces it.
    //! @param force fetch even when the cache is fresh
    function makeRequest(force as Boolean) as Void {
        var timestampNow = Time.now().value();
        var cachedDate = Storage.getValue(self._CACHED_DATE_KEY + "." + self.city) as Number?;
        if (!force && isCacheFresh(cachedDate, timestampNow)) {
            var cachedData = Storage.getValue(self._CACHED_DATA_KEY + "." + self.city);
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
