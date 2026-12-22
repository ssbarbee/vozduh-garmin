import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

//! Screen layouts as plain boxes, so tests can check them on every device class
//! (`scripts/ciq.sh test-devices`): a layout tries its largest fonts first and keeps the first
//! arrangement that `checkLayout` accepts.

//! Micro sign U+00B5 (Latin-1, in every watch font), not Greek mu.
const UNIT_TEXT = " µg/m3";

//! True on 1-bit watches (Instinct, Descent G1). monkey.jungle builds those with the (:mono) code.
(:glance, :color)
function isMonochrome() as Boolean {
    return false;
}

(:glance, :mono)
function isMonochrome() as Boolean {
    return true;
}

//! Whether to show toasts: they need API 3.4, and 1-bit watches get none, since the Instinct
//! Crossover crashes drawing any toast, with or without an icon ("Invalid Resource Specified").
function canShowToast() as Boolean {
    return !isMonochrome() && WatchUi has :showToast;
}

//! The color to draw `color` with: as is on color screens. 1-bit screens round every color to black
//! or white, so grays and dark level colors would vanish on the black background: white instead.
(:glance)
function displayColor(color as Number) as Number {
    if (isMonochrome() && color != Graphics.COLOR_BLACK && color != Graphics.COLOR_TRANSPARENT) {
        return Graphics.COLOR_WHITE;
    }
    return color;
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
        dc.setColor(displayColor(color), Graphics.COLOR_TRANSPARENT);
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
            displayColor(color).format("%06X")
        );
    }
}

//! The screen's shape, read once: getDeviceSettings() builds a large object on every call, and a
//! layout's fit checks ask for the shape a few hundred times.
var cachedScreenShape as Number? = null;

function screenShape() as Number {
    var shape = cachedScreenShape;
    if (shape == null) {
        shape = System.getDeviceSettings().screenShape as Number;
        cachedScreenShape = shape;
    }
    return shape;
}

function isRoundScreen() as Boolean {
    return !isOctagonScreen() && screenShape() != System.SCREEN_SHAPE_RECTANGLE;
}

//! Instinct-style screens: a square with three corners cut at 45 degrees and the subscreen in the
//! fourth. Only 1-bit watches have them, so only the (:mono) build checks.
(:color)
function isOctagonScreen() as Boolean {
    return false;
}

(:mono)
function isOctagonScreen() as Boolean {
    return screenShape() == System.SCREEN_SHAPE_SEMI_OCTAGON;
}

//! The corner cut of an octagon screen, inset included: points with x + y below it (from any
//! corner) are off the screen. Measured on the simulator skins: about 23% of the side.
function octagonCut(dc as Dc) as Number {
    var w = dc.getWidth();
    var h = dc.getHeight();
    return ((w < h ? w : h) * 23) / 100 + (screenInset(dc) * 3) / 2;
}

//! Width of the edge gauges on round screens.
function gaugePenWidth(dc as Dc) as Number {
    var w = dc.getWidth() / 36;
    return w < 3 ? 3 : w;
}

//! Edge gauges: round color screens only. On 1-bit screens the level words do their job.
function hasGauges() as Boolean {
    return isRoundScreen() && !isMonochrome();
}

//! How far text stays from the screen edge: clear of the gauges where there are any.
function screenInset(dc as Dc) as Number {
    if (hasGauges()) {
        return gaugePenWidth(dc) * 2 + 2;
    }
    return isOctagonScreen() ? dc.getWidth() / 20 : dc.getWidth() / 30;
}

//! [x, y, w, h] of the subscreen window (Instinct, Descent G1). It hides whatever the main screen
//! draws under it, so layouts keep clear of it. null on watches without one. Read once, like the
//! screen shape; callers must not change the array.
var subscreenRead as Boolean = false;
var cachedSubscreen as Array<Number>? = null;

function subscreenBox() as Array<Number>? {
    if (!subscreenRead) {
        subscreenRead = true;
        if (WatchUi has :getSubscreen) {
            var box = WatchUi.getSubscreen();
            if (box != null) {
                var x = box.x;
                var y = box.y;
                if (x != null && y != null) {
                    cachedSubscreen = [x, y, box.width, box.height];
                }
            }
        }
    }
    return cachedSubscreen;
}

//! The dark ring around the subscreen window, in pixels.
const SUBSCREEN_MARGIN = 3;

