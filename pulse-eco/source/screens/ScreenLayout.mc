import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

//! Screen layouts as plain boxes, so tests can check them on every device class
//! (`scripts/ciq.sh test-devices`): a layout tries its largest fonts first and keeps the first
//! arrangement that `checkLayout` accepts.

//! Micro sign U+00B5 (Latin-1, in every watch font), not Greek mu.
const UNIT_TEXT = " µg/m3";

//! Lift a dark color until its brightest channel is 0xC8, keeping the hue, so text and gauges in
//! the air-quality colors stay readable on a black screen. Black stays black.
(:glance)
function readableOnBlack(color as Number) as Number {
    var r = (color >> 16) & 0xff;
    var g = (color >> 8) & 0xff;
    var b = color & 0xff;
    var brightest = r > g ? (r > b ? r : b) : g > b ? g : b;
    if (brightest == 0 || brightest >= 0xc8) {
        return color;
    }
    r = (r * 0xc8) / brightest;
    g = (g * 0xc8) / brightest;
    b = (b * 0xc8) / brightest;
    return (r << 16) | (g << 8) | b;
}

//! One line of text: centered on x, top at y.
class TextItem {
    public var text as String;
    public var font as Graphics.FontType;
    public var color as Number;
    public var x as Number = 0;
    public var y as Number = 0;
    public var width as Number = 0;
    public var height as Number = 0;

    public function initialize(
        dc as Dc,
        text as String,
        font as Graphics.FontType,
        color as Number
    ) {
        self.text = text;
        self.font = font;
        self.color = color;
        width = dc.getTextWidthInPixels(text, font);
        height = dc.getFontHeight(font);
    }

    public function draw(dc as Dc) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_CENTER);
    }

    public function toString() as String {
        return (
            "'" +
            text +
            "' at " +
            x +
            "," +
            y +
            " " +
            width +
            "x" +
            height +
            " #" +
            color.format("%06X")
        );
    }
}

function isRoundScreen() as Boolean {
    return System.getDeviceSettings().screenShape != System.SCREEN_SHAPE_RECTANGLE;
}

//! Width of the edge gauges on round screens.
function gaugePenWidth(dc as Dc) as Number {
    var w = dc.getWidth() / 36;
    return w < 3 ? 3 : w;
}

//! How far text stays from the screen edge: clear of the gauges on round screens.
function screenInset(dc as Dc) as Number {
    return isRoundScreen() ? gaugePenWidth(dc) * 2 + 2 : dc.getWidth() / 30;
}

//! True if the point lies in the area text may use.
function insideSafeArea(dc as Dc, px as Number, py as Number) as Boolean {
    var w = dc.getWidth();
    var h = dc.getHeight();
    var inset = screenInset(dc);
    if (!isRoundScreen()) {
        return px >= inset && px <= w - inset && py >= 0 && py <= h;
    }
    var radius = (w < h ? w : h) / 2 - inset;
    var dx = px - w / 2;
    var dy = py - h / 2;
    return dx * dx + dy * dy <= radius * radius;
}

//! Half the width of the safe area at height y (0 when y is outside it).
function safeHalfWidth(dc as Dc, y as Number) as Number {
    var w = dc.getWidth();
    var inset = screenInset(dc);
    if (!isRoundScreen()) {
        return w / 2 - inset;
    }
    var radius = (w < dc.getHeight() ? w : dc.getHeight()) / 2 - inset;
    var dy = y - dc.getHeight() / 2;
    var squared = radius * radius - dy * dy;
    return squared <= 0 ? 0 : Math.sqrt(squared).toNumber();
}

