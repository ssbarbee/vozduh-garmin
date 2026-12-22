import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

// Layout tests run on the simulated device (CIQ_DEVICE), so they check that device's fonts and
// screen shape. `scripts/ciq.sh test-devices` runs them on one device of every size class.

(:test)
function colors_displayColorKeepsTextVisible(logger as Test.Logger) as Boolean {
    // On 1-bit screens anything but black draws white (grays would round to black); else as is.
    Test.assertEqual(isMonochrome() ? Graphics.COLOR_WHITE : 0x555555, displayColor(0x555555));
    Test.assertEqual(isMonochrome() ? Graphics.COLOR_WHITE : 0x00c800, displayColor(0x00c800));
    Test.assertEqual(Graphics.COLOR_BLACK, displayColor(Graphics.COLOR_BLACK));
    return true;
}

(:test)
function dashboard_modelFromViewModel(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "46", "76", "7", "66", "984", "57");
    var vm = new ViewModel(false, false, "", new OverallModel("skopje", values), 1797689613);
    var model = buildDashboardModel(vm, "Skopje", 1797689613);
    Test.assert(model != null);
    Test.assertEqual("Skopje", model.city);
    Test.assertEqual(76, model.pm10);
    Test.assertEqual(46, model.pm25);
    Test.assertEqual(7, model.temperature);
    Test.assertEqual(5, model.time.length());
    return true;
}

(:test)
function dashboard_marksOldData(logger as Test.Logger) as Boolean {
    var now = 1797689613;
    var values = new OverallValuesModel("N/A", "N/A", "46", "76", "7", "66", "984", "57");
    var fresh = new ViewModel(false, false, "", new OverallModel("skopje", values), now - 60);
    var old = new ViewModel(false, false, "", new OverallModel("skopje", values), now - 3600);
    Test.assert(!buildDashboardModel(fresh, "Skopje", now).stale);
    Test.assert(buildDashboardModel(old, "Skopje", now).stale);
    // A failed refresh of readings still fresh, on a watch without toasts.
    Test.assertEqual("", buildDashboardModel(fresh, "Skopje", now).footer());
    fresh.updateFailed = true;
    Test.assertEqual(UPDATE_FAILED_TEXT, buildDashboardModel(fresh, "Skopje", now).footer());
    return true;
}

(:test)
function dashboard_timeLabelAddsTheDateForOlderData(logger as Test.Logger) as Boolean {
    var now = 1797689613;
    var then = now - 2 * 24 * 3600;
    Test.assertEqual(5, dataTimeLabel(now, now).length());
    var older = dataTimeLabel(then, now);
    logger.debug("two days old: '" + older + "'");
    Test.assert(older.length() > 5);
    Test.assertEqual(
        dataTimeLabel(then, then),
        older.substring(older.length() - 5, older.length())
    );
    return true;
}

(:test)
function dashboard_noModelWithoutReadings(logger as Test.Logger) as Boolean {
    Test.assert(
        buildDashboardModel(new ViewModel(true, false, "", null, null), "Skopje", 1797689613) ==
            null
    );
    Test.assert(
        buildDashboardModel(new ViewModel(false, true, "", null, null), "Skopje", 1797689613) ==
            null
    );
    var none = new OverallValuesModel("N/A", "N/A", "N/A", "N/A", "12", "", "", "");
    Test.assert(
        buildDashboardModel(
            new ViewModel(false, false, "", new OverallModel("x", none), 5),
            "X",
            1797689613
        ) == null
    );
    return true;
}

//! API 4+ watches only have createBufferedBitmap; older ones only the constructor. Strict lint on
//! pre-4.0 devices flags the guarded createBufferedBitmap branch; ciq.sh allows that one error.
function testScreenDc() as Dc {
    var settings = System.getDeviceSettings();
    var options = { :width => settings.screenWidth, :height => settings.screenHeight };
    if (Graphics has :createBufferedBitmap) {
        return (Graphics.createBufferedBitmap(options).get() as Graphics.BufferedBitmap).getDc();
    }
    return (new Graphics.BufferedBitmap(options)).getDc();
}

function worstCaseDashboard() as DashboardModel {
    var model = new DashboardModel();
    model.city = "Ramnicu Valcea";
    model.pm10 = 888;
    model.pm25 = 888;
    model.temperature = -20;
    model.time = "23:59";
    return model;
}

//! The first item whose text contains part, or null.
function findItem(items as Array<TextItem>, part as String) as TextItem? {
    for (var i = 0; i < items.size(); i++) {
        if (items[i].text.find(part) != null) {
            return items[i];
        }
    }
    return null;
}

