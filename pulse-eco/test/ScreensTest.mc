import Toybox.Lang;
import Toybox.Test;

// Main screen: buildMainLines(viewModel, city) returns the lines AppView draws, top to bottom.

(:test)
function mainScreen_loadingShowsNothing(logger as Test.Logger) as Boolean {
    var lines = buildMainLines(new ViewModel(true, false, "", null, null), "skopje");
    Test.assertEqual(0, lines.size());
    return true;
}

(:test)
function mainScreen_onboardingShowsHint(logger as Test.Logger) as Boolean {
    var lines = buildMainLines(new ViewModel(false, true, "", null, null), null);
    Test.assertEqual(1, lines.size());
    Test.assertEqual("Hold Menu Button to adjust", lines[0].text);
    return true;
}

(:test)
function mainScreen_errorShowsMessage(logger as Test.Logger) as Boolean {
    var lines = buildMainLines(
        new ViewModel(false, false, "Server: Bad Request", null, null),
        "skopje"
    );
    Test.assertEqual(1, lines.size());
    Test.assertEqual("Server: Bad Request", lines[0].text);
    return true;
}

(:test)
function mainScreen_showsReadingsWithColors(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "46", "76", "7", "66", "984", "57");
    var vm = new ViewModel(false, false, "", new OverallModel("skopje", values), 1797689613);
    var lines = buildMainLines(vm, "skopje");

    // pm10, pm25, temperature, spacer, city + time, powered by
    Test.assertEqual(6, lines.size());
    Test.assertEqual("76", lines[0].text);
    Test.assertEqual(getPollutionPM10ColorValue(76), lines[0].textColor);
    Test.assertEqual("46", lines[1].text);
    Test.assertEqual(getPollutionPM25ColorValue(46), lines[1].textColor);
    Test.assertEqual("7", lines[2].text);
    Test.assertEqual(getTemperatureColorValue(7), lines[2].textColor);
    Test.assertEqual("Skopje", lines[4].text);
    Test.assertEqual("powered by", lines[5].text);
    return true;
}

(:test)
function mainScreen_skipsMissingReadings(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "46", "N/A", null, "", "", "");
    var vm = new ViewModel(false, false, "", new OverallModel("strumica", values), 1797689613);
    var lines = buildMainLines(vm, "strumica");

    // pm25, spacer, city + time, powered by
    Test.assertEqual(4, lines.size());
    Test.assertEqual("46", lines[0].text);
    Test.assertEqual("Strumica", lines[2].text);
    return true;
}

(:test)
function mainScreen_saysWhenThereAreNoReadings(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "N/A", "N/A", "N/A", "", "", "");
    var vm = new ViewModel(false, false, "", new OverallModel("skopje", values), 1797689613);
    var lines = buildMainLines(vm, "skopje");
    Test.assertEqual("No data right now", lines[0].text);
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
