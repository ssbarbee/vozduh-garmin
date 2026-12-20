import Toybox.Application.Storage;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

//! The glance runs in its own small process (32-64 KB) that loads only (:glance) code. It shows the
//! cached readings of the selected city and refreshes the cache when it is older than
//! OVERALL_CACHE_SECONDS. Everything it calls must be (:glance) too.

//! What the glance shows: a title and either a message or the readings.
(:glance)
class GlanceModel {
    public var title as String = "";
    public var message as String? = null;
    public var pm10 as Number? = null;
    public var pm25 as Number? = null;
    //! When the cached data is from: HH:MM today, else the day ("17 Dec"), so days-old readings
    //! don't pass for today's.
    public var time as String? = null;

    public function initialize() {}
}

//! Depends only on its arguments, so tests can call it.
//! @param cityLabel the city's display name
//! @param data a cached /rest/overall response, or null
//! @param now epoch seconds, to tell today's data from older
(:glance)
function buildGlanceModel(
    onboarded as Boolean,
    cityLabel as String,
    data as Dictionary?,
    cachedDate as Number?,
    now as Number
) as GlanceModel {
    var model = new GlanceModel();
    if (!onboarded) {
        model.title = APP_NAME.toUpper();
        model.message = "Open to pick a city";
        return model;
    }
    model.title = cityLabel.toUpper();
    if (data == null) {
        model.message = "No data yet";
        return model;
    }
    var values = data["values"] as Dictionary?;
    if (values != null) {
        model.pm10 = parseReading(values["pm10"] as String?);
        model.pm25 = parseReading(values["pm25"] as String?);
    }
    if (model.pm10 == null && model.pm25 == null) {
        model.message = "No data right now";
    }
    if (cachedDate != null) {
        model.time = dayOrTime(dataTimeLabel(cachedDate, now));
    }
    return model;
}

//! Storage key: epoch seconds of the glance's last fetch attempt.
(:glance)
const GLANCE_FETCH_KEY = "Glance.lastFetch";

//! Fetch when the cache is stale, at most once per OVERALL_CACHE_SECONDS. Watches that refresh
//! glances in the background (fr245, fr55, fenix 6) stop the glance before the response arrives,
//! so their glance shows what the widget fetched; the limit keeps them from retrying every refresh.
(:glance)
function shouldGlanceFetch(
    onboarded as Boolean,
    cachedDate as Number?,
    lastAttempt as Number?,
    now as Number
) as Boolean {
    return onboarded && !isCacheFresh(cachedDate, now) && !isCacheFresh(lastAttempt, now);
}

//! What the glance shows now, from Storage.
(:glance)
function storedGlanceModel() as GlanceModel {
    var city = getCitySettingValue();
    return buildGlanceModel(
        getOnboardedValue(),
        getCityNameSettingValue(),
        Storage.getValue(overallCacheDataKey(city)) as Dictionary?,
        Storage.getValue(overallCacheDateKey(city)) as Number?,
        Time.now().value()
    );
}

(:glance)
class PulseGlanceView extends WatchUi.GlanceView {
    private var _fetching as Boolean = false;
    //! Built from Storage on show and after a fetch, not on every draw (six reads, one of them a
    //! whole cached response).
    private var _model as GlanceModel? = null;

    public function initialize() {
        GlanceView.initialize();
    }

    public function onShow() as Void {
        _model = storedGlanceModel();
        if (_fetching) {
            return;
        }
        var city = getCitySettingValue();
        var now = Time.now().value();
        if (
            !shouldGlanceFetch(
                getOnboardedValue(),
                Storage.getValue(overallCacheDateKey(city)) as Number?,
                Storage.getValue(GLANCE_FETCH_KEY) as Number?,
                now
            )
        ) {
            return;
        }
        _fetching = true;
        Storage.setValue(GLANCE_FETCH_KEY, now);
        var url = "https://" + city + ".pulse.eco/rest/overall";
        DevLog.log("http", "glance GET " + url);
        Communications.makeWebRequest(
            url,
            null,
            {
                :method => Communications.HTTP_REQUEST_METHOD_GET,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
            },
            method(:onReceive)
        );
    }

    public function onReceive(
        responseCode as Number,
        data as Dictionary or String or Null
    ) as Void {
        _fetching = false;
        DevLog.log("http", "glance response " + responseCode);
        if (responseCode == 200 && data instanceof Dictionary) {
            saveOverallCache(getCitySettingValue(), data, Time.now().value());
            _model = storedGlanceModel();
            WatchUi.requestUpdate();
        }
    }

    public function onUpdate(dc as Dc) as Void {
        var model = _model;
        if (model == null) {
            model = storedGlanceModel();
            _model = model;
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var font = Graphics.FONT_GLANCE;
        var lineHeight = dc.getFontHeight(font);
        var y = (dc.getHeight() - 2 * lineHeight) / 2;

        var title = model.title;
        if (model.time != null) {
            title = title + "  " + model.time;
        }
        dc.drawText(0, y, font, title, Graphics.TEXT_JUSTIFY_LEFT);
        y += lineHeight;

        var message = model.message;
        if (message != null) {
            dc.setColor(displayColor(Graphics.COLOR_LT_GRAY), Graphics.COLOR_TRANSPARENT);
            dc.drawText(0, y, font, message, Graphics.TEXT_JUSTIFY_LEFT);
            if (DevLog.ON) {
                DevLog.memory("screen:glance");
                DevLog.log("screen:glance", "'" + title + "' / '" + message + "'");
            }
            return;
        }

        var x = 0;
        x = drawReading(dc, x, y, font, "PM10 ", model.pm10, true);
        drawReading(dc, x, y, font, "PM2.5 ", model.pm25, false);
        if (DevLog.ON) {
            DevLog.memory("screen:glance");
            DevLog.log(
                "screen:glance",
                "'" +
                    title +
                    "' / pm10=" +
                    model.pm10 +
                    " pm25=" +
                    model.pm25 +
                    " " +
                    dc.getWidth() +
                    "x" +
                    dc.getHeight()
            );
        }
    }

    //! Draw "LABEL value" and return the x after it.
    private function drawReading(
        dc as Dc,
        x as Number,
        y as Number,
        font as Graphics.FontType,
        label as String,
        value as Number?,
        isPm10 as Boolean
    ) as Number {
        if (value == null) {
            return x;
        }
        dc.setColor(displayColor(Graphics.COLOR_LT_GRAY), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, label, Graphics.TEXT_JUSTIFY_LEFT);
        x += dc.getTextWidthInPixels(label, font);
        var text = value.toString();
        var color = isPm10 ? getPollutionPM10ColorValue(value) : getPollutionPM25ColorValue(value);
        dc.setColor(displayColor(color), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_LEFT);
        return x + dc.getTextWidthInPixels(text + "  ", font);
    }
}