(:test)
function dashboard_titleHasTheTimeAndTheFooterIsEmpty(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var model = worstCaseDashboard();
    model.city = "Skopje";
    model.pm10 = 45;
    model.pm25 = 30;
    model.time = "09:58";
    var items = layoutDashboard(dc, model);
    var title = findItem(items, " 09:58");
    Test.assertMessage(title != null, "no title");
    if (title != null) {
        // The whole name where it fits; beside an Instinct's subscreen it may be cut.
        Test.assertEqual(0, title.text.find("Sk"));
        if (subscreenBox() == null) {
            Test.assertEqual("Skopje 09:58", title.text);
        }
    }
    Test.assert(findItem(items, "pulse.eco") == null);
    // A long name is cut short, never the time.
    model.city = "Makedonski Brod Makedonski Brod";
    var long = layoutDashboard(dc, model);
    var cut = findItem(long, " 09:58");
    Test.assertMessage(cut != null, "no long title");
    if (cut != null) {
        Test.assertEqual(0, cut.text.find("M"));
    }
    var problem = checkLayout(dc, long);
    Test.assertMessage(problem == null, problem == null ? "" : problem);
    return true;
}

(:test)
function dashboard_updatingKeepsReadings(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "46", "76", "7", "66", "984", "57");
    var vm = new ViewModel(true, false, "", new OverallModel("skopje", values), 1797689613);
    var model = buildDashboardModel(vm, "Skopje", 1797689613 + 3600);
    Test.assert(model != null);
    if (model != null) {
        Test.assert(model.updating);
        Test.assertEqual(76, model.pm10);
        var dc = testScreenDc();
        var items = layoutDashboard(dc, model);
        var footer = items[items.size() - 1];
        for (var i = 0; i < items.size(); i++) {
            if (items[i].text.equals("updating...")) {
                footer = items[i];
            }
        }
        Test.assertEqual("updating...", footer.text);
        Test.assertEqual(Graphics.COLOR_LT_GRAY, footer.color);
        var problem = checkLayout(dc, items);
        Test.assertMessage(problem == null, problem == null ? "" : problem);
        // When the response lands, the numbers keep their font (the empty footer row goes, and the
        // stack re-centers).
        vm.loading = false;
        vm.cachedDate = 1797689613 + 3600;
        var fresh = buildDashboardModel(vm, "Skopje", 1797689613 + 3600);
        if (fresh != null) {
            var after = layoutDashboard(dc, fresh);
            Test.assertEqual(items.size() - 1, after.size());
            Test.assert(findItem(after, "updating") == null);
            var before = findItem(items, "76");
            var landed = findItem(after, "76");
            Test.assert(before != null && landed != null);
            if (before != null && landed != null) {
                Test.assertEqual(before.font, landed.font);
            }
            var problem2 = checkLayout(dc, after);
            Test.assertMessage(problem2 == null, problem2 == null ? "" : problem2);
        }
    }
    return true;
}

