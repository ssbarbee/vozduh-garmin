import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Lang;
import Toybox.Time;

//! One pollutant (DETAILS_PM10 or DETAILS_PM25) with its reading and a health message.
class DetailsView extends WatchUi.View {
    private var detailsId as Number;
    private var viewModel as ViewModel;
    //! Laid out on the first draw, and again when the reading changes (a fetch that was running
    //! when the page opened lands while it is on screen).
    private var _items as Array<TextItem>? = null;
    private var _value as Number? = null;
    //! The running layout search (searchLayout); the old items stay up until it is over.
    private var _search as LayoutSearch? = null;

    function initialize(detailsId as Number, viewModel as ViewModel) {
        self.detailsId = detailsId;
        self.viewModel = viewModel;
        View.initialize();
    }

    //! The raw reading for this page ("23", "N/A" or null).
    private function rawReading() as String? {
        var overall = viewModel.overallModel;
        if (overall == null || overall.values == null) {
            return null;
        }
        return detailsId == DETAILS_PM25 ? overall.values.pm25 : overall.values.pm10;
    }

    function onShow() as Void {
        userActive();
        parkHands(self);
        DevLog.log("screen:details", "show id=" + detailsId);
    }

    function onUpdate(dc as Dc) as Void {
        var value = parseReading(rawReading());
        if ((_items == null && _search == null) || value != _value) {
            _value = value;
            _search = new DetailsSearch(detailsId, value);
        }
        var search = _search;
        var found = search != null ? searchLayout(dc, search) : null;
        if (search != null && found == null) {
            WatchUi.requestUpdate();
        }
        if (found != null) {
            _items = found;
            _search = null;
            if (DevLog.ON) {
                DevLog.log(
                    "screen:details",
                    "layout id=" + detailsId + " message='" + detailsMessage(detailsId, value) + "'"
                );
            }
            DevLogUi.items("screen:details", found);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var items = _items;
        for (var i = 0; items != null && i < items.size(); i++) {
            items[i].draw(dc);
        }
    }

    function onHide() as Void {}
}

//! The health message for a details page: the level first (color alone isn't enough, and 1-bit
//! watches have none), then what it means for exercise outside, after the EPA's AQI activity
//! guidance for particle pollution and the EEA's European Air Quality Index advice. Keep each under ~50 characters: under the big
//! reading a 260 px round screen has three rows of FONT_SMALL, narrowing toward the bottom, and
//! layout_detailsShowTheWholeMessage fails when a message needs the smallest font there. Depends
//! only on its arguments, so tests can call it.
//! @param value the parsed reading, or null when the city doesn't report it right now
function detailsMessage(detailsId as Number, value as Number?) as String {
    if (detailsId != DETAILS_PM10 && detailsId != DETAILS_PM25) {
        return "Not supported details view.";
    }
    if (value == null) {
        return detailsId == DETAILS_PM10
            ? "No PM10 reading right now."
            : "No PM2.5 reading right now.";
    }
    return (
        [
            "Good air quality. Great for outdoor exercise.",
            "Moderate air quality. Most can exercise outside.",
            "Bad air quality. Avoid hard exercise outdoors.",
            "Very bad air quality. Exercise indoors instead.",
            "Hazardous air quality! Avoid all outdoor activity.",
        ] as Array<String>
    )[airQualityLevel(detailsId, value)];
}
