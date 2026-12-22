import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// Main screen: buildMainLines(viewModel, cityLabel, isTouch) returns its messages, top to bottom;
// readings go to the dashboard (buildDashboardModel, see LayoutTest.mc).

(:test)
function mainScreen_loadingSaysFetching(logger as Test.Logger) as Boolean {
    // Without saved readings; with them the dashboard shows those (dashboard_updatingKeepsReadings).
    var lines = buildMainLines(new ViewModel(true, false, "", null, null), "Skopje", false);
    Test.assertEqual(1, lines.size());
    Test.assertEqual("Fetching Skopje...", lines[0].text);
    return true;
}

(:test)
function mainScreen_onboardingShowsHint(logger as Test.Logger) as Boolean {
    var lines = buildMainLines(new ViewModel(false, true, "", null, null), "Skopje", true);
    Test.assertEqual(2, lines.size());
    Test.assertEqual("Vozduh", lines[0].text);
    Test.assertEqual("Tap to pick a city", lines[1].text);
    return true;
}

(:test)
function mainScreen_errorShowsMessage(logger as Test.Logger) as Boolean {
    var lines = buildMainLines(
        new ViewModel(false, false, "No phone connection", null, null),
        "Skopje",
        false
    );
    // A connection error isn't about the city: no name over it.
    Test.assertEqual(2, lines.size());
    Test.assertEqual("No phone connection", lines[0].text);
    Test.assert(!lines[0].isHeader);
    Test.assertEqual(startHint(false, "retry"), lines[1].text);
    return true;
}

(:test)
function mainScreen_readingsGoToTheDashboard(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "46", "76", "7", "66", "984", "57");
    var vm = new ViewModel(false, false, "", new OverallModel("skopje", values), 1797689613);
    Test.assertEqual(0, buildMainLines(vm, "Skopje", false).size());
    Test.assert(buildDashboardModel(vm, "Skopje", 1797689613) != null);
    return true;
}

(:test)
function mainScreen_skipsMissingReadings(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "46", "N/A", null, "", "", "");
    var vm = new ViewModel(false, false, "", new OverallModel("strumica", values), 1797689613);
    var model = buildDashboardModel(vm, "Strumica", 1797689613);
    Test.assert(model.pm10 == null);
    Test.assertEqual(46, model.pm25);
    Test.assert(model.temperature == null);
    return true;
}

(:test)
function mainScreen_saysWhenThereAreNoReadings(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "N/A", "N/A", "N/A", "", "", "");
    var vm = new ViewModel(false, false, "", new OverallModel("skopje", values), 1797689613);
    var lines = buildMainLines(vm, "Skopje", false);
    // Which city is quiet, on top.
    Test.assertEqual(3, lines.size());
    Test.assertEqual("Skopje", lines[0].text);
    Test.assert(lines[0].isHeader);
    Test.assertEqual("No readings right now", lines[1].text);
    Test.assertEqual(startHint(false, "retry"), lines[2].text);
    return true;
}

// Details screen: detailsMessage(detailsId, value) is the health message under the reading.

(:test)
function detailsScreen_messagesFollowThresholds(logger as Test.Logger) as Boolean {
    Test.assertEqual(0, detailsMessage(DETAILS_PM10, 10).find("Good air quality"));
    Test.assertEqual(0, detailsMessage(DETAILS_PM10, 200).find("Hazardous"));
    Test.assertEqual(0, detailsMessage(DETAILS_PM25, 40).find("Bad air quality"));
    Test.assertEqual(0, detailsMessage(DETAILS_PM25, 5).find("Good air quality"));
    return true;
}

(:test)
function detailsScreen_handlesMissingReadingAndUnknownPage(logger as Test.Logger) as Boolean {
    Test.assertEqual("No PM10 reading right now.", detailsMessage(DETAILS_PM10, null));
    Test.assertEqual("No PM2.5 reading right now.", detailsMessage(DETAILS_PM25, null));
    Test.assertEqual("Not supported details view.", detailsMessage(7, 10));
    return true;
}

(:test)
function viewModel_keepsInitialOverallModel(logger as Test.Logger) as Boolean {
    var model = new OverallModel(
        "skopje",
        new OverallValuesModel("", "", "1", "2", "3", "", "", "")
    );
    var vm = new ViewModel(false, false, "", model, 5);
    Test.assert(vm.overallModel == model);
    return true;
}

(:test)
function details_firstSentenceIsTheLevel(logger as Test.Logger) as Boolean {
    Test.assertEqual("Bad air quality.", firstSentence(detailsMessage(DETAILS_PM10, 75)));
    Test.assertEqual("Hazardous air quality!", firstSentence(detailsMessage(DETAILS_PM25, 500)));
    Test.assertEqual("No PM10 reading right now.", firstSentence("No PM10 reading right now."));
    return true;
}

(:test)
function app_nameMatchesResource(logger as Test.Logger) as Boolean {
    // APP_NAME (screens) and AppName (the watch's app list, the Store) must not drift apart.
    Test.assertEqual(WatchUi.loadResource(Rez.Strings.AppName) as String, APP_NAME);
    return true;
}
