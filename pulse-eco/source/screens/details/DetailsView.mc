import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Lang;
import Toybox.Time;

//! One pollutant (DETAILS_PM10 or DETAILS_PM25) with its reading and a health message.
class DetailsView extends WatchUi.View {
    private var detailsId as Number;
    private var viewModel as ViewModel;
    hidden var _textArea as WatchUi.TextArea?;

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

    // Load your resources here
    function onLayout(dc as Dc) as Void {
        var message = detailsMessage(detailsId, parseReading(rawReading()));
        DevLog.log("screen:details", "layout id=" + detailsId + " message='" + message + "'");
        _textArea = new WatchUi.TextArea({
            :text => message,
            :color => Graphics.COLOR_WHITE,
            :font => [Graphics.FONT_XTINY],
            :locX => WatchUi.LAYOUT_HALIGN_CENTER,
            :locY => (dc.getHeight() * 1) / 3.3,
            :width => (dc.getWidth() * 5.3) / 6,
            :height => dc.getHeight(),
        });
    }

    function onShow() as Void {
        DevLog.log("screen:details", "show id=" + detailsId);
    }

    function onUpdate(dc as Dc) as Void {
        View.onUpdate(dc);
        dc.clear();

        var raw = rawReading();
        var value = parseReading(raw);
        if (value != null) {
            var isPm25 = detailsId == DETAILS_PM25;
            var color = isPm25
                ? getPollutionPM25ColorValue(value)
                : getPollutionPM10ColorValue(value);
            DevLog.log(
                "screen:details",
                "draw " + (isPm25 ? "pm25" : "pm10") + "=" + raw + " color=#" + color.format("%06X")
            );
            renderText({
                :dc => dc,
                :prefixText => isPm25 ? "pm25: " : "pm10: ",
                :text => raw,
                :suffixText => " μg/m3",
                :textColor => color,
                :font => Graphics.FONT_XTINY,
                :y => dc.getHeight() / 5,
            });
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
    var good = 0;
    var moderate = 0;
    var bad = 0;
    var veryBad = 0;
    if (detailsId == DETAILS_PM10) {
        if (value == null) {
            return "No PM10 reading right now.";
        }
        good = PM10_GOOD_AIR_QUALITY_UPPER_BOUND;
        moderate = PM10_MODERATE_AIR_QUALITY_UPPER_BOUND;
        bad = PM10_BAD_AIR_QUALITY_UPPER_BOUND;
        veryBad = PM10_VERY_BAD_AIR_QUALITY_UPPER_BOUND;
    } else if (detailsId == DETAILS_PM25) {
        if (value == null) {
            return "No PM2.5 reading right now.";
        }
        good = PM25_GOOD_AIR_QUALITY_UPPER_BOUND;
        moderate = PM25_MODERATE_AIR_QUALITY_UPPER_BOUND;
        bad = PM25_BAD_AIR_QUALITY_UPPER_BOUND;
        veryBad = PM25_VERY_BAD_AIR_QUALITY_UPPER_BOUND;
    } else {
        return "Not supported details view.";
    }

    if (value > veryBad) {
        return "Hazardous air quality! This would trigger a health warnings of emergency conditions. The entire population is more likely to be affected!";
    }
    if (value > bad) {
        return "Very bad air quality. Everyone may begin to experience some adverse health effects, and members of the sensitive groups may experience more serious effects.";
    }
    if (value > moderate) {
        return "Bad air quality. Unhealthy for Sensitive Groups, people with heart lung disease, older adults and children.";
    }
    if (value > good) {
        return "Moderate air quality. Air quality is acceptable; however, for some pollutants there may be a moderate health concern for a very small number of people.";
    }
    return "Good air quality. Air quality is considered satisfactory, and air pollution poses little or no risk";
}
