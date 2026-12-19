import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! (:glance) because the glance process starts this class too: it runs initialize, onStart,
//! getGlanceView and onStop there and loads only (:glance) code. Keep this class small (its code
//! counts against the glance's 32-64 KB); the full widget lives in Widget.
(:glance)
class App extends Application.AppBase {
    private var _widget as Widget?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        DevLog.log(
            "app",
            "start onboarded=" + getOnboardedValue() + " city=" + getCitySettingValue()
        );
    }

    function onStop(state as Dictionary?) as Void {
        DevLog.log("app", "stop");
    }

    //! The full widget (not called for the glance)
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var widget = new Widget();
        _widget = widget;
        return widget.start();
    }

    function getGlanceView() as
        [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null
    {
        DevLog.log("app", "glance view");
        return [new PulseGlanceView()];
    }
}
