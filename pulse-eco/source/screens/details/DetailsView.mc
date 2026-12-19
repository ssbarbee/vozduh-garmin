import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Lang;
import Toybox.Time;

//! One pollutant (DETAILS_PM10 or DETAILS_PM25) with its reading and a health message.
class DetailsView extends WatchUi.View {
    private var detailsId as Number;
    private var viewModel as ViewModel;
    hidden var _textArea as WatchUi.TextArea?;
    private var _layout as DetailsLayout?;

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

    function onLayout(dc as Dc) as Void {
        var value = parseReading(rawReading());
        var layout = layoutDetails(dc, detailsId, value);
        _layout = layout;
        var message = detailsMessage(detailsId, value);
        var box = layout.messageBox;
        DevLog.log("screen:details", "layout id=" + detailsId + " message='" + message + "'");
        _textArea = new WatchUi.TextArea({
            :text => message,
            :color => Graphics.COLOR_WHITE,
            :font => [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY],
            :justification => Graphics.TEXT_JUSTIFY_CENTER,
            :locX => box[0],
            :locY => box[1],
            :width => box[2],
            :height => box[3],
        });
    }

    function onShow() as Void {
        DevLog.log("screen:details", "show id=" + detailsId);
    }

    function onUpdate(dc as Dc) as Void {
        View.onUpdate(dc);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var layout = _layout;
        if (layout != null) {
            for (var i = 0; i < layout.items.size(); i++) {
                layout.items[i].draw(dc);
            }
            DevLogUi.items("screen:details", layout.items);
            DevLog.value("screen:details", "message box", layout.messageBox);
        }
        var textArea = _textArea;
        if (textArea != null) {
            textArea.draw(dc);
        }
    }

    function onHide() as Void {}
}

//! The health message for a details page. Depends only on its arguments, so tests can call it.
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
            "Good air quality. Air pollution poses little or no risk.",
            "Moderate air quality. Acceptable, but a moderate health concern for a very small number of people.",
            "Bad air quality. Unhealthy for sensitive groups: people with heart or lung disease, older adults and children.",
            "Very bad air quality. Everyone may feel health effects, sensitive groups more seriously.",
            "Hazardous air quality! Health warning of emergency conditions: everyone is likely to be affected.",
        ] as Array<String>
    )[airQualityLevel(detailsId, value)];
}
