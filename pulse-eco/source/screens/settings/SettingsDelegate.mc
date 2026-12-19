//
// Copyright 2018-2021 by Garmin Ltd. or its subsidiaries.
// Subject to Garmin SDK License Agreement and Wearables
// Application Developer Agreement.
//

import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! This delegate is for the main page of our application that pushes the menu
//! when the onMenu() behavior is received.
class SettingsDelegate extends WatchUi.BehaviorDelegate {
    private var viewModel as ViewModel;
    //! fetch(force as Boolean): Widget.fetchOverallData
    private var fetch as Method;

    public function initialize(viewModel as ViewModel, fetch as Method) {
        self.viewModel = viewModel;
        self.fetch = fetch;
        BehaviorDelegate.initialize();
    }

    //! Handle the menu event
    //! @return true if handled, false otherwise
    public function onMenu() as Boolean {
        DevLog.log("input", "menu -> push Fine-Tune menu");
        // Generate a new Menu with a drawable Title
        var menu = new WatchUi.Menu2({
            :title => new MenuTitle({
                :title => "Fine-Tune",
            }),
        });

        selectedCity = null;
        var current = currentCityChoice();
        menu.addItem(
            new WatchUi.MenuItem(
                "City",
                current == null ? "Pick one" : cityName(current),
                "city",
                null
            )
        );
        if (current != null) {
            menu.addItem(new WatchUi.MenuItem("Refresh", "Fetch new data", "refresh", null));
        }
        menu.addItem(new WatchUi.MenuItem("Done", null, "done", null));
        WatchUi.pushView(
            menu,
            new SettingsDelegateSettingDelegate(method(:onOnboardingFinish)),
            WatchUi.SLIDE_UP
        );

        return true;
    }

    public function onOnboardingFinish() as Void {
        DevLog.log("app", "onboarding finished");
        self.viewModel.showOnboarding = false;
    }

    //! Start button or tap: whatever the screen offers (mainSelectAction). In the widget carousel
    //! the base view never gets up/down, so this is the only way into the details there.
    public function onSelect() as Boolean {
        var action = mainSelectAction(self.viewModel);
        DevLog.log("input", "select action=" + action);
        if (action == MAIN_ACTION_MENU) {
            return self.onMenu();
        }
        if (action == MAIN_ACTION_RETRY) {
            DevLog.log("input", "select -> retry, skipping the cache");
            self.fetch.invoke(true);
            return true;
        }
        if (action == MAIN_ACTION_DETAILS) {
            return self.onNextPage();
        }
        return true;
    }

    //! Open the details pages (only for pollutants the city reports right now)
    //! @return true if handled, false otherwise
    public function onNextPage() as Boolean {
        var ids = detailsIdsFor(self.viewModel);
        if (ids.size() == 0) {
            DevLog.log("input", "next page ignored: no readings");
            return true;
        }
        DevLog.log("input", "next page -> push details id=" + ids[0]);
        WatchUi.pushView(
            new DetailsView(ids[0], self.viewModel),
            new DetailsDelegate(self.viewModel),
            WatchUi.SLIDE_UP
        );
        return true;
    }
}

//! The details pages that have data for the current ViewModel.
function detailsIdsFor(viewModel as ViewModel) as Array<Number> {
    var overall = viewModel.overallModel;
    return availableDetailsIds(overall == null ? null : overall.values);
}

//! Pages through the details views (DETAILS_PM10, DETAILS_PM25) with wrap-around.
class DetailsDelegate extends WatchUi.BehaviorDelegate {
    private var index as Number = 0;
    private var viewModel as ViewModel;

    public function initialize(viewModel as ViewModel) {
        self.viewModel = viewModel;
        BehaviorDelegate.initialize();
    }

    public function onNextPage() as Boolean {
        return self.page(1);
    }

    public function onPreviousPage() as Boolean {
        return self.page(-1);
    }

    private function page(step as Number) as Boolean {
        var ids = detailsIdsFor(self.viewModel);
        if (ids.size() < 2) {
            DevLog.log("input", "page change ignored: " + ids.size() + " details page(s)");
            return true;
        }
        self.index = wrapIndex(self.index, step, ids.size());
        DevLog.log(
            "input",
            (step > 0 ? "next" : "previous") + " page -> details id=" + ids[self.index]
        );
        WatchUi.switchToView(
            new DetailsView(ids[self.index], self.viewModel),
            self,
            WatchUi.SLIDE_IMMEDIATE
        );
        return true;
    }
}

//! This is the custom drawable we will use for our main menu title
class MenuTitle extends WatchUi.Drawable {
    public var title as String;
    //! Constructor
    public function initialize(
        params as
            {
                :title as String,
            }
    ) {
        self.title = params.get(:title) as String;
        Drawable.initialize({});
    }

    //! Draw the application icon and main menu title
    //! @param dc Device Context
    public function draw(dc as Dc) as Void {
        dc.clear();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            dc.getWidth() / 2,
            dc.getHeight() / 2,
            Graphics.FONT_XTINY,
            self.title,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }
}