function boxInside(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Boolean {
    return (
        insideSafeArea(dc, x, y) &&
        insideSafeArea(dc, x + w, y) &&
        insideSafeArea(dc, x, y + h) &&
        insideSafeArea(dc, x + w, y + h)
    );
}

//! null when every item (and the optional [x, y, w, h] box) is inside the safe area and no two
//! items overlap, else what is wrong.
function checkLayout(dc as Dc, items as Array<TextItem>, box as Array<Number>?) as String? {
    for (var i = 0; i < items.size(); i++) {
        var a = items[i];
        if (!boxInside(dc, a.x - a.width / 2, a.y, a.width, a.height)) {
            return "outside screen: " + a.toString();
        }
        for (var j = i + 1; j < items.size(); j++) {
            var b = items[j];
            var apart =
                a.x + a.width / 2 <= b.x - b.width / 2 ||
                b.x + b.width / 2 <= a.x - a.width / 2 ||
                a.y + a.height <= b.y ||
                b.y + b.height <= a.y;
            if (!apart) {
                return "overlap: " + a.toString() + " and " + b.toString();
            }
        }
        if (box != null && a.y + a.height > box[1]) {
            return "overlaps message box: " + a.toString();
        }
    }
    if (box != null && !boxInside(dc, box[0], box[1], box[2], box[3])) {
        return "message box outside screen: " + box.toString();
    }
    return null;
}

//! Distance from the screen center (vertically) at which a centered box of the given width just
//! fits inside the safe area; for rectangles, half the screen height.
function fitHalfHeight(dc as Dc, width as Number) as Number {
    var h = dc.getHeight();
    if (!isRoundScreen()) {
        return h / 2;
    }
    var radius = (dc.getWidth() < h ? dc.getWidth() : h) / 2 - screenInset(dc);
    var half = width / 2 + 1;
    var squared = radius * radius - half * half;
    // A pixel short, so integer rounding never puts a corner outside.
    return squared <= 0 ? 0 : Math.sqrt(squared).toNumber() - 1;
}

//! Place a stack (items with y from 0, `height` tall) as near the vertical center as it can go
//! while its top item and bottom item still fit their rows of the safe area.
function placeStack(dc as Dc, items as Array<TextItem>, height as Number) as Void {
    var cy = dc.getHeight() / 2;
    var first = items[0];
    var last = items[items.size() - 1];
    var top = cy - fitHalfHeight(dc, first.width);
    var bottom = cy + fitHalfHeight(dc, last.width) - height;
    var y = (dc.getHeight() - height) / 2;
    y = y > bottom ? bottom : y;
    y = y < top ? top : y;
    shiftItems(items, y);
}

//! text, shortened with a trailing "." until it is at most maxWidth wide.
function fitText(
    dc as Dc,
    text as String,
    font as Graphics.FontType,
    maxWidth as Number
) as String {
    var fitted = text;
    while (fitted.length() > 1 && dc.getTextWidthInPixels(fitted, font) > maxWidth) {
        fitted = text.substring(0, fitted.length() - 2) + ".";
    }
    return fitted;
}

//! Move items down by dy.
function shiftItems(items as Array<TextItem>, dy as Number) as Void {
    for (var i = 0; i < items.size(); i++) {
        items[i].y += dy;
    }
}

// --- Main screen ----------------------------------------------------------------------------

//! What the main screen shows when there are readings.
class DashboardModel {
    public var city as String = "";
    public var pm10 as Number? = null;
    public var pm25 as Number? = null;
    public var temperature as Number? = null;
    //! When the data is from: HH:MM, with the date if it isn't from today (dataTimeLabel)
    public var time as String = "";
    //! Older than the cache period: a fetch failed and this is the last response we have.
    public var stale as Boolean = false;

    public function initialize() {}
}

//! null unless there is at least one PM reading to show (loading, onboarding, errors and empty
//! data are messages, see buildMainLines).
//! @param now epoch seconds, to tell old data from fresh
function buildDashboardModel(
    viewModel as ViewModel,
    cityLabel as String,
    now as Number
) as DashboardModel? {
    if (viewModel.loading || viewModel.showOnboarding || viewModel.error.length() > 0) {
        return null;
    }
    var overall = viewModel.overallModel;
    if (overall == null || overall.values == null) {
        return null;
    }
    var model = new DashboardModel();
    model.city = cityLabel;
    model.pm10 = parseReading(overall.values.pm10);
    model.pm25 = parseReading(overall.values.pm25);
    model.temperature = parseReading(overall.values.temperature);
    if (model.pm10 == null && model.pm25 == null) {
        return null;
    }
    var cachedDate = viewModel.cachedDate;
    if (cachedDate != null) {
        model.time = dataTimeLabel(cachedDate, now);
        model.stale = !isCacheFresh(cachedDate, now);
    }
    return model;
}

//! "HH:MM" for data from today, "D Mon HH:MM" for older data (local time).
function dataTimeLabel(date as Number, now as Number) as String {
    var info = Gregorian.info(new Time.Moment(date), Time.FORMAT_MEDIUM);
    var today = Gregorian.info(new Time.Moment(now), Time.FORMAT_MEDIUM);
    var time = info.hour.format("%02d") + ":" + info.min.format("%02d");
    if (info.day == today.day && info.month.equals(today.month) && info.year == today.year) {
        return time;
    }
    return info.day + " " + info.month + " " + time;
}

//! The main screen's text, largest fonts that fit. Very small screens get a compact version:
//! no unit line, no gaps, the city shortened and only the time at the bottom.
function layoutDashboard(dc as Dc, model as DashboardModel) as Array<TextItem> {
    var numberFonts = [
        Graphics.FONT_NUMBER_MEDIUM,
        Graphics.FONT_NUMBER_MILD,
        Graphics.FONT_LARGE,
        Graphics.FONT_MEDIUM,
        Graphics.FONT_SMALL,
    ];
    var items = [] as Array<TextItem>;
    for (var i = 0; i <= numberFonts.size(); i++) {
        var compact = i == numberFonts.size();
        items = dashboardItems(
            dc,
            model,
            compact ? Graphics.FONT_SMALL : numberFonts[i],
            i < 2 ? Graphics.FONT_SMALL : Graphics.FONT_TINY,
            compact
        );
        if (checkLayout(dc, items, null) == null) {
            return items;
        }
    }
    return items;
}

function dashboardItems(
    dc as Dc,
    model as DashboardModel,
    numberFont as Graphics.FontType,
    temperatureFont as Graphics.FontType,
    compact as Boolean
) as Array<TextItem> {
    var small = Graphics.FONT_XTINY;
    var cx = dc.getWidth() / 2;
    var gap = compact ? 0 : dc.getHeight() / 50;
    var items = [] as Array<TextItem>;
    var y = 0;

    var cityText = compact ? fitText(dc, model.city, small, dc.getWidth() / 2) : model.city;
    var city = new TextItem(dc, cityText, small, Graphics.COLOR_LT_GRAY);
    city.x = cx;
    city.y = y;
    items.add(city);
    y += city.height + gap;

    // One column per reported pollutant: label above the number.
    var labels = [] as Array<TextItem>;
    var numbers = [] as Array<TextItem>;
    var pm10 = model.pm10;
    if (pm10 != null) {
        labels.add(new TextItem(dc, "PM10", small, Graphics.COLOR_LT_GRAY));
        numbers.add(
            new TextItem(
                dc,
                pm10.toString(),
                numberFont,
                readableOnBlack(getPollutionPM10ColorValue(pm10))
            )
        );
    }
    var pm25 = model.pm25;
    if (pm25 != null) {
        labels.add(new TextItem(dc, "PM2.5", small, Graphics.COLOR_LT_GRAY));
        numbers.add(
            new TextItem(
                dc,
                pm25.toString(),
                numberFont,
                readableOnBlack(getPollutionPM25ColorValue(pm25))
            )
        );
    }
    var columnWidth = 0;
    for (var i = 0; i < numbers.size(); i++) {
        columnWidth = numbers[i].width > columnWidth ? numbers[i].width : columnWidth;
        columnWidth = labels[i].width > columnWidth ? labels[i].width : columnWidth;
    }
    // Columns sit just far enough apart, but not closer than a fifth of the screen.
    var offset = (columnWidth + dc.getWidth() / 12) / 2;
    offset = offset < dc.getWidth() / 5 ? dc.getWidth() / 5 : offset;
    for (var i = 0; i < numbers.size(); i++) {
        var x = numbers.size() == 1 ? cx : i == 0 ? cx - offset : cx + offset;
        labels[i].x = x;
        labels[i].y = y;
        numbers[i].x = x;
        numbers[i].y = y + labels[i].height;
        items.add(labels[i]);
        items.add(numbers[i]);
    }
    y += labels[0].height + numbers[0].height;

    if (!compact) {
        var unit = new TextItem(
            dc,
            UNIT_TEXT.substring(1, UNIT_TEXT.length()) as String,
            small,
            Graphics.COLOR_DK_GRAY
        );
        unit.x = cx;
        unit.y = y;
        items.add(unit);
        y += unit.height;
    }
    y += gap;

    var temperatureValue = model.temperature;
    if (temperatureValue != null) {
        var temperature = new TextItem(
            dc,
            temperatureValue + "°C",
            temperatureFont,
            readableOnBlack(getTemperatureColorValue(temperatureValue))
        );
        temperature.x = cx;
        temperature.y = y;
        items.add(temperature);
        y += temperature.height + gap;
    }

    var footerText = model.time.length() > 0 ? "pulse.eco " + model.time : "pulse.eco";
    if ((compact || model.stale) && model.time.length() > 0) {
        footerText = model.time;
    }
    // Old data (a failed fetch) gets its time in amber, so it doesn't pass for current.
    var footer = new TextItem(
        dc,
        footerText,
        small,
        model.stale ? STALE_COLOR : Graphics.COLOR_DK_GRAY
    );
    footer.x = cx;
    footer.y = y;
    items.add(footer);
    y += footer.height;

    placeStack(dc, items, y);
    return items;
}

//! Edge gauges on round screens: PM10 fills up the left edge, PM2.5 the right, in proportion to
//! the top of their scale and in their level color.
function drawGauges(dc as Dc, model as DashboardModel) as Void {
    if (!isRoundScreen()) {
        return;
    }
    if (dc has :setAntiAlias) {
        dc.setAntiAlias(true);
    }
    var pen = gaugePenWidth(dc);
    var cx = dc.getWidth() / 2;
    var cy = dc.getHeight() / 2;
    var radius = (cx < cy ? cx : cy) - pen / 2 - 1;
    dc.setPenWidth(pen);
    var pm10 = model.pm10;
    if (pm10 != null) {
        var fill = gaugeDegrees(pm10, PM10_MAX_UPPER_BOUND);
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, radius, Graphics.ARC_CLOCKWISE, 240, 120);
        dc.setColor(readableOnBlack(getPollutionPM10ColorValue(pm10)), Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, radius, Graphics.ARC_CLOCKWISE, 240, 240 - fill);
    }
    var pm25 = model.pm25;
    if (pm25 != null) {
        var fill = gaugeDegrees(pm25, PM25_MAX_UPPER_BOUND);
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, radius, Graphics.ARC_COUNTER_CLOCKWISE, 300, 60);
        dc.setColor(readableOnBlack(getPollutionPM25ColorValue(pm25)), Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, radius, Graphics.ARC_COUNTER_CLOCKWISE, 300, (300 + fill) % 360);
    }
    dc.setPenWidth(1);
}

