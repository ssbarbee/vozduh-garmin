import Toybox.Application.Storage;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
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
    //! The message for a glance too narrow for it (Instinct watches, beside the subscreen).
    public var shortMessage as String? = null;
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
        model.shortMessage = "Pick a city";
        return model;
    }
    model.title = cityLabel.toUpper();
    if (data == null) {
        model.message = "No data yet";
        return model;
    }
    var values = data["values"];
    if (values instanceof Dictionary) {
        model.pm10 = parseReading(values["pm10"] as String?);
        model.pm25 = parseReading(values["pm25"] as String?);
    }
    if (model.pm10 == null && model.pm25 == null) {
        model.message = "No data right now";
        model.shortMessage = "No data now";
    }
    if (cachedDate != null) {
        model.time = dayOrTime(dataTimeLabel(cachedDate, now));
    }
    return model;
}

//! Free memory the glance needs before it fetches an area (bytes).
(:glance)
const GLANCE_AREA_MEMORY = 20000;

//! Storage key: epoch seconds of the glance's last fetch attempt for the selected city
//! (setCityValue clears it when the city changes).
(:glance)
const GLANCE_FETCH_KEY = "Glance.lastFetch";

//! Fetch when the cache is stale, at most once per OVERALL_CACHE_SECONDS. Watches that refresh
//! glances in the background (glance.liveUpdates false: fr245, fr55, fenix 6/6S, enduro, MARQ
//! Gen 1, Instinct 2/2S/2X/Crossover, Descent G1) can stop the glance before the response
//! arrives, so their glance shows what the widget fetched; the limit keeps them from retrying.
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
    //! _model fitted to the glance's width; null after the model changes.
    private var _fit as GlanceFit? = null;

    public function initialize() {
        GlanceView.initialize();
    }

    public function onShow() as Void {
        _model = storedGlanceModel();
        _fit = null;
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
        // An area reads several sensors, a few KB each: only where the glance has room for that.
        // The others show what the widget fetched.
        if (isArea(city) && System.getSystemStats().freeMemory < GLANCE_AREA_MEMORY) {
            DevLog.log("http", "glance: no room for an area fetch");
            return;
        }
        _fetching = true;
        Storage.setValue(GLANCE_FETCH_KEY, now);
        DevLog.log("http", "glance fetch " + city);
        requestPlace(city, method(:onReceive));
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
            _fit = null;
            WatchUi.requestUpdate();
        }
    }

    public function onUpdate(dc as Dc) as Void {
        var model = _model;
        if (model == null) {
            model = storedGlanceModel();
            _model = model;
            _fit = null;
        }

        var fit = _fit;
        if (fit == null) {
            var width = dc.getWidth();
            // The simulator draws the glance at the top of a round screen, where the circle cuts
            // the title row's right end (about a tenth of fr955's 176 px); the watch scrolls it
            // there too. The second row, lower down, has the full width.
            var settings = System.getDeviceSettings();
            var titleWidth =
                settings.screenShape == System.SCREEN_SHAPE_ROUND ? (width * 9) / 10 : width;
            var sub = null as Graphics.BoundingBox?;
            if (WatchUi has :getSubscreen) {
                sub = WatchUi.getSubscreen();
            }
            var clear = glanceClearWidth(
                sub != null ? [sub.x, sub.width] as Array<Number> : null,
                width,
                settings.screenWidth
            );
            width = clear;
            titleWidth = titleWidth < clear ? titleWidth : clear;
            fit = fitGlance(dc, model, width, titleWidth);
            _fit = fit;
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var titleHeight = dc.getFontHeight(Graphics.FONT_GLANCE);
        var y = (dc.getHeight() - titleHeight - dc.getFontHeight(fit.font)) / 2;
        dc.drawText(0, y, Graphics.FONT_GLANCE, fit.title, Graphics.TEXT_JUSTIFY_LEFT);
        y += titleHeight;

        if (model.message != null) {
            var message = glanceSecondLine(model, fit.gap, fit.compact);
            dc.setColor(displayColor(Graphics.COLOR_LT_GRAY), Graphics.COLOR_TRANSPARENT);
            dc.drawText(0, y, fit.font, message, Graphics.TEXT_JUSTIFY_LEFT);
            if (DevLog.ON) {
                DevLog.memory("screen:glance");
                DevLog.log("screen:glance", "'" + fit.title + "' / '" + message + "'");
            }
            return;
        }

        // Compact: "PM 189/187" (glanceSecondLine).
        var compact = fit.compact && model.pm10 != null && model.pm25 != null;
        var x = 0;
        x = drawReading(dc, x, y, fit, compact ? "PM " : "PM10 ", model.pm10, true);
        drawReading(dc, x, y, fit, compact ? "/" : "PM2.5 ", model.pm25, false);
        if (DevLog.ON) {
            DevLog.memory("screen:glance");
            DevLog.log(
                "screen:glance",
                "'" +
                    fit.title +
                    "' / '" +
                    glanceSecondLine(model, fit.gap, fit.compact) +
                    "' font=" +
                    fit.font +
                    " " +
                    dc.getWidth() +
                    "x" +
                    dc.getHeight()
            );
        }
    }

    //! Draw "LABEL value" and return the x after it and the gap.
    private function drawReading(
        dc as Dc,
        x as Number,
        y as Number,
        fit as GlanceFit,
        label as String,
        value as Number?,
        isPm10 as Boolean
    ) as Number {
        if (value == null) {
            return x;
        }
        var font = fit.font;
        dc.setColor(displayColor(Graphics.COLOR_LT_GRAY), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, label, Graphics.TEXT_JUSTIFY_LEFT);
        x += dc.getTextWidthInPixels(label, font);
        var text = value.toString();
        var color = isPm10 ? getPollutionPM10ColorValue(value) : getPollutionPM25ColorValue(value);
        dc.setColor(displayColor(color), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_LEFT);
        return x + dc.getTextWidthInPixels(text + fit.gap, font);
    }
}

