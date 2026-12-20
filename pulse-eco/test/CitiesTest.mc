import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
function cities_listIsNorthMacedonia(logger as Test.Logger) as Boolean {
    // vozduh.eco is Macedonia only: one country, so City opens the city list directly. 20 cities,
    // and Skopje's areas after it (AreasTest).
    var cities = 0;
    for (var i = 0; i < allCities().size(); i++) {
        cities += isArea(allCities()[i][0]) ? 0 : 1;
    }
    Test.assertEqual(20, cities);
    Test.assertEqual(1, cityCountries().size());
    Test.assertEqual("North Macedonia", cityCountries()[0]);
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
    // Unknown ids (a city dropped from the list after a user picked it) still read well.
    Test.assertEqual("Sofia", cityName("sofia"));
    Test.assertEqual("Atlantis", cityName("atlantis"));
    Test.assert(cityCountry("atlantis") == null);
    Test.assertEqual("", cityName(null));
    return true;
}

(:test)
function cities_inCountryKeepListOrder(logger as Test.Logger) as Boolean {
    var macedonia = citiesInCountry("North Macedonia");
    Test.assertEqual(allCities().size(), macedonia.size());
    Test.assertEqual("skopje", macedonia[0]);
    Test.assertEqual("veles", macedonia[macedonia.size() - 1]);
    Test.assertEqual(0, citiesInCountry("Atlantis").size());
    return true;
}

(:test)
function cityMenu_countriesShowCurrentCityAndFocusIt(logger as Test.Logger) as Boolean {
    // Skipped while there is one country; kept for versions with more.
    var menu = buildCountryMenu("strumica");
    Test.assertEqual(0, menu.findItemById("North Macedonia"));
    Test.assertEqual("Strumica", menu.getItem(0).getSubLabel());
    Test.assertEqual("20 cities", buildCountryMenu(null).getItem(0).getSubLabel());
    return true;
}

(:test)
function cityMenu_citiesOfCountryWithCurrentChecked(logger as Test.Logger) as Boolean {
    var menu = buildCityMenu("North Macedonia", "bitola");
    var bitola = menu.findItemById("bitola");
    Test.assertEqual(citiesInCountry("North Macedonia").indexOf("bitola"), bitola);
    Test.assertEqual("Bitola", menu.getItem(bitola).getLabel());
    Test.assert(menu.getItem(bitola).getSubLabel() == null);
    Test.assert((menu.getItem(bitola) as WatchUi.CheckboxMenuItem).isChecked());
    Test.assert(!(menu.getItem(0) as WatchUi.CheckboxMenuItem).isChecked());
    Test.assert(menu.findItemById("sofia") == -1);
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
    // Capitals pulse.eco has (add them back with their countries); others list cities A-Z only.
    var capitals = ({ "North Macedonia" => "skopje" }) as Dictionary<String, String>;
    var countries = cityCountries();
    Test.assertEqual("North Macedonia", countries[0]);
    for (var i = 2; i < countries.size(); i++) {
        Test.assertMessage(
            alphabeticallyBefore(countries[i - 1], countries[i]),
            countries[i - 1] + " before " + countries[i]
        );
    }
    for (var c = 0; c < countries.size(); c++) {
        // Areas follow their city in their own A-Z order (AreasTest); here the cities only.
        var all = citiesInCountry(countries[c]);
        var ids = [] as Array<String>;
        for (var i = 0; i < all.size(); i++) {
            if (!isArea(all[i])) {
                ids.add(all[i]);
            }
        }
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
