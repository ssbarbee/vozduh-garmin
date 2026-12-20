import Toybox.Lang;

//! The 20 North Macedonian cities of https://pulse.eco/rest/city on 2026-12-19, minus "kocani", a
//! second Kochani site with a single sensor that reported PM2.5 equal to PM10 ("kochani" has the
//! MOEPP station). This version (vozduh.eco) is Macedonia only; the other 34 cities in 14 countries
//! are in git history (this file at commit d36c6cb) and come back by adding their rows: the
//! country column and the country menu stay for that (the menu is skipped while there is one
//! country). Entries are [id, name, country]. The id is the pulse.eco subdomain ({id}.pulse.eco)
//! and the value stored in AppSettings.city, so never rename one. Order: the capital first, then
//! A-Z (with more countries: North Macedonia first, then the others A-Z). Names are ASCII because
//! watch fonts lack most diacritics.
//! A city's areas (Areas.mc, "Skopje - Karposh") follow it in the list, with its country.
//! Built on first use and kept: a global array constant would be created at startup in the glance
//! process too, where the cities cost about 4 KB of fr245's 28 KB.
var cachedCities as Array<Array<String> >? = null;

function allCities() as Array<Array<String> > {
    var cities = cachedCities;
    if (cities == null) {
        var list =
            [
                ["skopje", "Skopje", "North Macedonia"],
                ["bitola", "Bitola", "North Macedonia"],
                ["bogdanci", "Bogdanci", "North Macedonia"],
                ["gostivar", "Gostivar", "North Macedonia"],
                ["kichevo", "Kichevo", "North Macedonia"],
                ["kochani", "Kochani", "North Macedonia"],
                ["krusevo", "Krushevo", "North Macedonia"],
                ["kumanovo", "Kumanovo", "North Macedonia"],
                ["negotino", "Negotino", "North Macedonia"],
                ["novoselo", "Novo Selo", "North Macedonia"],
                ["ohrid", "Ohrid", "North Macedonia"],
                ["prilep", "Prilep", "North Macedonia"],
                ["radovis", "Radovish", "North Macedonia"],
                ["resen", "Resen", "North Macedonia"],
                ["shtip", "Shtip", "North Macedonia"],
                ["stardojran", "Star Dojran", "North Macedonia"],
                ["struga", "Struga", "North Macedonia"],
                ["strumica", "Strumica", "North Macedonia"],
                ["tetovo", "Tetovo", "North Macedonia"],
                ["veles", "Veles", "North Macedonia"],
            ] as Array<Array<String> >;
        var areas = allAreas();
        cities = [] as Array<Array<String> >;
        for (var i = 0; i < list.size(); i++) {
            var city = list[i];
            cities.add(city);
            for (var j = 0; j < areas.size(); j++) {
                if (placeCity(areas[j][0]).equals(city[0])) {
                    cities.add([areas[j][0], areas[j][1], city[2]]);
                }
            }
        }
        cachedCities = cities;
    }
    return cities;
}

//! The sensors an area averages, comma-separated (Areas.mc), or null for a city or an unknown id.
function areaSensors(id as String) as String? {
    var areas = allAreas();
    for (var i = 0; i < areas.size(); i++) {
        if (areas[i][0].equals(id)) {
            return areas[i][2];
        }
    }
    return null;
}

//! The name on the main screen and the glance: an area's own name ("Karposh" for
//! "Skopje - Karposh"), where room is short; a city's name.
function placeLabel(id as String?) as String {
    var name = cityName(id);
    var dash = name.find(" - ");
    return dash == null ? name : name.substring(dash + 3, name.length()) as String;
}

function findCity(id as String?) as Array<String>? {
    if (id == null) {
        return null;
    }
    var cities = allCities();
    for (var i = 0; i < cities.size(); i++) {
        if (cities[i][0].equals(id)) {
            return cities[i];
        }
    }
    return null;
}

//! Display name of a city id. An id missing from allCities() is shown capitalized.
function cityName(id as String?) as String {
    if (id == null || id.length() == 0) {
        return "";
    }
    var city = findCity(id);
    if (city != null) {
        return city[1];
    }
    return (id.substring(0, 1) as String).toUpper() + id.substring(1, id.length());
}

function cityCountry(id as String?) as String? {
    var city = findCity(id);
    return city == null ? null : city[2];
}

//! Countries in list order, each once.
function cityCountries() as Array<String> {
    var countries = [] as Array<String>;
    var cities = allCities();
    for (var i = 0; i < cities.size(); i++) {
        var country = cities[i][2];
        if (countries.size() == 0 || !countries[countries.size() - 1].equals(country)) {
            countries.add(country);
        }
    }
    return countries;
}

//! City ids of one country, in list order.
function citiesInCountry(country as String) as Array<String> {
    var ids = [] as Array<String>;
    var cities = allCities();
    for (var i = 0; i < cities.size(); i++) {
        if (cities[i][2].equals(country)) {
            ids.add(cities[i][0]);
        }
    }
    return ids;
}
