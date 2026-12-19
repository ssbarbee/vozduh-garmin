import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Lang;
import Toybox.Time;

//! Set by the menu's Refresh item: the next refresh skips the cache.
var refreshForced as Boolean = false;

class AppView extends WatchUi.View {
    private var _lines as Array<LineModel> = [];
    //! Set when there are readings: drawn as the dashboard instead of _lines.
    private var _dashboard as DashboardModel?;
    private var _progressBar as WatchUi.ProgressBar?;
    private var refreshOverall as Method;
    // Have to delay showing progress bar until Layout has been loaded otherwise it doesnt show
    // maybe we don't need layout?
    private var _queuedProgressBar as Boolean = false;
    //! Between onShow and onHide: a progress bar can be pushed right away.
    private var _visible as Boolean = false;
    function initialize(refreshOverall as Method) {
        View.initialize();
        self.refreshOverall = refreshOverall;
    }

    // Load your resources here
    function onLayout(dc as Dc) as Void {
        setLayout(Rez.Layouts.MainLayout(dc));
        DevLog.log("screen:main", "layout " + dc.getWidth() + "x" + dc.getHeight());
    }

    // Called when this View is brought to the foreground. Restore
    // the state of this View and prepare it to be shown. This includes
    // loading resources into memory.
    function onShow() as Void {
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
            // A fetch queues the progress bar through onLoading; a cache hit doesn't.
            self.refreshOverall.invoke(force);
        }
        if (self._queuedProgressBar) {
            self._showProgressBar();
        }
        _visible = true;
    }

    function onUpdate(dc as Dc) as Void {
        View.onUpdate(dc);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var dashboard = _dashboard;
        if (dashboard != null) {
            drawGauges(dc, dashboard);
            var items = layoutDashboard(dc, dashboard);
            for (var i = 0; i < items.size(); i++) {
                items[i].draw(dc);
            }
            DevLogUi.items("screen:main", items);
            var inSubscreen = subscreenTemperature(dc, dashboard);
            if (inSubscreen != null) {
                inSubscreen.draw(dc);
                DevLog.log("screen:main", "subscreen: " + inSubscreen.toString());
            }
            return;
        }

        var messages = layoutMessages(dc, _lines);
        for (var i = 0; i < messages.size(); i++) {
            messages[i].draw(dc);
        }
        DevLogUi.items("screen:main", messages);
    }

    // Called when this View is removed from the screen. Save the
    // state of this View here. This includes freeing resources from
    // memory.
    function onHide() as Void {
        _visible = false;
    }

    function hideProgressBar() as Void {
        DevLog.log("progress", "hide, open=" + (_progressBar != null));
        _queuedProgressBar = false;
        if (_progressBar != null) {
            _progressBar = null;
            WatchUi.popView(WatchUi.SLIDE_UP);
        }
    }

    //! Pushed now if the main view is showing (a retry from the main screen), else queued for onShow.
    function showProgressBar() as Void {
        if (_visible) {
            self._showProgressBar();
            return;
        }
        _queuedProgressBar = true;
        DevLog.log("progress", "queued");
    }

    function _showProgressBar() as Void {
        _queuedProgressBar = false;
        if (_progressBar != null) {
            return;
        }
        DevLog.log("progress", "push Fetching...");
        _progressBar = new WatchUi.ProgressBar("Fetching...", null);
        WatchUi.pushView(_progressBar, null, WatchUi.SLIDE_DOWN);
    }

    //! Update the view
    //! @param viewModel ViewModel information
    public function updateView(viewModel as ViewModel) as Void {
        _dashboard = buildDashboardModel(
            viewModel,
            cityName(getCitySettingValue()),
            Time.now().value()
        );
        _lines = buildMainLines(viewModel, cityName(getCitySettingValue()), isTouchScreen());
        DevLogUi.lines("screen:main", _lines);
        if (!viewModel.loading) {
            WatchUi.requestUpdate();
        }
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
        return lines;
    }
    if (viewModel.showOnboarding) {
        lines.add(new LineModel({ :text => "pulse.eco", :textColor => BRAND_COLOR }));
        lines.add(
            new LineModel({ :text => startHint(isTouch, "pick a city"), :textColor => HINT_COLOR })
        );
        return lines;
    }

    var error = viewModel.error;
    if (error.length() > 0) {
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
        // A quiet city (`"values": {}`): about a third of pulse.eco's cities at any time.
        lines.add(new LineModel({ :text => "No readings from " + cityLabel + " right now" }));
    }
    lines.add(new LineModel({ :text => startHint(isTouch, "retry"), :textColor => HINT_COLOR }));
    return lines;
}
