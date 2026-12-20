import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! The app's name, as on the onboarding screen and the glance. Keep it equal
//! to AppName in resources/strings/strings.xml (app_nameMatchesResource checks). pulse.eco is the
//! data source, credited in the Store listing, not the app's name: the app isn't affiliated with it.
(:glance)
const APP_NAME = "vozduh.eco";

//! (:glance) because the glance process starts this class too: it runs initialize, onStart,
//! getGlanceView and onStop there and loads only (:glance) code. Keep this class small (its code
//! counts against the glance's 32-64 KB); the full widget lives in Widget.
(:glance)
class App extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        if (DevLog.ON) {
            DevLog.log(
                "app",
                "start onboarded=" + getOnboardedValue() + " city=" + getCitySettingValue()
            );
        }
    }

    function onStop(state as Dictionary?) as Void {
        DevLog.log("app", "stop");
    }

    //! The full widget (not called for the glance). The view and delegate keep it alive through
    //! their callbacks.
    function getInitialView() as [Views] or [Views, InputDelegates] {
        return (new Widget()).start();
    }

    function getGlanceView() as
        [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null
    {
        DevLog.log("app", "glance view");
        return [new PulseGlanceView()];
    }
}