//! Degrees of a 120 degree gauge to fill for value on a 0..max scale (at least 3 so the level
//! color always shows).
function gaugeDegrees(value as Number, max as Number) as Number {
    var degrees = (value * 120) / max;
    return degrees < 3 ? 3 : degrees > 120 ? 120 : degrees;
}

// --- Details screen -------------------------------------------------------------------------

class DetailsLayout {
    public var items as Array<TextItem> = [] as Array<TextItem>;
    //! [x, y, width, height] of the health message
    public var messageBox as Array<Number> = [0, 0, 0, 0];

    public function initialize() {}
}

//! The details screen: pollutant and unit, the reading, then the health message in the largest box
//! that fits under them.
function layoutDetails(dc as Dc, detailsId as Number, value as Number?) as DetailsLayout {
    var numberFonts = [Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL];
    var layout = new DetailsLayout();
    for (var i = 0; i < numberFonts.size(); i++) {
        layout = detailsItems(dc, detailsId, value, numberFonts[i]);
        if (
            checkLayout(dc, layout.items, layout.messageBox) == null &&
            layout.messageBox[3] > dc.getHeight() / 4
        ) {
            return layout;
        }
    }
    return layout;
}

function detailsItems(
    dc as Dc,
    detailsId as Number,
    value as Number?,
    numberFont as Graphics.FontType
) as DetailsLayout {
    var layout = new DetailsLayout();
    var small = Graphics.FONT_XTINY;
    var cx = dc.getWidth() / 2;
    var cy = dc.getHeight() / 2;
    var isPm25 = detailsId == DETAILS_PM25;

    var unitText = " (" + UNIT_TEXT.substring(1, UNIT_TEXT.length()) + ")";
    var title = new TextItem(
        dc,
        (isPm25 ? "PM2.5" : "PM10") + unitText,
        small,
        Graphics.COLOR_LT_GRAY
    );
    // As high as the title fits, but not above the top tenth of the screen.
    var y = cy - fitHalfHeight(dc, title.width);
    y = y < dc.getHeight() / 10 ? dc.getHeight() / 10 : y;
    title.x = cx;
    title.y = y;
    layout.items.add(title);
    y += title.height;

    if (value != null) {
        var color = isPm25 ? getPollutionPM25ColorValue(value) : getPollutionPM10ColorValue(value);
        var number = new TextItem(dc, value.toString(), numberFont, readableOnBlack(color));
        number.x = cx;
        number.y = y;
        layout.items.add(number);
        y += number.height;
    }
    y += dc.getHeight() / 40;

    // The box below the reading with the largest area: on round screens a lower bottom edge
    // makes it taller but narrower.
    var lowest = dc.getHeight() - screenInset(dc);
    var top = safeHalfWidth(dc, y) - 2;
    var bottom = lowest;
    var halfWidth = 0;
    var bestArea = -1;
    var step = dc.getHeight() / 60 + 1;
    for (var b = y + step; b <= lowest; b += step) {
        var half = safeHalfWidth(dc, b) - 2;
        half = half < top ? half : top;
        var area = half * (b - y);
        if (half > 0 && area > bestArea) {
            bestArea = area;
            bottom = b;
            halfWidth = half;
        }
    }
    layout.messageBox = [cx - halfWidth, y, halfWidth * 2, bottom - y];
    return layout;
}