//! True if the box overlaps the subscreen or the ring around it.
function underSubscreen(
    sub as Array<Number>?,
    x as Number,
    y as Number,
    w as Number,
    h as Number
) as Boolean {
    if (sub == null) {
        return false;
    }
    return (
        x < sub[0] + sub[2] + SUBSCREEN_MARGIN &&
        x + w > sub[0] - SUBSCREEN_MARGIN &&
        y < sub[1] + sub[3] + SUBSCREEN_MARGIN &&
        y + h > sub[1] - SUBSCREEN_MARGIN
    );
}

//! The highest top for a box spanning [x, x + w] that keeps it below the subscreen, or `y` if it
//! doesn't reach under the subscreen at that height.
function belowSubscreen(
    sub as Array<Number>?,
    x as Number,
    y as Number,
    w as Number,
    h as Number
) as Number {
    if (!underSubscreen(sub, x, y, w, h)) {
        return y;
    }
    var clear = (sub as Array<Number>)[1] + (sub as Array<Number>)[3] + SUBSCREEN_MARGIN;
    return y > clear ? y : clear;
}

// --- Analog hands (Instinct Crossover) ------------------------------------------------------

//! [hub radius, half the hands' width] of the physical hands parked at 9:15 (parkHands), margin
//! included: they lie across the middle of the screen, a round hub at the center. null on watches
//! without hands. monkey.jungle builds the two Instinct Crossovers with the (:hands) code.
(:nohands)
function handsShape(dc as Dc) as Array<Number>? {
    return null;
}

(:hands)
function handsShape(dc as Dc) as Array<Number>? {
    // The simulator's device files: hub 20 px, hands 10 px each side of their axis on the
    // 176 px Crossover; 21 and 14 on the 390 px AMOLED.
    return dc.getWidth() < 300 ? [22, 12] : [24, 17];
}

//! Hold the hands at 9:15, the strip layouts keep clear (handsShape), whatever the watch would do
//! with them on an app's screen.
(:nohands)
function parkHands(view as WatchUi.View) as Void {}

(:hands)
function parkHands(view as WatchUi.View) as Void {
    if (view has :setClockHandPosition) {
        var parked = view.setClockHandPosition({
            :clockState => WatchUi.ANALOG_CLOCK_STATE_HOLDING,
            :hour => 270,
            :minute => 90,
        });
        DevLog.log("screen", "hands parked=" + parked);
    }
}

//! [top, bottom] of the strip the hands cover above and below a box spanning [x, x + w]: the
//! hands' width, and over the hub's width the hub.
function handsClearance(
    dc as Dc,
    hands as Array<Number>,
    x as Number,
    w as Number
) as Array<Number> {
    var cx = dc.getWidth() / 2;
    var cy = dc.getHeight() / 2;
    var dx = x > cx ? x - cx : x + w < cx ? cx - (x + w) : 0;
    var reach = hands[1];
    if (dx < hands[0]) {
        var hub = Math.sqrt(hands[0] * hands[0] - dx * dx).toNumber() + 1;
        reach = hub > reach ? hub : reach;
    }
    return [cy - reach, cy + reach];
}