(:test)
function layout_dashboardFitsScreen(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var items = layoutDashboard(dc, worstCaseDashboard());
    var problem = checkLayout(dc, items);
    var numberHeight = 0;
    for (var i = 0; i < items.size(); i++) {
        if (items[i].text.equals("888")) {
            numberHeight = items[i].height;
        }
    }
    var sub = subscreenBox();
    logger.debug(
        (isMonochrome() ? "mono " : "") +
            (sub != null ? "subscreen=" + sub.toString() + " " : "") +
            System.getDeviceSettings().partNumber +
            " " +
            dc.getWidth() +
            "x" +
            dc.getHeight() +
            ": " +
            (problem == null ? "ok" : problem) +
            " number=" +
            numberHeight +
            "px (largest tried: " +
            dc.getFontHeight(Graphics.FONT_NUMBER_MEDIUM) +
            "px)"
    );
    Test.assertMessage(problem == null, problem == null ? "" : problem);

    var onePollutant = worstCaseDashboard();
    onePollutant.pm25 = null;
    onePollutant.temperature = null;
    var problem2 = checkLayout(dc, layoutDashboard(dc, onePollutant));
    Test.assertMessage(problem2 == null, problem2 == null ? "" : problem2);
    // The subscreen (Instinct) shows the temperature, inside its window.
    var inSubscreen = subscreenTemperature(dc, worstCaseDashboard());
    var box = subscreenBox();
    Test.assertEqual(box != null, inSubscreen != null);
    if (box != null && inSubscreen != null) {
        Test.assertEqual("-20°", inSubscreen.text);
        Test.assert(inSubscreen.width <= box[2] && inSubscreen.height <= box[3]);
    }
    // Every screen says the level in a word, in the level's color (white on 1-bit screens).
    var level = null as TextItem?;
    for (var i = 0; i < items.size(); i++) {
        if (items[i].text.equals("Hazardous")) {
            level = items[i];
        }
    }
    Test.assertMessage(level != null, "no level word");
    if (level != null) {
        Test.assertEqual(levelColor(4), level.color);
    }
    // Old data says so in words, in amber, and the title says when it is from: the date if it
    // is from an earlier day, else the time.
    var stale = worstCaseDashboard();
    stale.stale = true;
    stale.time = "28 Sep 23:59";
    var staleItems = layoutDashboard(dc, stale);
    var problem3 = checkLayout(dc, staleItems);
    Test.assertMessage(problem3 == null, problem3 == null ? "" : "stale: " + problem3);
    Test.assertMessage(findItem(staleItems, " 28 Sep") != null, "no date in the title");
    var footer = findItem(staleItems, STALE_TEXT);
    Test.assertMessage(footer != null, "no stale footer");
    if (footer != null) {
        Test.assertEqual(STALE_TEXT, footer.text);
        Test.assertEqual(STALE_COLOR, footer.color);
    }
    // A failed refresh of data still fresh, on a watch without toasts.
    var failed = worstCaseDashboard();
    failed.updateFailed = true;
    var failedItems = layoutDashboard(dc, failed);
    var failedProblem = checkLayout(dc, failedItems);
    Test.assertMessage(
        failedProblem == null,
        failedProblem == null ? "" : "failed: " + failedProblem
    );
    var failedFooter = findItem(failedItems, UPDATE_FAILED_TEXT);
    Test.assertMessage(failedFooter != null, "no failed footer");
    if (failedFooter != null) {
        Test.assertEqual(STALE_COLOR, failedFooter.color);
    }
    // Older data says so first; a running fetch before both.
    failed.stale = true;
    Test.assertEqual(STALE_TEXT, failed.footer());
    failed.updating = true;
    Test.assertEqual("updating...", failed.footer());
    // Same day: the time in the title.
    stale.time = "23:59";
    var today = layoutDashboard(dc, stale);
    Test.assert(findItem(today, " 23:59") != null);
    Test.assert(findItem(today, STALE_TEXT) != null);
    var problem4 = checkLayout(dc, today);
    Test.assertMessage(problem4 == null, problem4 == null ? "" : "stale today: " + problem4);
    return true;
}

//! The widest reading of each level (a reading on a bound belongs to the lower level), then none.
function detailsWorstCases(detailsId as Number) as Array<Number?> {
    return (
        (
            detailsId == DETAILS_PM10
                ? [
                      PM10_GOOD_AIR_QUALITY_UPPER_BOUND,
                      PM10_MODERATE_AIR_QUALITY_UPPER_BOUND,
                      PM10_BAD_AIR_QUALITY_UPPER_BOUND,
                      PM10_VERY_BAD_AIR_QUALITY_UPPER_BOUND,
                      888,
                      null,
                  ]
                : [
                      PM25_GOOD_AIR_QUALITY_UPPER_BOUND,
                      PM25_MODERATE_AIR_QUALITY_UPPER_BOUND,
                      PM25_BAD_AIR_QUALITY_UPPER_BOUND,
                      PM25_VERY_BAD_AIR_QUALITY_UPPER_BOUND,
                      888,
                      null,
                  ]
        ) as Array<Number?>
    );
}

(:test)
function layout_detailsShowTheWholeMessage(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var pages = [DETAILS_PM10, DETAILS_PM25] as Array<Number>;
    var fontNames = ["SMALL", "TINY", "XTINY"] as Array<String>;
    var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Number>;
    for (var p = 0; p < pages.size(); p++) {
        var values = detailsWorstCases(pages[p]);
        for (var v = 0; v < values.size(); v++) {
            var value = values[v];
            var items = layoutDetails(dc, pages[p], value);
            var rowsFrom = value != null ? 2 : 1;
            var last = items[items.size() - 1];
            var font = fonts.indexOf(last.font);
            logger.debug(
                "details " +
                    dc.getWidth() +
                    "x" +
                    dc.getHeight() +
                    " page=" +
                    pages[p] +
                    " value=" +
                    value +
                    ": " +
                    (items.size() - rowsFrom) +
                    " rows " +
                    (font >= 0 ? fontNames[font] : last.font.toString()) +
                    ", bottom " +
                    (last.y + last.height)
            );
            var problem = checkLayout(dc, items);
            Test.assertMessage(problem == null, problem == null ? "" : problem);
            // Every word, readable: screens of 240 px and more show the whole message above the
            // smallest font; smaller ones may show only its first sentence, the level.
            var message = detailsMessage(pages[p], value);
            var drawn = joinRows(items, rowsFrom);
            if (dc.getHeight() >= 240) {
                Test.assertEqual(message, drawn);
                Test.assertMessage(last.font != Graphics.FONT_XTINY, "message in FONT_XTINY");
            } else if (!drawn.equals(message)) {
                Test.assertEqual(firstSentence(message), drawn);
            }
        }
    }
    return true;
}