// --- Messages (main screen without readings) ------------------------------------------------

//! Hints under a message ("Tap to retry").
const HINT_COLOR = 0xaaaaaa;
//! The footer time of old data.
const STALE_COLOR = 0xffaa00;
//! The cyan of the pulse.eco logo.
const BRAND_COLOR = 0x21add0;

//! The main screen's messages (buildMainLines) as centered, word-wrapped rows: the first message
//! in the larger font of a pair, the rest (hints) in the smaller one. On round screens each row
//! wraps at the circle's width at that height.
function layoutMessages(dc as Dc, lines as Array<LineModel>) as Array<TextItem> {
    var fonts =
        [
            [Graphics.FONT_SMALL, Graphics.FONT_TINY],
            [Graphics.FONT_TINY, Graphics.FONT_XTINY],
            [Graphics.FONT_XTINY, Graphics.FONT_XTINY],
        ] as Array<Array<Graphics.FontType> >;
    var items = [] as Array<TextItem>;
    for (var i = 0; i < fonts.size(); i++) {
        items = messageItems(dc, lines, fonts[i][0], fonts[i][1]);
        if (checkLayout(dc, items, null) == null) {
            return items;
        }
    }
    return items;
}

//! Wrap the messages for a stack centered on the screen. The row widths depend on where the
//! stack sits, which depends on its height, so wrap again until the height settles.
function messageItems(
    dc as Dc,
    lines as Array<LineModel>,
    mainFont as Graphics.FontType,
    hintFont as Graphics.FontType
) as Array<TextItem> {
    var height = 0;
    var items = [] as Array<TextItem>;
    for (var pass = 0; pass < 4; pass++) {
        var top = (dc.getHeight() - height) / 2;
        items = wrapMessages(dc, lines, mainFont, hintFont, top);
        if (items.size() == 0) {
            return items;
        }
        var last = items[items.size() - 1];
        var newHeight = last.y + last.height - top;
        if (newHeight == height) {
            break;
        }
        height = newHeight;
    }
    return items;
}

