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
    Test.assert(menu.getItem(chur).getSubLabel() == null);
    Test.assert((menu.getItem(chur) as WatchUi.CheckboxMenuItem).isChecked());
    Test.assert(!(menu.getItem(0) as WatchUi.CheckboxMenuItem).isChecked());
    Test.assert(menu.findItemById("skopje") == -1);
    return true;
}

//! a comes before b in A-Z order, ignoring case (String.compareTo needs API 5).
function alphabeticallyBefore(a as String, b as String) as Boolean {
    var x = a.toLower().toCharArray();
    var y = b.toLower().toCharArray();
    var n = x.size() < y.size() ? x.size() : y.size();
    for (var i = 0; i < n; i++) {
        if (x[i].toNumber() != y[i].toNumber()) {
            return x[i].toNumber() < y[i].toNumber();
        }
    }
    return x.size() < y.size();
}

(:test)
function cities_orderMacedoniaThenCapitalsThenAlphabetical(logger as Test.Logger) as Boolean {
    // Capitals pulse.eco has; the other countries list their cities A-Z only.
    var capitals =
        ({
            "North Macedonia" => "skopje",
            "Albania" => "tirana",
            "Bulgaria" => "sofia",
            "Croatia" => "zagreb",
            "Cyprus" => "nicosia",
            "Denmark" => "copenhagen",
            "Germany" => "berlin",
            "Moldova" => "chisinau",
            "Netherlands" => "amsterdam",
            "Romania" => "bucharest",
            "Switzerland" => "bern",
        }) as Dictionary<String, String>;
    var countries = cityCountries();
    Test.assertEqual("North Macedonia", countries[0]);
    for (var i = 2; i < countries.size(); i++) {
        Test.assertMessage(
            alphabeticallyBefore(countries[i - 1], countries[i]),
            countries[i - 1] + " before " + countries[i]
        );
    }
    for (var c = 0; c < countries.size(); c++) {
        var ids = citiesInCountry(countries[c]);
        var capital = capitals.get(countries[c]);
        var first = 0;
        if (capital != null) {
            Test.assertEqual(capital, ids[0]);
            first = 1;
        }
        for (var i = first + 1; i < ids.size(); i++) {
            Test.assertMessage(
                alphabeticallyBefore(cityName(ids[i - 1]), cityName(ids[i])),
                cityName(ids[i - 1]) + " before " + cityName(ids[i])
            );
        }
    }
    return true;
}
