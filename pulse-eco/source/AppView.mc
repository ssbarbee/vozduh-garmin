import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Lang;
import Toybox.Time;

//! Set by the menu's Refresh item: the next refresh skips the cache.
var refreshForced as Boolean = false;

class AppView extends WatchUi.View {
    //! Set when there are readings: the dashboard on screen, for its gauges.
    private var _dashboard as DashboardModel?;
    //! The laid-out screen, reused by every onUpdate: the layout search measures text in several
    //! fonts, too slow to repeat on each frame of the slide-in animation.
    private var _items as Array<TextItem>? = null;
    //! The search for the next screen, started by updateView and run by the draws after it
    //! (searchLayout); the old screen stays up until it is over.
    private var _search as LayoutSearch? = null;
    private var _nextDashboard as DashboardModel? = null;
    //! The temperature inside an Instinct's subscreen window, laid out with _items.
    private var _inSubscreen as TextItem? = null;
    //! A toast waiting for the next draw (showToastLater).
    private var _toast as String? = null;
    private var refreshOverall as Method;

    function initialize(refreshOverall as Method) {
        View.initialize();
        self.refreshOverall = refreshOverall;
        // Watches with only a select and a back button (vivoactive 6, Venu 4, Venu X1, Approach
        // S72) have no menu button: this shows their swipe-in menu hint, and the swipe calls
        // SettingsDelegate.onActionMenu.
        if (self has :setActionMenuIndicator) {
            setActionMenuIndicator({ :enabled => true });
        }
    }

    function onLayout(dc as Dc) as Void {
        DevLog.log("screen:main", "layout " + dc.getWidth() + "x" + dc.getHeight());
    }

    //! Back from the settings menu with a new city or Refresh: fetch (see setRefreshOverall).
    function onShow() as Void {
        userActive();
        parkHands(self);
        var isOnboarded = getOnboardedValue();
        var refreshOverall = getRefreshOverall();
        DevLog.log(
            "screen:main",
            "show onboarded=" + isOnboarded + " refreshOverall=" + refreshOverall
        );
        if (isOnboarded and refreshOverall) {
            setRefreshOverall(false);
            var force = refreshForced;
            refreshForced = false;
            self.refreshOverall.invoke(force);
        }
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var search = _search;
        if (search != null) {
            var found = searchLayout(dc, search);
            if (found == null) {
                WatchUi.requestUpdate();
            } else {
                show(dc, found);
            }
        }
        var dashboard = _dashboard;
        if (dashboard != null) {
            drawGauges(dc, dashboard);
        }
        var items = _items;
        for (var i = 0; items != null && i < items.size(); i++) {
            items[i].draw(dc);
        }
        var inSubscreen = _inSubscreen;
        if (inSubscreen != null) {
            inSubscreen.draw(dc);
        }
        var toast = _toast;
        if (toast != null && WatchUi has :showToast) {
            _toast = null;
            WatchUi.showToast(toast, null);
        }
    }

    //! The search is over: these items are the screen from now on.
    private function show(dc as Dc, items as Array<TextItem>) as Void {
        _search = null;
        _items = items;
        var dashboard = _nextDashboard;
        _dashboard = dashboard;
        _inSubscreen = dashboard != null ? subscreenTemperature(dc, dashboard) : null;
        DevLogUi.items("screen:main", items);
        if (_inSubscreen != null) {
            DevLog.log("screen:main", "subscreen: " + (_inSubscreen as TextItem).toString());
        }
    }

    //! Show a toast once this screen has drawn: with no phone the request fails at once, inside
    //! getInitialView, before any view is up. Watches without toasts (canShowToast) say it in the
    //! footer instead (ViewModel.updateFailed).
    public function showToastLater(text as String) as Void {
        if (canShowToast()) {
            _toast = text;
            WatchUi.requestUpdate();
        }
    }

    //! Update the view
    //! @param viewModel ViewModel information
    public function updateView(viewModel as ViewModel) as Void {
        // The stored name, not cityName(): that would build the city table on every open.
        var cityLabel = getCityNameSettingValue();
        var dashboard = buildDashboardModel(viewModel, cityLabel, Time.now().value());
        _nextDashboard = dashboard;
        if (dashboard != null) {
            _search = new DashboardSearch(dashboard);
        } else {
            var lines = buildMainLines(viewModel, cityLabel, isTouchScreen());
            DevLogUi.lines("screen:main", lines);
            _search = new MessagesSearch(lines);
        }
        WatchUi.requestUpdate();
    }
}

//! The main screen's messages (onboarding, errors, no data), top to bottom, each followed by what
//! Start or a tap does there (mainSelectAction); readings go to the dashboard. Depends only on its
//! arguments, so tests can call it.
//! @param cityLabel the city's display name, for the no-readings message
//! @param isTouch word the hints for a touch screen ("Tap to ...")
function buildMainLines(
    viewModel as ViewModel,
    cityLabel as String,
    isTouch as Boolean
) as Array<LineModel> {
    var lines = [] as Array<LineModel>;
    if (viewModel.loading) {
        // Shown only without saved readings; with them the dashboard shows those, updating.
        lines.add(new LineModel({ :text => "Fetching " + cityLabel + "..." }));
        return lines;
    }
    if (viewModel.showOnboarding) {
        lines.add(new LineModel({ :text => APP_NAME, :textColor => BRAND_COLOR }));
        lines.add(
            new LineModel({ :text => startHint(isTouch, "pick a city"), :textColor => HINT_COLOR })
        );
        return lines;
    }

    var error = viewModel.error;
    if (error.length() > 0) {
        // Connection and server errors aren't about the city: no name over them.
        lines.add(new LineModel({ :text => error }));
    } else {
        // Readings are drawn by the dashboard (ScreenLayout.mc); only say when there are none.
        var overall = viewModel.overallModel;
        var values = overall == null ? null : overall.values;
        if (
            values != null &&
            (parseReading(values.pm10) != null || parseReading(values.pm25) != null)
        ) {
            return lines;
        }
        // A quiet city (`"values": {}`, about a third of pulse.eco's cities at any time): this
        // one is about the city, so its name goes on top, as on the dashboard.
        lines.add(new LineModel({ :text => cityLabel, :textColor => HINT_COLOR, :header => true }));
        lines.add(new LineModel({ :text => "No readings right now" }));
    }
    lines.add(new LineModel({ :text => startHint(isTouch, "retry"), :textColor => HINT_COLOR }));
    return lines;
}