function wrapMessages(
    dc as Dc,
    lines as Array<LineModel>,
    mainFont as Graphics.FontType,
    hintFont as Graphics.FontType,
    top as Number
) as Array<TextItem> {
    var items = [] as Array<TextItem>;
    var y = top;
    for (var k = 0; k < lines.size(); k++) {
        var font = k == 0 ? mainFont : hintFont;
        var color = lines[k].textColor;
        var rest = lines[k].text;
        if (k > 0) {
            y += dc.getFontHeight(hintFont) / 3;
        }
        while (rest != null && rest.length() > 0) {
            var rowHeight = dc.getFontHeight(font);
            var upper = safeHalfWidth(dc, y);
            var lower = safeHalfWidth(dc, y + rowHeight);
            var half = (upper < lower ? upper : lower) - 1;
            var parts = takeWords(dc, rest, font, half > 0 ? half * 2 : 1);
            var item = new TextItem(
                dc,
                parts[0],
                font,
                color != null ? color : Graphics.COLOR_WHITE
            );
            item.x = dc.getWidth() / 2;
            item.y = y;
            items.add(item);
            y += rowHeight;
            rest = parts[1];
        }
    }
    return items;
}

//! [row, rest]: the most whole words from the start of text that fit maxWidth, and what is left.
//! A first word wider than maxWidth is shortened (fitText) rather than split.
function takeWords(
    dc as Dc,
    text as String,
    font as Graphics.FontType,
    maxWidth as Number
) as Array<String> {
    var n = text.length();
    if (dc.getTextWidthInPixels(text, font) <= maxWidth) {
        return [text, ""];
    }
    var chars = text.toCharArray();
    var cut = -1;
    // The first word always goes on the row; each later word only while the row still fits.
    for (var i = 0; i < n; i++) {
        if (chars[i] != ' ') {
            continue;
        }
        if (cut >= 0 && dc.getTextWidthInPixels(text.substring(0, i) as String, font) > maxWidth) {
            break;
        }
        cut = i;
    }
    if (cut < 0) {
        return [fitText(dc, text, font, maxWidth), ""];
    }
    var row = text.substring(0, cut) as String;
    if (dc.getTextWidthInPixels(row, font) > maxWidth) {
        row = fitText(dc, row, font, maxWidth);
    }
    return [row, text.substring(cut + 1, n) as String];
}
