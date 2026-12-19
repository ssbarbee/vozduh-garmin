import Toybox.Lang;

//! Every pulse.eco city at https://pulse.eco/rest/city on 2026-12-19 but one: 54, 20 of them with
//! no PM data that day (the main screen says so). Left out: "kocani", a second Kochani site with a
//! single sensor that reported PM2.5 equal to PM10; "kochani" has the MOEPP station. Entries are
//! [id, name, country]. The id is the
//! pulse.eco subdomain ({id}.pulse.eco) and the value stored in AppSettings.city, so never rename
//! one. The menus keep this order: North Macedonia first (most users are Macedonian), then the
//! other countries A-Z; in each country its capital first, if pulse.eco has it, then A-Z. Names are
//! ASCII because watch fonts lack most diacritics.
//! Built on first use and kept: a global array constant would be created at startup in the glance
//! process too, where the cities cost about 4 KB of fr245's 28 KB.
var cachedCities as Array<Array<String> >? = null;

function allCities() as Array<Array<String> > {
    var cities = cachedCities;
    if (cities == null) {
        cities =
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
                ["tirana", "Tirana", "Albania"],
                ["sofia", "Sofia", "Bulgaria"],
                ["yambol", "Yambol", "Bulgaria"],
                ["zagreb", "Zagreb", "Croatia"],
                ["nicosia", "Nicosia", "Cyprus"],
                ["copenhagen", "Copenhagen", "Denmark"],
                ["berlin", "Berlin", "Germany"],
                ["magdeburg", "Magdeburg", "Germany"],
                ["syros", "Syros", "Greece"],
                ["thessaloniki", "Thessaloniki", "Greece"],
                ["cork", "Cork", "Ireland"],
                ["chisinau", "Chisinau", "Moldova"],
                ["amsterdam", "Amsterdam", "Netherlands"],
                ["delft", "Delft", "Netherlands"],
                ["bucharest", "Bucharest", "Romania"],
                ["brasov", "Brasov", "Romania"],
                ["cluj-napoca", "Cluj-Napoca", "Romania"],
                ["codlea", "Codlea", "Romania"],
                ["iasi", "Iasi", "Romania"],
                ["oradea", "Oradea", "Romania"],
                ["ramnicu-valcea", "Ramnicu Valcea", "Romania"],
                ["roman", "Roman", "Romania"],
                ["sacele", "Sacele", "Romania"],
                ["targumures", "Targu Mures", "Romania"],
                ["nis", "Nis", "Serbia"],
                ["bern", "Bern", "Switzerland"],
                ["chur", "Chur", "Switzerland"],
                ["grenchen", "Grenchen", "Switzerland"],
                ["lausanne", "Lausanne", "Switzerland"],
                ["luzern", "Luzern", "Switzerland"],
                ["zuchwil", "Zuchwil", "Switzerland"],
                ["zurich", "Zurich", "Switzerland"],
                ["grand-rapids", "Grand Rapids", "USA"],
                ["portland", "Portland", "USA"],
            ] as Array<Array<String> >;
        cachedCities = cities;
    }
    return cities;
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
