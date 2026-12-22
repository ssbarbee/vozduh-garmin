//
// Copyright 2018-2021 by Garmin Ltd. or its subsidiaries.
// Subject to Garmin SDK License Agreement and Wearables
// Application Developer Agreement.
//

import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! The city picked in the open settings menu; persisted when the menu closes. null = no change.
var selectedCity as String? = null;

//! Store the picked city, which also ends the first run.
//! @return false when nothing was picked
function savePickedCity() as Boolean {
    var city = selectedCity;
    if (city == null) {
        return false;
    }
    selectedCity = null;
    setCityValue(city);
    if (!getOnboardedValue()) {
        setOnboardedValue(true);
    }
    return true;
}

//! The city the menus show as chosen: this menu session's pick, else the stored one once onboarded.
function currentCityChoice() as String? {
    if (selectedCity != null) {
        return selectedCity;
    }
    return getOnboardedValue() ? getCitySettingValue() : null;
}

//! Country list; each country shows the current city (and has focus) or how many cities it has.
function buildCountryMenu(current as String?) as WatchUi.Menu2 {
    var menu = new WatchUi.Menu2({ :title => new MenuTitle({ :title => "Country" }) });
    var countries = cityCountries();
    var currentCountry = cityCountry(current);
    var focus = 0;
    for (var i = 0; i < countries.size(); i++) {
        var country = countries[i];
        var subLabel = null;
        if (currentCountry != null && currentCountry.equals(country)) {
            subLabel = cityName(current);
            focus = i;
        } else {
            var ids = citiesInCountry(country);
            var count = 0;
            for (var j = 0; j < ids.size(); j++) {
                count += isArea(ids[j]) ? 0 : 1;
            }
            subLabel = count + (count == 1 ? " city" : " cities");
        }
        menu.addItem(new WatchUi.MenuItem(country, subLabel, country, null));
    }
    menu.setFocus(focus);
    return menu;
}

//! Cities of one country, the current one checked and focused. Names only: the subdomain is noise.
function buildCityMenu(country as String, current as String?) as WatchUi.CheckboxMenu {
    var menu = new WatchUi.CheckboxMenu({ :title => new MenuTitle({ :title => country }) });
    var ids = citiesInCountry(country);
    var focus = 0;
    for (var i = 0; i < ids.size(); i++) {
        var id = ids[i];
        var checked = current != null && current.equals(id);
        if (checked) {
            focus = i;
        }
        menu.addItem(
            new WatchUi.CheckboxMenuItem(cityName(id), null, id, checked, {
                :alignment => WatchUi.MenuItem.MENU_ITEM_LABEL_ALIGN_LEFT,
            })
        );
    }
    menu.setFocus(focus);
    return menu;
}

//! This is the menu input delegate for the settings menu of the application
class SettingsDelegateSettingDelegate extends WatchUi.Menu2InputDelegate {
    private var onOnboardingFinish as Method;
    //! Constructor
    public function initialize(onOnboardingFinish as Method) {
        Menu2InputDelegate.initialize();
        self.onOnboardingFinish = onOnboardingFinish;
    }

    //! Handle an item being selected
    //! @param item The selected menu item
    public function onSelect(item as MenuItem) as Void {
        userActive();
        var id = item.getId() as String;
        DevLog.log("input", "settings select id=" + id);
        if (id.equals("refresh")) {
            DevLog.log("input", "refresh requested");
            refreshForced = true;
            setRefreshOverall(true);
            self.onBack();
            return;
        }
        if (id.equals("done")) {
            self.onBack();
            WatchUi.requestUpdate();
            return;
        }

        if (id.equals("city")) {
            var countries = cityCountries();
            if (countries.size() == 1) {
                // One country (this version: Macedonia): its cities right away.
                DevLog.value("screen:menu", "push city menu, current", currentCityChoice());
                WatchUi.pushView(
                    buildCityMenu(countries[0], currentCityChoice()),
                    new CityMenuDelegate(item, 1),
                    WatchUi.SLIDE_LEFT
                );
                return;
            }
            DevLog.value("screen:menu", "push country menu, current", currentCityChoice());
            WatchUi.pushView(
                buildCountryMenu(currentCityChoice()),
                new CountryMenuDelegate(item),
                WatchUi.SLIDE_LEFT
            );
        }
    }

    //! Handle the back key being pressed
    public function onBack() as Void {
        userActive();
        var isOnboarded = getOnboardedValue();
        DevLog.log("input", "settings back onboarded=" + isOnboarded);
        DevLog.value("input", "settings back, selectedCity", selectedCity);
        if (savePickedCity()) {
            setRefreshOverall(true);
            if (!isOnboarded) {
                self.onOnboardingFinish.invoke();
            }
        } else if (!isOnboarded) {
            // The menu stays open, showing "Pick one"; a toast says why where there are toasts.
            // `has` again here: the strict type check doesn't see the one inside canShowToast().
            if (canShowToast() && WatchUi has :showToast) {
                DevLog.log("screen:menu", "toast: Select a city!");
                WatchUi.showToast("Select a city!", null);
            } else {
                DevLog.log("screen:menu", "no toast: Pick one");
            }
            return;
        }
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

//! Country list: opens that country's cities.
class CountryMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _cityItem as WatchUi.MenuItem;

    //! @param cityItem the settings menu's City item, relabeled when a city is picked
    public function initialize(cityItem as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _cityItem = cityItem;
    }

    public function onSelect(item as MenuItem) as Void {
        userActive();
        var country = item.getId() as String;
        DevLog.log("input", "country picked " + country);
        WatchUi.pushView(
            buildCityMenu(country, currentCityChoice()),
            new CityMenuDelegate(_cityItem, 2),
            WatchUi.SLIDE_LEFT
        );
    }

    public function onBack() as Void {
        userActive();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

//! City list: picking a city returns straight to the settings menu.
class CityMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _cityItem as WatchUi.MenuItem;
    //! Lists to close on a pick: 2 when opened from the country list, 1 when it was skipped.
    private var _lists as Number;

    public function initialize(cityItem as WatchUi.MenuItem, lists as Number) {
        Menu2InputDelegate.initialize();
        _cityItem = cityItem;
        _lists = lists;
    }

    public function onSelect(item as MenuItem) as Void {
        userActive();
        selectedCity = item.getId() as String;
        DevLog.value("input", "city picked", selectedCity);
        _cityItem.setSubLabel(cityName(selectedCity));
        // Close the city list, and the country list when there was one.
        if (_lists == 2) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    public function onBack() as Void {
        userActive();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