//! Every word of the header, the message and the hint is drawn. Only octagon (Instinct) screens
//! may leave the hint, then the header, out to make room.
function assertMessageDrawn(
    header as String,
    message as String,
    hint as String,
    drawn as String
) as Void {
    if (isOctagonScreen() && (drawn.equals(header + message) || drawn.equals(message))) {
        return;
    }
    Test.assertEqual(header + message + hint, drawn);
}

//! The longest error the main screen shows, with the longest hint.
function worstCaseMessages() as Array<LineModel> {
    return [
        new LineModel({ :text => "pulse.eco is busy, try later" }),
        new LineModel({ :text => startHint(false, "pick a city"), :textColor => HINT_COLOR }),
    ];
}

(:test)
function layout_noReadingsFitsScreen(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var values = new OverallValuesModel(null, null, null, null, null, null, null, null);
    var vm = new ViewModel(false, false, "", new OverallModel("ramnicu-valcea", values), 5);
    var items = layoutMessages(dc, buildMainLines(vm, "Ramnicu Valcea", false));
    var problem = checkLayout(dc, items);
    logger.debug("no readings: " + (problem == null ? "ok" : problem) + " rows=" + items.size());
    Test.assertMessage(problem == null, problem == null ? "" : problem);
    var drawn = "";
    for (var i = 0; i < items.size(); i++) {
        drawn += items[i].text + " ";
    }
    logger.debug("drawn: '" + drawn + "'");
    assertMessageDrawn(
        "Ramnicu Valcea ",
        "No readings right now ",
        startHint(false, "retry") + " ",
        drawn
    );
    return true;
}

(:test)
function layout_messagesFitScreen(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var items = layoutMessages(dc, worstCaseMessages());
    var problem = checkLayout(dc, items);
    logger.debug(
        "messages " +
            dc.getWidth() +
            "x" +
            dc.getHeight() +
            ": " +
            (problem == null ? "ok" : problem) +
            " rows=" +
            items.size() +
            " first=" +
            (items.size() > 0 ? items[0].toString() : "-")
    );
    Test.assertMessage(problem == null, problem == null ? "" : problem);
    // Nothing shortened: every word of every message is drawn.
    var drawn = "";
    for (var i = 0; i < items.size(); i++) {
        drawn += items[i].text + " ";
    }
    assertMessageDrawn(
        "",
        "pulse.eco is busy, try later ",
        startHint(false, "pick a city") + " ",
        drawn
    );
    return true;
}

(:test)
function layout_wrapsWholeWords(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var font = Graphics.FONT_XTINY;
    var width = dc.getTextWidthInPixels("Press Start", font);
    var parts = takeWords(dc, "Press Start to retry", font, width);
    Test.assertEqual("Press Start", parts[0]);
    Test.assertEqual("to retry", parts[1]);
    // No lone last word: "right" goes down with "now".
    width = dc.getTextWidthInPixels("No readings right", font);
    parts = takeWords(dc, "No readings right now", font, width);
    Test.assertEqual("No readings", parts[0]);
    Test.assertEqual("right now", parts[1]);
    // ...but not when that leaves this row the shorter one.
    width = dc.getTextWidthInPixels("No phone connectio", font);
    parts = takeWords(dc, "No phone connection", font, width);
    Test.assertEqual("No phone", parts[0]);
    Test.assertEqual("connection", parts[1]);
    parts = takeWords(dc, "Unbreakable", font, 1);
    Test.assertEqual("", parts[1]);
    Test.assertEqual(0, layoutMessages(dc, [] as Array<LineModel>).size());
    return true;
}

