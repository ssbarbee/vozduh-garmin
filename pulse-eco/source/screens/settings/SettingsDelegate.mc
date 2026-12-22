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
        userActive();
        DevLog.log("input", "menu -> push settings menu");
        // Generate a new Menu with a drawable Title
        var menu = new WatchUi.Menu2({
            :title => new MenuTitle({
                :title => "Settings",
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

    //! The swipe-in menu of the watches without a menu button (AppView.initialize).
    public function onActionMenu() as Boolean {
        return self.onMenu();
    }

    public function onOnboardingFinish() as Void {
        DevLog.log("app", "onboarding finished");
        self.viewModel.showOnboarding = false;
    }

    //! Start button or tap: whatever the screen offers (mainSelectAction). In the widget carousel
    //! the base view never gets up/down, so this is the only way into the details there.
    public function onSelect() as Boolean {
        userActive();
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

    //! Next page: the first details page (pageAfter's loop main -> PM10 -> PM2.5 -> main).
    public function onNextPage() as Boolean {
        return self.openDetails(1);
    }

    //! Previous page: the last details page, the same loop backwards.
    public function onPreviousPage() as Boolean {
        return self.openDetails(-1);
    }

    //! Push the details page one `step` from the main screen (only pollutants the city reports
    //! right now).
    private function openDetails(step as Number) as Boolean {
        userActive();
        var ids = detailsIdsFor(self.viewModel);
        if (ids.size() == 0) {
            DevLog.log("input", "page change ignored: no readings");
            return true;
        }
        var id = pageAfter(MAIN_PAGE, step, ids);
        DevLog.log("input", (step > 0 ? "next" : "previous") + " page -> push details id=" + id);
        WatchUi.pushView(
            new DetailsView(id, self.viewModel),
            new DetailsDelegate(self.viewModel, id),
            step > 0 ? WatchUi.SLIDE_UP : WatchUi.SLIDE_DOWN
        );
        return true;
    }
}

//! The details pages that have data for the current ViewModel.
function detailsIdsFor(viewModel as ViewModel) as Array<Number> {
    var overall = viewModel.overallModel;
    return availableDetailsIds(overall == null ? null : overall.values);
}

//! Pages through the details views (DETAILS_PM10, DETAILS_PM25) in pageAfter's loop: past the
//! last page (or before the first) it goes back to the main screen.
class DetailsDelegate extends WatchUi.BehaviorDelegate {
    //! The open page (DETAILS_PM10, DETAILS_PM25).
    private var id as Number;
    private var viewModel as ViewModel;

    public function initialize(viewModel as ViewModel, id as Number) {
        self.viewModel = viewModel;
        self.id = id;
        BehaviorDelegate.initialize();
    }

    //! Start or a tap does nothing here, but someone is still reading.
    public function onSelect() as Boolean {
        userActive();
        return false;
    }

    public function onNextPage() as Boolean {
        return self.page(1);
    }

    public function onPreviousPage() as Boolean {
        return self.page(-1);
    }

    private function page(step as Number) as Boolean {
        var next = pageAfter(self.id, step, detailsIdsFor(self.viewModel));
        var slide = step > 0 ? WatchUi.SLIDE_UP : WatchUi.SLIDE_DOWN;
        if (next == MAIN_PAGE) {
            DevLog.log("input", (step > 0 ? "next" : "previous") + " page -> main");
            WatchUi.popView(slide);
            return true;
        }
        self.id = next;
        DevLog.log("input", (step > 0 ? "next" : "previous") + " page -> details id=" + next);
        WatchUi.switchToView(new DetailsView(next, self.viewModel), self, slide);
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
