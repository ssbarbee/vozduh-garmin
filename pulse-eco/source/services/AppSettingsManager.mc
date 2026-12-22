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

//! Set by the settings menu so AppView.onShow fetches when the main view comes back. Kept in
//! memory: it never outlives the menu, and a flash write per menu close bought nothing (older
//! versions stored it as AppSettings.refreshOverall, now unused).
var refreshOverallPending as Boolean = false;

function getRefreshOverall() as Boolean {
    return refreshOverallPending;
}

function setCityValue(value as String) as Void {
    DevLog.log("storage", "AppSettings.city = " + value);
    if (!value.equals(getCitySettingValue())) {
        // The glance's fetch limit was for the old city.
        Storage.deleteValue(GLANCE_FETCH_KEY);
    }
    Storage.setValue("AppSettings.city", value);
    savePlaceDetails(value);
}

//! What the glance can't afford to look up in the city table: the place's label, and for an area
//! its sensors (AreaRequest). Written only when they change.
function savePlaceDetails(id as String) as Void {
    var label = placeLabel(id);
    if (!label.equals(Storage.getValue("AppSettings.cityName"))) {
        DevLog.log("storage", "AppSettings.cityName = " + label);
        Storage.setValue("AppSettings.cityName", label);
    }
    var sensors = areaSensors(id);
    var stored = Storage.getValue("AppSettings.sensors");
    if (sensors == null) {
        if (stored != null) {
            Storage.deleteValue("AppSettings.sensors");
        }
    } else if (!sensors.equals(stored)) {
        DevLog.log("storage", "AppSettings.sensors = " + sensors);
        Storage.setValue("AppSettings.sensors", sensors);
    }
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
    var colon = id.find(":");
    if (colon != null) {
        id = id.substring(colon + 1, id.length()) as String;
    }
    return (id.substring(0, 1) as String).toUpper() + id.substring(1, id.length());
}

function setOnboardedValue(value as Boolean) as Void {
    DevLog.log("storage", "AppSettings.onboarded = " + value);
    Storage.setValue("AppSettings.onboarded", value);
}

function setRefreshOverall(value as Boolean) as Void {
    DevLog.log("app", "refresh pending = " + value);
    refreshOverallPending = value;
}

//! On every start: keep the stored label and an area's sensors in step with this version's tables
//! (installs from before names were stored have only the id; a new version may pick other
//! sensors). An area this version no longer has falls back to its city.
function refreshPlaceDetails() as Void {
    if (!getOnboardedValue()) {
        return;
    }
    var id = getCitySettingValue();
    if (isArea(id) && findCity(id) == null) {
        setCityValue(placeCity(id));
        return;
    }
    savePlaceDetails(id);
}