//! True if the box reaches under the hands.
function underHands(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Boolean {
    var hands = handsShape(dc);
    if (hands == null) {
        return false;
    }
    var strip = handsClearance(dc, hands, x, w);
    return y < strip[1] && y + h > strip[0];
}

//! Under the hands, split a placed stack: the rows above some row end just above the hands, the
//! rest start just below them. Of the splits that fit (checkLayout), keeps the one that moves the
//! rows least; with none, leaves the stack as it was (checkLayout then rejects it).
function splitAroundHands(dc as Dc, items as Array<TextItem>) as Void {
    var hands = handsShape(dc);
    var n = items.size();
    if (hands == null || n == 0) {
        return;
    }
    var start = [] as Array<Number>;
    var strips = [] as Array<Array<Number> >;
    var touches = false;
    for (var i = 0; i < n; i++) {
        var item = items[i];
        var strip = handsClearance(dc, hands, item.x - item.width / 2, item.width);
        start.add(item.y);
        strips.add(strip);
        touches = touches || (item.y < strip[1] && item.y + item.height > strip[0]);
    }
    if (!touches) {
        return;
    }
    var best = null as Array<Number>?;
    var bestCost = 0;
    // Split before each row's top, or after the last row (all above).
    for (var s = 0; s <= n; s++) {
        var split = s < n ? start[s] : dc.getHeight() * 2;
        var up = dc.getHeight();
        var down = -dc.getHeight();
        var above = 0;
        for (var i = 0; i < n; i++) {
            if (start[i] < split) {
                var room = strips[i][0] - (start[i] + items[i].height);
                up = room < up ? room : up;
                above++;
            } else {
                var need = strips[i][1] - start[i];
                down = need > down ? need : down;
            }
        }
        var cost = (up < 0 ? -up : up) * above + (down < 0 ? -down : down) * (n - above);
        if (best != null && cost >= bestCost) {
            continue;
        }
        for (var i = 0; i < n; i++) {
            items[i].y = start[i] + (start[i] < split ? up : down);
        }
        if (checkLayout(dc, items) == null) {
            best = [split, up, down];
            bestCost = cost;
        }
    }
    for (var i = 0; i < n; i++) {
        var shift = best == null ? 0 : start[i] < best[0] ? best[1] : best[2];
        items[i].y = start[i] + shift;
    }
}

//! True if the point lies in the area text may use.
function insideSafeArea(dc as Dc, px as Number, py as Number) as Boolean {
    var w = dc.getWidth();
    var h = dc.getHeight();
    var inset = screenInset(dc);
    if (isOctagonScreen()) {
        var c = octagonCut(dc);
        return (
            px >= inset &&
            px <= w - inset &&
            py >= inset &&
            py <= h - inset &&
            px + py >= c &&
            px + (h - py) >= c &&
            w - px + (h - py) >= c &&
            w - px + py >= c
        );
    }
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
    if (isOctagonScreen()) {
        var h = dc.getHeight();
        if (y < inset || y > h - inset) {
            return 0;
        }
        var c = octagonCut(dc);
        var left = inset;
        left = c - y > left ? c - y : left;
        left = c - (h - y) > left ? c - (h - y) : left;
        return w / 2 - left > 0 ? w / 2 - left : 0;
    }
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

//! null when every item is inside the safe area, clear of the subscreen and the hands, and no two
//! items overlap, else what is wrong (in words with the item in debug builds).
function checkLayout(dc as Dc, items as Array<TextItem>) as String? {
    var sub = subscreenBox();
    for (var i = 0; i < items.size(); i++) {
        var a = items[i];
        if (!boxInside(dc, a.x - a.width / 2, a.y, a.width, a.height)) {
            return DevLog.ON ? "outside screen: " + a.toString() : "outside screen";
        }
        if (underSubscreen(sub, a.x - a.width / 2, a.y, a.width, a.height)) {
            return DevLog.ON ? "under the subscreen: " + a.toString() : "under the subscreen";
        }
        if (underHands(dc, a.x - a.width / 2, a.y, a.width, a.height)) {
            return DevLog.ON ? "under the hands: " + a.toString() : "under the hands";
        }
        for (var j = i + 1; j < items.size(); j++) {
            var b = items[j];
            var apart =
                a.x + a.width / 2 <= b.x - b.width / 2 ||
                b.x + b.width / 2 <= a.x - a.width / 2 ||
                a.y + a.height <= b.y ||
                b.y + b.height <= a.y;
            if (!apart) {
                return DevLog.ON ? "overlap: " + a.toString() + " and " + b.toString() : "overlap";
            }
        }
    }
    return null;
}

//! Distance from the screen center (vertically) at which a centered box of the given width just
//! fits inside the safe area; for rectangles, half the screen height.
function fitHalfHeight(dc as Dc, width as Number) as Number {
    var h = dc.getHeight();
    if (isOctagonScreen()) {
        // The row's left end (w/2 - half) must clear the corner cut: y >= cut - left end.
        var left = dc.getWidth() / 2 - (width / 2 + 1);
        var top = octagonCut(dc) - left;
        var inset = screenInset(dc);
        top = top < inset ? inset : top;
        var fromCenter = h / 2 - top - 1;
        return fromCenter > 0 ? fromCenter : 0;
    }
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
    // Rows that would reach under the subscreen push the stack down (narrow ones fit beside it).
    var sub = subscreenBox();
    for (var i = 0; i < items.size(); i++) {
        var item = items[i];
        var left = item.x - item.width / 2;
        var need = belowSubscreen(sub, left, y + item.y, item.width, item.height) - item.y;
        y = need > y ? need : y;
    }
    shiftItems(items, y);
    splitAroundHands(dc, items);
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
    //! A fetch is running: these are the last readings, about to be replaced.
    public var updating as Boolean = false;
    //! The last fetch failed, on a watch without toasts (ViewModel.updateFailed).
    public var updateFailed as Boolean = false;

    public function initialize() {}

    //! What the bottom row says about the data; empty when it is fresh.
    public function footer() as String {
        return updating
            ? "updating..."
            : stale
              ? STALE_TEXT
              : updateFailed
                ? UPDATE_FAILED_TEXT
                : "";
    }
}

//! null unless there is at least one PM reading to show (onboarding, errors and empty data are
//! messages, see buildMainLines). While loading it shows the last readings, marked updating.
//! @param now epoch seconds, to tell old data from fresh
function buildDashboardModel(
    viewModel as ViewModel,
    cityLabel as String,
    now as Number
) as DashboardModel? {
    if (viewModel.showOnboarding || viewModel.error.length() > 0) {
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
    model.updating = viewModel.loading;
    model.updateFailed = viewModel.updateFailed;
    return model;
}

//! "HH:MM" for data from today, "D Mon HH:MM" for older data (local time).
(:glance)
function dataTimeLabel(date as Number, now as Number) as String {
    var info = Gregorian.info(new Time.Moment(date), Time.FORMAT_MEDIUM);
    var today = Gregorian.info(new Time.Moment(now), Time.FORMAT_MEDIUM);
    var time = info.hour.format("%02d") + ":" + info.min.format("%02d");
    if (info.day == today.day && info.month.equals(today.month) && info.year == today.year) {
        return time;
    }
    return info.day + " " + info.month + " " + time;
}

//! "28 Sep" from a dated label ("28 Sep 23:59"); a time from today ("23:59") stays. Where the day
//! matters more than the minute and room is short: the stale footer and the glance.
(:glance)
function dayOrTime(label as String) as String {
    if (label.find(" ") != null && label.length() > 6) {
        return label.substring(0, label.length() - 6) as String;
    }
    return label;
}

//! The main screen's text, largest fonts that fit. When no number font fits, a compact version:
//! FONT_SMALL numbers and no gaps; the city is cut short before a font gets smaller.
function layoutDashboard(dc as Dc, model as DashboardModel) as Array<TextItem> {
    var numberFonts = [
        Graphics.FONT_NUMBER_MEDIUM,
        Graphics.FONT_NUMBER_MILD,
        Graphics.FONT_LARGE,
        Graphics.FONT_MEDIUM,
        Graphics.FONT_SMALL,
    ];
    var items = [] as Array<TextItem>;
    // After the number fonts, compact (no gaps), then compact with the temperature in the labels'
    // font (the Instinct Crossover, its rows split by the hands). Each first with the whole title,
    // then with the city cut short, before a smaller font. Fonts are chosen with the footer row,
    // so they stay when "updating..." turns into fresh data; fresh data then drops the empty row
    // and the stack re-centers, which gives the title more room.
    var fresh = model.footer().length() == 0;
    for (var i = 0; i < 2 * (numberFonts.size() + 2); i++) {
        var f = i / 2;
        var compact = f >= numberFonts.size();
        var numberFont = compact ? Graphics.FONT_SMALL : numberFonts[f];
        var temperatureFont =
            f < 2
                ? Graphics.FONT_SMALL
                : f <= numberFonts.size()
                  ? Graphics.FONT_TINY
                  : Graphics.FONT_XTINY;
        items = dashboardItems(dc, model, numberFont, temperatureFont, compact, i % 2 == 1, true);
        if (checkLayout(dc, items) == null) {
            for (var c = 0; fresh && c < 2; c++) {
                var lean = dashboardItems(
                    dc,
                    model,
                    numberFont,
                    temperatureFont,
                    compact,
                    c == 1,
                    false
                );
                if (checkLayout(dc, lean) == null) {
                    return lean;
                }
            }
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
    compact as Boolean,
    cutTitle as Boolean,
    footerRow as Boolean
) as Array<TextItem> {
    var small = Graphics.FONT_XTINY;
    var cx = dc.getWidth() / 2;
    var gap = compact ? 0 : dc.getHeight() / 50;
    var items = [] as Array<TextItem>;
    var y = 0;
    // Instinct-style screens: the city goes beside the subscreen and the temperature into it
    // (subscreenTemperature), so the rest of the stack fits below it.
    var sub = subscreenBox();

    // The title says where and when, like the glance: "Skopje 09:58" ("Skopje 28 Sep" for an
    // earlier day). With cutTitle it is placed as if it were short and then fitted to its row,
    // the city cut short and never the time, so a long name never costs the numbers a font size.
    var suffix = model.time.length() > 0 ? " " + dayOrTime(model.time) : "";
    var city = new TextItem(dc, model.city + suffix, small, Graphics.COLOR_LT_GRAY);
    var shortest = dc.getTextWidthInPixels("Abc." + suffix, small);
    if (cutTitle && city.width > shortest) {
        city.width = shortest;
    }
    city.x = cx;
    city.y = y;
    if (sub == null) {
        items.add(city);
        y += city.height + gap;
    }

    // One column per reported pollutant: label above the number.
    var labels = [] as Array<TextItem>;
    var numbers = [] as Array<TextItem>;
    var pm10 = model.pm10;
    if (pm10 != null) {
        labels.add(new TextItem(dc, "PM10", small, Graphics.COLOR_LT_GRAY));
        numbers.add(
            new TextItem(dc, pm10.toString(), numberFont, getPollutionPM10ColorValue(pm10))
        );
    }
    var pm25 = model.pm25;
    if (pm25 != null) {
        labels.add(new TextItem(dc, "PM2.5", small, Graphics.COLOR_LT_GRAY));
        numbers.add(
            new TextItem(dc, pm25.toString(), numberFont, getPollutionPM25ColorValue(pm25))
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
    // A lone column goes in the middle, except under the Instinct Crossover's hands: there it
    // keeps the left column's place, beside the hub, where it can reach lower.
    var lone = numbers.size() == 1 && handsShape(dc) == null;
    for (var i = 0; i < numbers.size(); i++) {
        var x = lone ? cx : i == 0 ? cx - offset : cx + offset;
        labels[i].x = x;
        labels[i].y = y;
        numbers[i].x = x;
        numbers[i].y = y + labels[i].height;
        items.add(labels[i]);
        items.add(numbers[i]);
    }
    y += labels[0].height + numbers[0].height;

    // The worse of the two levels in a word, in its color: color alone must not carry it (WCAG
    // 1.4.1, and red-green color blindness), and 1-bit screens have no colors. It takes the row
    // the unit had; the details title still names the unit.
    var worse = worseLevel(pm10, pm25);
    var level = new TextItem(dc, levelName(worse), small, levelColor(worse));
    level.x = cx;
    level.y = y;
    items.add(level);
    y += level.height + gap;

    var temperatureValue = model.temperature;
    if (temperatureValue != null && sub == null) {
        var temperature = new TextItem(
            dc,
            temperatureValue + "°C",
            temperatureFont,
            Graphics.COLOR_WHITE
        );
        temperature.x = cx;
        temperature.y = y;
        items.add(temperature);
        y += temperature.height + gap;
    }

    // The bottom row only tells the state of the data: "updating..." while a fetch runs, and on
    // old data (a failed fetch) "Outdated data" in amber, so it doesn't pass for current. After a
    // failed refresh of data still fresh, watches without toasts say "Update failed". Fresh data
    // has none (footerRow false). Laid out as wide as its widest text, so the numbers keep
    // their font when the response lands (layoutDashboard).
    var footer = new TextItem(
        dc,
        model.footer(),
        small,
        model.updating ? Graphics.COLOR_LT_GRAY : STALE_COLOR
    );
    var reserve = ["updating...", STALE_TEXT, UPDATE_FAILED_TEXT];
    for (var i = 0; i < reserve.size(); i++) {
        var width = dc.getTextWidthInPixels(reserve[i], small);
        footer.width = width > footer.width ? width : footer.width;
    }
    footer.x = cx;
    footer.y = y;
    if (footerRow) {
        items.add(footer);
        y += footer.height;
    } else {
        y -= gap;
    }

    placeStack(dc, items, y);
    if (sub == null && cutTitle) {
        var upper = safeHalfWidth(dc, city.y);
        var lower = safeHalfWidth(dc, city.y + city.height);
        var room = 2 * (upper < lower ? upper : lower) - 2;
        city.text = shortenToFit(dc, small, model.city, suffix, room);
        city.width = dc.getTextWidthInPixels(city.text, small);
    } else if (sub != null) {
        placeBesideSubscreen(dc, city, model.city, suffix, sub);
        // The stack starts below the city row (a narrow stack could otherwise rise beside it).
        var below = city.y + city.height;
        if (items[0].y < below) {
            shiftItems(items, below - items[0].y);
        }
        items.add(city);
    }
    return items;
}

//! Put a row left of the subscreen, vertically centered on it: name + suffix, the name shortened to
//! the room between the screen edge and the subscreen's ring.
function placeBesideSubscreen(
    dc as Dc,
    item as TextItem,
    name as String,
    suffix as String,
    sub as Array<Number>
) as Void {
    var y = sub[1] + (sub[3] - item.height) / 2;
    y = y < screenInset(dc) ? screenInset(dc) : y;
    var upper = safeHalfWidth(dc, y);
    var lower = safeHalfWidth(dc, y + item.height);
    var left = dc.getWidth() / 2 - (upper < lower ? upper : lower) + 1;
    var right = sub[0] - SUBSCREEN_MARGIN - 1;
    item.text = shortenToFit(dc, item.font, name, suffix, right - left);
    item.width = dc.getTextWidthInPixels(item.text, item.font);
    item.x = (left + right) / 2;
    item.y = y;
}

//! The temperature for the subscreen window ("-20°"), centered in it, in the largest font that
//! fits; null without a subscreen or a temperature.
function subscreenTemperature(dc as Dc, model as DashboardModel) as TextItem? {
    var sub = subscreenBox();
    var temperature = model.temperature;
    if (sub == null || temperature == null) {
        return null;
    }
    var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
    var item = new TextItem(dc, temperature + "°", Graphics.FONT_XTINY, Graphics.COLOR_WHITE);
    for (var i = 0; i < fonts.size(); i++) {
        item = new TextItem(dc, temperature + "°", fonts[i], Graphics.COLOR_WHITE);
        if (item.width <= (sub[2] * 3) / 4 && item.height <= sub[3]) {
            break;
        }
    }
    item.x = sub[0] + sub[2] / 2;
    item.y = sub[1] + (sub[3] - item.height) / 2;
    return item;
}

//! Edge gauges on round screens: PM10 fills up the left edge, PM2.5 the right, in proportion to
//! the top of their scale and in their level color.
function drawGauges(dc as Dc, model as DashboardModel) as Void {
    if (!hasGauges()) {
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
        dc.setColor(getPollutionPM10ColorValue(pm10), Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, radius, Graphics.ARC_CLOCKWISE, 240, 240 - fill);
    }
    var pm25 = model.pm25;
    if (pm25 != null) {
        var fill = gaugeDegrees(pm25, PM25_MAX_UPPER_BOUND);
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, radius, Graphics.ARC_COUNTER_CLOCKWISE, 300, 60);
        dc.setColor(getPollutionPM25ColorValue(pm25), Graphics.COLOR_TRANSPARENT);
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

//! The details screen: pollutant and unit, the reading, then the health message (detailsMessage)
//! word-wrapped under it, every word drawn. The message font matters most for reading on the
//! wrist, so the reading shrinks first: the largest message font that fits whole wins. Screens too
//! small for the whole message show its first sentence, the level ("Bad air quality.").
function layoutDetails(dc as Dc, detailsId as Number, value as Number?) as Array<TextItem> {
    var message = detailsMessage(detailsId, value);
    var items = detailsLayoutFor(dc, detailsId, value, message);
    if (items == null) {
        items = detailsLayoutFor(dc, detailsId, value, firstSentence(message));
    }
    if (items == null) {
        items = detailsItems(
            dc,
            detailsId,
            value,
            Graphics.FONT_SMALL,
            firstSentence(message),
            Graphics.FONT_XTINY
        );
    }
    return items;
}

//! The first details layout that fits with every word of message, or null.
function detailsLayoutFor(
    dc as Dc,
    detailsId as Number,
    value as Number?,
    message as String
) as Array<TextItem>? {
    var messageFonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
    var numberFonts = [Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL];
    var items = [] as Array<TextItem>;
    for (var m = 0; m < messageFonts.size(); m++) {
        for (var n = 0; n < numberFonts.size(); n++) {
            items = detailsItems(dc, detailsId, value, numberFonts[n], message, messageFonts[m]);
            var rowsFrom = value != null ? 2 : 1;
            if (joinRows(items, rowsFrom).equals(message) && checkLayout(dc, items) == null) {
                return items;
            }
        }
    }
    return null;
}

//! Text up to and including its first ". " or "! " ("Bad air quality."), or all of it.
function firstSentence(text as String) as String {
    var dot = text.find(". ");
    var bang = text.find("! ");
    var end = dot == null ? bang : bang == null ? dot : dot < bang ? dot : bang;
    return end == null ? text : text.substring(0, end + 1) as String;
}

//! The text of items[from..], one space between rows: what a wrapped message reads as.
function joinRows(items as Array<TextItem>, from as Number) as String {
    var text = "";
    for (var i = from; i < items.size(); i++) {
        text += (i > from ? " " : "") + items[i].text;
    }
    return text;
}

function detailsItems(
    dc as Dc,
    detailsId as Number,
    value as Number?,
    numberFont as Graphics.FontType,
    message as String,
    messageFont as Graphics.FontType
) as Array<TextItem> {
    var items = [] as Array<TextItem>;
    var cx = dc.getWidth() / 2;
    var cy = dc.getHeight() / 2;
    var isPm25 = detailsId == DETAILS_PM25;

    var unitText = " (" + UNIT_TEXT.substring(1, UNIT_TEXT.length()) + ")";
    var title = new TextItem(
        dc,
        (isPm25 ? "PM2.5" : "PM10") + unitText,
        Graphics.FONT_XTINY,
        Graphics.COLOR_LT_GRAY
    );
    // As high as the title fits, but not above the top tenth of the screen.
    var y = cy - fitHalfHeight(dc, title.width);
    y = y < dc.getHeight() / 10 ? dc.getHeight() / 10 : y;
    y = belowSubscreen(subscreenBox(), cx - title.width / 2, y, title.width, title.height);
    title.x = cx;
    title.y = y;
    items.add(title);
    y += title.height;

    if (value != null) {
        var color = isPm25 ? getPollutionPM25ColorValue(value) : getPollutionPM10ColorValue(value);
        var number = new TextItem(dc, value.toString(), numberFont, color);
        number.x = cx;
        number.y = y;
        items.add(number);
        y += number.height;
    }
    y += dc.getHeight() / 40;

    // Each row wraps at the screen's width at its height (wrapMessages).
    items.addAll(wrapMessages(dc, [new LineModel({ :text => message })], messageFont, y));
    return items;
}

// --- Messages (main screen without readings) ------------------------------------------------

//! Hints under a message ("Tap to retry").
const HINT_COLOR = 0xaaaaaa;
//! The footer of old data (a failed fetch): the words, and their color.
const STALE_TEXT = "Outdated data";
//! The footer after a failed refresh of data still fresh, where there are no toasts.
const UPDATE_FAILED_TEXT = "Update failed";
const STALE_COLOR = 0xffaa00;
//! The app's color: the mint of its icon (and of level "Good", which never shares its screen).
const BRAND_COLOR = 0x00ffaa;

//! The main screen's messages (buildMainLines) as centered, word-wrapped rows: the first message
//! that isn't a header in the larger font of a pair, the rest (header, hints) in the smaller
//! one. On round screens each row wraps at the circle's width at that height.
function layoutMessages(dc as Dc, lines as Array<LineModel>) as Array<TextItem> {
    var fonts =
        [
            [Graphics.FONT_SMALL, Graphics.FONT_TINY],
            [Graphics.FONT_TINY, Graphics.FONT_XTINY],
            [Graphics.FONT_XTINY, Graphics.FONT_XTINY],
        ] as Array<Array<Graphics.FontType> >;
    // A layout must show every word whole: takeWords shortens a word wider than its row ("Ra."
    // on a round screen's narrow top row), and a smaller font is better than that.
    var whole = "";
    for (var k = 0; k < lines.size(); k++) {
        var text = lines[k].text;
        if (text != null && text.length() > 0) {
            whole += (whole.length() > 0 ? " " : "") + text;
        }
    }
    var items = [] as Array<TextItem>;
    for (var i = 0; i < fonts.size(); i++) {
        items = messageItems(dc, lines, fonts[i][0], fonts[i][1]);
        if (checkLayout(dc, items) == null && joinRows(items, 0).equals(whole)) {
            return items;
        }
    }
    // Small Instinct screens: the hint goes first (Start still does what it said), then the
    // header.
    if (lines.size() > 1) {
        if (lines.size() == 2 && lines[0].isHeader) {
            return layoutMessages(dc, lines.slice(1, 2) as Array<LineModel>);
        }
        return layoutMessages(dc, lines.slice(0, lines.size() - 1) as Array<LineModel>);
    }
    return items;
}

//! Wrap the messages for a stack centered on the screen. Under the Instinct Crossover's hands, the
//! lines split around them instead: the message above, the hint below (messagesAroundHands).
function messageItems(
    dc as Dc,
    lines as Array<LineModel>,
    mainFont as Graphics.FontType,
    hintFont as Graphics.FontType
) as Array<TextItem> {
    var main = lines.size() > 0 && lines[0].isHeader ? 1 : 0;
    var fonts = [] as Array<Graphics.FontType>;
    for (var k = 0; k < lines.size(); k++) {
        fonts.add(k == main ? mainFont : hintFont);
    }
    var gap = dc.getFontHeight(hintFont) / 3;
    var hands = handsShape(dc);
    if (hands != null) {
        return messagesAroundHands(dc, hands, lines, fonts, gap);
    }
    return wrapBlock(dc, lines, fonts, gap, null);
}

//! Wrap lines as one block, centered on the screen (`bottom` null) or ending at `bottom`. The row
//! widths depend on where the block sits, which depends on its height, so wrap again until the
//! height settles.
function wrapBlock(
    dc as Dc,
    lines as Array<LineModel>,
    fonts as Array<Graphics.FontType>,
    gap as Number,
    bottom as Number?
) as Array<TextItem> {
    var height = 0;
    var items = [] as Array<TextItem>;
    for (var pass = 0; pass < 4; pass++) {
        var top = bottom == null ? (dc.getHeight() - height) / 2 : bottom - height;
        items = wrapLines(dc, lines, fonts, gap, top);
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

//! The lines in two blocks, one ending above the hands and one starting below them: the hint
//! alone below first, then fewer lines above, then all above, then all below. The first that
//! fits (checkLayout), else the last tried.
function messagesAroundHands(
    dc as Dc,
    hands as Array<Number>,
    lines as Array<LineModel>,
    fonts as Array<Graphics.FontType>,
    gap as Number
) as Array<TextItem> {
    var n = lines.size();
    var strip = handsClearance(dc, hands, 0, dc.getWidth());
    var items = [] as Array<TextItem>;
    for (var i = 0; i <= n; i++) {
        // Lines above the hands: n - 1 down to 1, then n, then 0.
        var k = i < n - 1 ? n - 1 - i : i == n - 1 ? n : 0;
        items = wrapBlock(
            dc,
            lines.slice(0, k) as Array<LineModel>,
            fonts.slice(0, k) as Array<Graphics.FontType>,
            gap,
            strip[0]
        );
        items.addAll(
            wrapLines(
                dc,
                lines.slice(k, n) as Array<LineModel>,
                fonts.slice(k, n) as Array<Graphics.FontType>,
                gap,
                strip[1]
            )
        );
        if (checkLayout(dc, items) == null) {
            return items;
        }
    }
    return items;
}

//! One font for every line (the details pages).
function wrapMessages(
    dc as Dc,
    lines as Array<LineModel>,
    font as Graphics.FontType,
    top as Number
) as Array<TextItem> {
    var fonts = [] as Array<Graphics.FontType>;
    for (var k = 0; k < lines.size(); k++) {
        fonts.add(font);
    }
    return wrapLines(dc, lines, fonts, dc.getFontHeight(font) / 3, top);
}

//! Word-wrap lines from `top` down, each row as wide as the safe area at its height, with `gap`
//! between lines. Rows go below the subscreen when there's too little room beside it, and below
//! the hands rather than under them.
function wrapLines(
    dc as Dc,
    lines as Array<LineModel>,
    fonts as Array<Graphics.FontType>,
    gap as Number,
    top as Number
) as Array<TextItem> {
    var items = [] as Array<TextItem>;
    var sub = subscreenBox();
    var hands = handsShape(dc);
    var y = top;
    for (var k = 0; k < lines.size(); k++) {
        var font = fonts[k];
        var color = lines[k].textColor;
        var rest = lines[k].text;
        if (k > 0) {
            y += gap;
        }
        while (rest != null && rest.length() > 0) {
            var rowHeight = dc.getFontHeight(font);
            if (hands != null) {
                var strip = handsClearance(dc, hands, 0, dc.getWidth());
                if (y < strip[1] && y + rowHeight > strip[0]) {
                    y = strip[1];
                }
            }
            var upper = safeHalfWidth(dc, y);
            var lower = safeHalfWidth(dc, y + rowHeight);
            var half = (upper < lower ? upper : lower) - 1;
            // Beside the subscreen a centered row must end before it; if that leaves too little
            // room, the row goes below it.
            if (sub != null && underSubscreen(sub, 0, y, dc.getWidth(), rowHeight)) {
                var beside = sub[0] - dc.getWidth() / 2 - SUBSCREEN_MARGIN - 1;
                if (beside < dc.getWidth() / 6) {
                    y = sub[1] + sub[3] + SUBSCREEN_MARGIN;
                    continue;
                }
                half = half < beside ? half : beside;
            }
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
    var before = -1;
    // The first word always goes on the row; each later word only while the row still fits.
    for (var i = 0; i < n; i++) {
        if (chars[i] != ' ') {
            continue;
        }
        if (cut >= 0 && dc.getTextWidthInPixels(text.substring(0, i) as String, font) > maxWidth) {
            break;
        }
        before = cut;
        cut = i;
    }
    // No lone last word ("No readings right / now"): the row's last word goes down with it when
    // the two fit a row and this row stays the wider one ("No / phone connection" is worse).
    if (before >= 0 && (text.substring(cut + 1, n) as String).find(" ") == null) {
        var down = dc.getTextWidthInPixels(text.substring(before + 1, n) as String, font);
        var stays = dc.getTextWidthInPixels(text.substring(0, before) as String, font);
        if (down <= maxWidth && stays >= down) {
            cut = before;
        }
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
