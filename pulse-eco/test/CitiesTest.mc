import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
function cities_listHasEveryPulseEcoCity(logger as Test.Logger) as Boolean {
    Test.assertEqual(55, allCities().size());
    Test.assertEqual("North Macedonia", cityCountries()[0]);
    Test.assertEqual(15, cityCountries().size());
    Test.assertEqual("USA", cityCountries()[14]);
    return true;
}

(:test)
function cities_idsAreUnique(logger as Test.Logger) as Boolean {
    var seen = ({}) as Dictionary<String, Boolean>;
    var cities = allCities();
    for (var i = 0; i < cities.size(); i++) {
        var id = cities[i][0];
        Test.assertMessage(seen.get(id) == null, "duplicate city id " + id);
        seen.put(id, true);
    }
    return true;
}

(:test)
function cities_namesAndCountries(logger as Test.Logger) as Boolean {
    Test.assertEqual("Skopje", cityName("skopje"));
    Test.assertEqual("Star Dojran", cityName("stardojran"));
    Test.assertEqual("North Macedonia", cityCountry("strumica"));
    Test.assertEqual("Romania", cityCountry("cluj-napoca"));
    // Unknown ids (a city dropped from the list after a user picked it) still read well.
    Test.assertEqual("Atlantis", cityName("atlantis"));
    Test.assert(cityCountry("atlantis") == null);
    Test.assertEqual("", cityName(null));
    return true;
}

(:test)
function cities_inCountryKeepListOrder(logger as Test.Logger) as Boolean {
    var swiss = citiesInCountry("Switzerland");
    Test.assertEqual(7, swiss.size());
    Test.assertEqual("bern", swiss[0]);
    Test.assertEqual("zurich", swiss[6]);
    Test.assertEqual(0, citiesInCountry("Atlantis").size());
    return true;
}

(:test)
function cityMenu_countriesShowCurrentCityAndFocusIt(logger as Test.Logger) as Boolean {
    var menu = buildCountryMenu("cluj-napoca");
    var romania = menu.findItemById("Romania");
    Test.assert(romania >= 0);
    Test.assertEqual("Cluj-Napoca", menu.getItem(romania).getSubLabel());
    Test.assertEqual("1 city", menu.getItem(menu.findItemById("Serbia")).getSubLabel());
    Test.assertEqual("21 cities", menu.getItem(0).getSubLabel());
    return true;
}

(:test)
function cityMenu_citiesOfCountryWithCurrentChecked(logger as Test.Logger) as Boolean {
    var menu = buildCityMenu("Switzerland", "chur");
    var chur = menu.findItemById("chur");
    Test.assertEqual(1, chur);
    Test.assertEqual("Chur", menu.getItem(chur).getLabel());
    Test.assertEqual("chur.pulse.eco", menu.getItem(chur).getSubLabel());
    Test.assert((menu.getItem(chur) as WatchUi.CheckboxMenuItem).isChecked());
    Test.assert(!(menu.getItem(0) as WatchUi.CheckboxMenuItem).isChecked());
    Test.assert(menu.findItemById("skopje") == -1);
    return true;
}