(:test)
function layout_screensDrawWithoutErrors(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var model = worstCaseDashboard();
    drawGauges(dc, model);
    var items = layoutDashboard(dc, model);
    for (var i = 0; i < items.size(); i++) {
        items[i].draw(dc);
    }
    var details = layoutDetails(dc, DETAILS_PM10, 75);
    for (var i = 0; i < details.size(); i++) {
        details[i].draw(dc);
    }
    var messages = layoutMessages(dc, worstCaseMessages());
    for (var i = 0; i < messages.size(); i++) {
        messages[i].draw(dc);
    }
    var values = new OverallValuesModel("N/A", "N/A", "46", "76", "7", "66", "984", "57");
    var vm = new ViewModel(false, false, "", new OverallModel("skopje", values), 1797689613);
    Test.assert(buildDashboardModel(vm, cityName("skopje"), 1797689613) != null);
    return true;
}

//! Two rows above the hands keep the larger font: the search for their place starts lower and
//! passes the top of the screen on its way ("Connection timed out" shrank to one tiny row).
(:test)
function layout_messagesAboveTheHandsKeepTheirFont(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var hands = handsShape(dc);
    if (hands == null || !isMonochrome()) {
        return true;
    }
    var vm = new ViewModel(false, false, errorCodeMessage(-2), null, null);
    var items = layoutMessages(dc, buildMainLines(vm, "Skopje", false));
    Test.assert(checkLayout(dc, items) == null);
    Test.assertEqual(3, items.size());
    Test.assertEqual("Connection", items[0].text);
    Test.assertEqual("timed out", items[1].text);
    Test.assertEqual(dc.getFontHeight(Graphics.FONT_SMALL), dc.getFontHeight(items[0].font));
    return true;
}

//! The ring around an Instinct's small window covers more of the screen than the window's box: on
//! the Instinct 2 (window 62 px wide from x 113) a circle of 44 px around its center (144, 31).
(:test)
function layout_subscreenRingCoversACircle(logger as Test.Logger) as Boolean {
    var sub = [113, 0, 62, 62] as Array<Number>;
    // The title "Sk. 22:40" and "PM2.5", as drawn before the ring was measured: both cut by it.
    Test.assert(underSubscreen(sub, 37, 19, 69, 23));
    Test.assert(underSubscreen(sub, 100, 65, 47, 23));
    // Clear of it: left of the circle, below it, and in the corner its box would cover.
    Test.assert(!underSubscreen(sub, 31, 19, 69, 23));
    Test.assert(!underSubscreen(sub, 100, 75, 47, 23));
    Test.assert(!underSubscreen(sub, 60, 66, 50, 23));
    Test.assertEqual(75, belowSubscreen(sub, 100, 65, 47, 23));
    Test.assertEqual(65, belowSubscreen(sub, 10, 65, 40, 23));
    Test.assert(!underSubscreen(null, 100, 65, 47, 23));
    // belowSubscreen gives the first clear row, whatever the box's right edge.
    for (var right = 90; right < 170; right += 7) {
        var y = belowSubscreen(sub, right - 40, 31, 40, 23);
        Test.assert(!underSubscreen(sub, right - 40, y, 40, 23));
        Test.assert(y == 31 || underSubscreen(sub, right - 40, y - 1, 40, 23));
    }
    return true;
}

//! DashboardSearch.tooTall skips a try without laying it out: only ever one that can't fit.
(:test)
function layout_skippedDashboardTriesNeverFit(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var noTemperature = worstCaseDashboard();
    noTemperature.temperature = null;
    var models = [worstCaseDashboard(), noTemperature] as Array<DashboardModel>;
    for (var m = 0; m < models.size(); m++) {
        var search = new DashboardSearch(models[m]);
        for (var i = 0; i < 14; i++) {
            if (search.tooTall(dc, i)) {
                var items = search.itemsFor(dc, i, i % 2 == 1, true);
                Test.assertMessage(
                    checkLayout(dc, items) != null,
                    "try " + i + " fits, but is skipped"
                );
            }
        }
    }
    return true;
}

//! Where a try costs most (subscreen, hands) a draw makes one, or the watchdog kills the app; the
//! runner has no watchdog, so this only guards the split. Fresh readings take two tries or more.
(:test)
function layout_costlySearchesTakeSeveralDraws(logger as Test.Logger) as Boolean {
    var dc = testScreenDc();
    var fresh = new DashboardModel();
    fresh.city = "Skopje";
    fresh.time = "09:58";
    fresh.pm10 = 42;
    fresh.pm25 = 30;
    var costly = subscreenBox() != null || handsShape(dc) != null;
    var search = new DashboardSearch(fresh);
    var draws = 1;
    while (searchLayout(dc, search) == null) {
        draws++;
    }
    logger.debug("draws " + draws);
    Test.assertEqual(costly, draws > 1);
    return true;
}
