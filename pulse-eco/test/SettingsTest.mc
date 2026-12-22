import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
function settings_pickedCityIsSaved(logger as Test.Logger) as Boolean {
    var keys =
        [
            "AppSettings.city",
            "AppSettings.cityName",
            "AppSettings.sensors",
            "AppSettings.onboarded",
        ] as Array<String>;
    var before = [] as Array;
    for (var i = 0; i < keys.size(); i++) {
        before.add(Storage.getValue(keys[i]));
    }
    setCityValue("skopje");
    setOnboardedValue(false);

    // Nothing picked in the menu: the stored city stays and the first run isn't over.
    selectedCity = null;
    var savedNothing = savePickedCity();
    var cityWithoutPick = getCitySettingValue();
    var onboardedWithoutPick = getOnboardedValue();

    // A pick is stored with its label and ends the first run; a second call has nothing to save.
    selectedCity = "bitola";
    var savedPick = savePickedCity();
    var city = getCitySettingValue();
    var label = getCityNameSettingValue();
    var onboarded = getOnboardedValue();
    var savedAgain = savePickedCity();

    // The simulator shares storage with normal runs: put everything back.
    for (var i = 0; i < keys.size(); i++) {
        if (before[i] == null) {
            Storage.deleteValue(keys[i]);
        } else {
            Storage.setValue(keys[i], before[i] as Storage.ValueType);
        }
    }

    Test.assertEqual(false, savedNothing);
    Test.assertEqual("skopje", cityWithoutPick);
    Test.assertEqual(false, onboardedWithoutPick);
    Test.assertEqual(true, savedPick);
    Test.assertEqual("bitola", city);
    Test.assertEqual("Bitola", label);
    Test.assertEqual(true, onboarded);
    Test.assertEqual(false, savedAgain);
    return true;
}

(:test)
function settings_noToastOnOneBitWatches(logger as Test.Logger) as Boolean {
    // The Instinct Crossover crashes drawing any toast, so 1-bit watches get none: the first-run
    // menu stays open with "Pick one" instead of toasting "Select a city!".
    Test.assertEqual(isMonochrome() ? false : WatchUi has :showToast, canShowToast());
    return true;
}