//! How the glance's lines fit its width, which runs from 110 px (Instinct Crossover) up: the title,
//! the second line's font and the gap between its two readings.
(:glance)
class GlanceFit {
    public var title as String = "";
    public var font as Graphics.FontType = Graphics.FONT_GLANCE;
    public var gap as String = "  ";
    //! The second line's short form: "PM 189/187", or the model's shortMessage.
    public var compact as Boolean = false;

    public function initialize() {}
}

//! The radius of the circle an Instinct's subscreen window covers on the main screen with the ring
//! around it, for a window of this width: 44 px for 62 (Instinct 2), 38 for 54, 37 for 52, measured
//! on Garmin's device images (44, 36 and 36).
(:glance)
function subscreenRadius(windowWidth as Number) as Number {
    return (windowWidth * 5) / 7;
}

//! How much of the glance's width its rows may use: on Instinct watches and the Descent G1 the
//! subscreen window sits at the screen's top right, over the right end of both rows (Instinct 2:
//! from 94 of 164 px, ring included). subscreen is the window's [left edge, width] on screen
//! (WatchUi.getSubscreen), null without one. The glance's own position isn't known, so this takes
//! it as centered and keeps a margin for that guess (up to 3 px off).
(:glance)
function glanceClearWidth(
    subscreen as Array<Number>?,
    glanceWidth as Number,
    screenWidth as Number
) as Number {
    if (subscreen == null) {
        return glanceWidth;
    }
    var ring = subscreen[0] + subscreen[1] / 2 - subscreenRadius(subscreen[1]);
    var clear = ring - (screenWidth - glanceWidth) / 2 - 3;
    return clear < glanceWidth ? clear : glanceWidth;
}

//! The second line as drawn: the message, else the readings with gap between them. Compact, the
//! short message, else both readings as "PM 189/187", PM10 first as on the dashboard.
(:glance)
function glanceSecondLine(model as GlanceModel, gap as String, compact as Boolean) as String {
    var message = model.message;
    if (message != null) {
        var shortMessage = model.shortMessage;
        return compact && shortMessage != null ? shortMessage : message;
    }
    if (compact && model.pm10 != null && model.pm25 != null) {
        return "PM " + model.pm10 + "/" + model.pm25;
    }
    var text = "";
    if (model.pm10 != null) {
        text = "PM10 " + model.pm10;
    }
    if (model.pm25 != null) {
        text = (text.length() > 0 ? text + gap : "") + "PM2.5 " + model.pm25;
    }
    return text;
}

//! The title keeps the time (it tells old readings from new) and cuts the city short to fit
//! titleWidth; the second line takes the first of a narrower gap, then smaller fonts, that fits
//! width ("PM10 167  PM2.5 164" is wider than some glances in FONT_GLANCE), else the last.
(:glance)
function fitGlance(
    dc as Dc,
    model as GlanceModel,
    width as Number,
    titleWidth as Number
) as GlanceFit {
    var fit = new GlanceFit();
    var font = Graphics.FONT_GLANCE;
    var time = model.time;
    var suffix = "";
    if (time != null) {
        suffix = "  " + time;
        if (dc.getTextWidthInPixels(model.title + suffix, font) > titleWidth) {
            suffix = " " + time;
        }
    }
    fit.title = shortenToFit(dc, font, model.title, suffix, titleWidth);

    // The last three are the compact form, for glances beside the Instinct subscreen (101 px).
    var fonts = [
        Graphics.FONT_GLANCE,
        Graphics.FONT_GLANCE,
        Graphics.FONT_TINY,
        Graphics.FONT_XTINY,
        Graphics.FONT_GLANCE,
        Graphics.FONT_TINY,
        Graphics.FONT_XTINY,
    ];
    var gaps = ["  ", " ", " ", " ", "", "", ""];
    for (var i = 0; i < fonts.size(); i++) {
        fit.font = fonts[i];
        fit.gap = gaps[i];
        fit.compact = i >= 4;
        var line = glanceSecondLine(model, fit.gap, fit.compact);
        if (dc.getTextWidthInPixels(line, fit.font) <= width) {
            break;
        }
    }
    return fit;
}

//! name + suffix, the name cut short and ended with "." until it fits; the suffix always stays.
(:glance)
function shortenToFit(
    dc as Dc,
    font as Graphics.FontType,
    name as String,
    suffix as String,
    width as Number
) as String {
    var text = name + suffix;
    var n = name.length();
    while (n > 1 && dc.getTextWidthInPixels(text, font) > width) {
        n -= 1;
        var head = name.substring(0, n) as String;
        // "STAR DOJRAN" -> "STAR.", not "STAR .".
        if ((head.substring(n - 1, n) as String).equals(" ")) {
            continue;
        }
        text = head + "." + suffix;
    }
    return text;
}
