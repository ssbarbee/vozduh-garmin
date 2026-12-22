import Toybox.Lang;
import Toybox.Test;

(:test)
function mainInput_startDoesTheObviousThing(logger as Test.Logger) as Boolean {
    var values = new OverallValuesModel("N/A", "N/A", "46", "76", "7", "", "", "");
    var withData = new ViewModel(false, false, "", new OverallModel("skopje", values), 5);
    var none = new OverallValuesModel("N/A", "N/A", "N/A", "N/A", "7", "", "", "");
    var noReadings = new ViewModel(false, false, "", new OverallModel("gostivar", none), 5);

    Test.assertEqual(
        MAIN_ACTION_NONE,
        mainSelectAction(new ViewModel(true, false, "", null, null))
    );
    Test.assertEqual(
        MAIN_ACTION_MENU,
        mainSelectAction(new ViewModel(false, true, "", null, null))
    );
    Test.assertEqual(
        MAIN_ACTION_RETRY,
        mainSelectAction(new ViewModel(false, false, "No connection", null, null))
    );
    Test.assertEqual(MAIN_ACTION_RETRY, mainSelectAction(noReadings));
    Test.assertEqual(MAIN_ACTION_DETAILS, mainSelectAction(withData));
    // While a fetch runs over the last readings, Start still opens them.
    var updating = new ViewModel(true, false, "", new OverallModel("skopje", values), 5);
    Test.assertEqual(MAIN_ACTION_DETAILS, mainSelectAction(updating));
    return true;
}

(:test)
function mainInput_hintsMatchTheInput(logger as Test.Logger) as Boolean {
    Test.assertEqual("Tap to pick a city", startHint(true, "pick a city"));
    // The name printed at the select button: GPS on the 1-bit Instincts, whose Crossover has START.
    var name = !isMonochrome()
        ? handsShape(testScreenDc()) == null
            ? "Start"
            : "Enter"
        : handsShape(testScreenDc()) == null
          ? "GPS"
          : "Start";
    Test.assertEqual("Press " + name + " to retry", startHint(false, "retry"));
    return true;
}
