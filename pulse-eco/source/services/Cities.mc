import Toybox.Lang;

//! pulse.eco cities that reported PM data on 2026-12-19, from https://pulse.eco/rest/city and each
//! city's /rest/overall. Entries are [id, name, country]. The id is the pulse.eco subdomain
//! ({id}.pulse.eco) and the value stored in AppSettings.city, so never rename one.
//! North Macedonia comes first, then the other countries alphabetically; cities are alphabetical.
//! Names are ASCII because watch fonts lack most diacritics.
(:glance)
const CITIES as Array<Array<String> > = [
    ["bitola", "Bitola", "North Macedonia"],
    ["kocani", "Kocani", "North Macedonia"],
    ["kochani", "Kochani", "North Macedonia"],
    ["krusevo", "Krushevo", "North Macedonia"],
    ["kumanovo", "Kumanovo", "North Macedonia"],
    ["negotino", "Negotino", "North Macedonia"],
    ["novoselo", "Novo Selo", "North Macedonia"],
    ["ohrid", "Ohrid", "North Macedonia"],
    ["prilep", "Prilep", "North Macedonia"],
    ["radovis", "Radovish", "North Macedonia"],
    ["shtip", "Shtip", "North Macedonia"],
    ["skopje", "Skopje", "North Macedonia"],
    ["stardojran", "Star Dojran", "North Macedonia"],
    ["strumica", "Strumica", "North Macedonia"],
    ["tetovo", "Tetovo", "North Macedonia"],
    ["veles", "Veles", "North Macedonia"],
    ["tirana", "Tirana", "Albania"],
    ["sofia", "Sofia", "Bulgaria"],
    ["berlin", "Berlin", "Germany"],
    ["magdeburg", "Magdeburg", "Germany"],
    ["chisinau", "Chisinau", "Moldova"],
    ["amsterdam", "Amsterdam", "Netherlands"],
    ["brasov", "Brasov", "Romania"],
    ["bucharest", "Bucharest", "Romania"],
    ["cluj-napoca", "Cluj-Napoca", "Romania"],
    ["iasi", "Iasi", "Romania"],
    ["oradea", "Oradea", "Romania"],
    ["ramnicu-valcea", "Ramnicu Valcea", "Romania"],
    ["roman", "Roman", "Romania"],
    ["targumures", "Targu Mures", "Romania"],
    ["nis", "Nis", "Serbia"],
    ["bern", "Bern", "Switzerland"],
    ["chur", "Chur", "Switzerland"],
    ["grenchen", "Grenchen", "Switzerland"],
    ["zurich", "Zurich", "Switzerland"],
];

(:glance)
function findCity(id as String?) as Array<String>? {
    if (id == null) {
        return null;
    }
    for (var i = 0; i < CITIES.size(); i++) {
        if (CITIES[i][0].equals(id)) {
            return CITIES[i];
        }
    }
    return null;
}

//! Display name of a city id. An id missing from CITIES is shown capitalized.
(:glance)
function cityName(id as String?) as String {
    if (id == null || id.length() == 0) {
        return "";
    }
    var city = findCity(id);
    if (city != null) {
        return city[1];
    }
    return id.substring(0, 1).toUpper() + id.substring(1, null);
}

function cityCountry(id as String?) as String? {
    var city = findCity(id);
    return city == null ? null : city[2];
}

//! Countries in list order, each once.
function cityCountries() as Array<String> {
    var countries = [] as Array<String>;
    for (var i = 0; i < CITIES.size(); i++) {
        var country = CITIES[i][2];
        if (countries.size() == 0 || !countries[countries.size() - 1].equals(country)) {
            countries.add(country);
        }
    }
    return countries;
}

//! City ids of one country, in list order.
function citiesInCountry(country as String) as Array<String> {
    var ids = [] as Array<String>;
    for (var i = 0; i < CITIES.size(); i++) {
        if (CITIES[i][2].equals(country)) {
            ids.add(CITIES[i][0]);
        }
    }
    return ids;
}
