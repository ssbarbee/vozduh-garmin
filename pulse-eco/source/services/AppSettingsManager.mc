import Toybox.Application.Storage;
import Toybox.Lang;

(:glance)
var DEFAULT_CITY_VALUE as String = "skopje";

(:glance)
function getCitySettingValue() as String {
    var storedValue = Storage.getValue("AppSettings.city");
    if (storedValue == null) {
        return DEFAULT_CITY_VALUE;
    }

    return storedValue as String;
}

(:glance)
function getOnboardedValue() as Boolean {
    var storedValue = Storage.getValue("AppSettings.onboarded");
    if (storedValue == null) {
        return false;
    }

    return storedValue as Boolean;
}

function getRefreshOverall() as Boolean {
    var storedValue = Storage.getValue("AppSettings.refreshOverall");
    if (storedValue == null) {
        return false;
    }

    return storedValue as Boolean;
}

function setCityValue(value as String) as Void {
    DevLog.log("storage", "AppSettings.city = " + value);
    Storage.setValue("AppSettings.city", value);
    // For the glance, which can't afford to load CITIES.
    Storage.setValue("AppSettings.cityName", cityName(value));
}

//! Display name of the stored city, without loading CITIES: the name saved with it, or the id
//! capitalized when it was saved before names were (or doesn't match).
(:glance)
function getCityNameSettingValue() as String {
    var id = getCitySettingValue() as String;
    var name = Storage.getValue("AppSettings.cityName");
    if (name instanceof String && name.length() > 0) {
        return name;
    }
    return (id.substring(0, 1) as String).toUpper() + id.substring(1, id.length());
}

function setOnboardedValue(value as Boolean) as Void {
    DevLog.log("storage", "AppSettings.onboarded = " + value);
    Storage.setValue("AppSettings.onboarded", value);
}

function setRefreshOverall(value as Boolean) as Void {
    DevLog.log("storage", "AppSettings.refreshOverall = " + value);
    Storage.setValue("AppSettings.refreshOverall", value);
}
