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
            return;
        }

        var totalTextHeight = 0;
        for (var i = 0; i < _lines.size(); ++i) {
            var lineFont = _lines[i].font;
            var font = lineFont != null ? lineFont : Graphics.FONT_TINY;
            totalTextHeight = totalTextHeight + dc.getFontHeight(font);
        }

        var x = dc.getWidth() / 2;
        var y = dc.getHeight() / 2;
        y -= totalTextHeight / 2;

        for (var i = 0; i < _lines.size(); ++i) {
            var lineFont = _lines[i].font;
            var font = lineFont != null ? lineFont : Graphics.FONT_TINY;

            renderText({
                :dc => dc,
                :prefixText => _lines[i].prefixText,
                :text => _lines[i].text,
                :suffixText => _lines[i].suffixText,
                :prefixTextColor => _lines[i].prefixTextColor,
                :textColor => _lines[i].textColor,
                :suffixTextColor => _lines[i].suffixTextColor,
                :font => font,
                :x => x,
                :y => y,
            });

            y += dc.getFontHeight(font);
        }
    }

    // Called when this View is removed from the screen. Save the
    // state of this View here. This includes freeing resources from
    // memory.
    function onHide() as Void {}

    function hideProgressBar() as Void {
        DevLog.log("progress", "hide, open=" + (_progressBar != null));
        _queuedProgressBar = false;
        if (_progressBar != null) {
            _progressBar = null;
            WatchUi.popView(WatchUi.SLIDE_UP);
        }
    }

    function showProgressBar() as Void {
        _queuedProgressBar = true;
        DevLog.log("progress", "queued");
    }

    function _showProgressBar() as Void {
        DevLog.log("progress", "push Fetching...");
        _progressBar = new WatchUi.ProgressBar("Fetching...", null);
        WatchUi.pushView(_progressBar, null, WatchUi.SLIDE_DOWN);
    }

    //! Update the view
    //! @param viewModel ViewModel information
    public function updateView(viewModel as ViewModel) as Void {
        _dashboard = buildDashboardModel(viewModel, cityName(getCitySettingValue()));
        _lines = buildMainLines(viewModel, getCitySettingValue());
        DevLogUi.lines("screen:main", _lines);
        if (!viewModel.loading) {
            WatchUi.requestUpdate();
        }
    }
}

//! The main screen's messages (onboarding, errors, no data), top to bottom; readings go to the
//! dashboard. Depends only on its arguments, so tests can call it.
//! @param city the selected city id (pulse.eco subdomain)
function buildMainLines(viewModel as ViewModel, city as String?) as Array<LineModel> {
    var lines = [] as Array<LineModel>;
    if (viewModel.loading) {
        return lines;
    }
    if (viewModel.showOnboarding) {
        lines.add(
            new LineModel({
                :text => "Hold Menu Button to adjust",
                :font => Graphics.FONT_XTINY,
            })
        );
        return lines;
    }

    var error = viewModel.error;
    if (error.length() > 0) {
        lines.add(
            new LineModel({
                :text => error,
                :font => error.length() < 23 ? Graphics.FONT_TINY : Graphics.FONT_XTINY,
            })
        );
    }

    var overall = viewModel.overallModel;
    if (overall == null || overall.values == null) {
        return lines;
    }
    var values = overall.values;

    // Readings are drawn by the dashboard (ScreenLayout.mc); only say when there are none.
    if (parseReading(values.pm10) == null && parseReading(values.pm25) == null) {
        lines.add(
            new LineModel({
                :text => "No data right now",
                :font => Graphics.FONT_XTINY,
            })
        );
    }
    return lines;
}
