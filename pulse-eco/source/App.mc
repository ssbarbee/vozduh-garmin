import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Communications;
import Toybox.System;
import Toybox.Activity;

class App extends Application.AppBase {
    private var _view as AppView;
    private var _settingsDelegate as SettingsDelegate;
    private var viewModel as ViewModel;

    function initialize() {
        AppBase.initialize();
        _view = new AppView(method(:fetchOverallData));
        viewModel = new ViewModel(true, true, "", null, null);
        _settingsDelegate = new SettingsDelegate(viewModel);
    }

    // Return the initial view of your application here
    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [_view, _settingsDelegate];
    }

    // onStart() is called on application start up
    function onStart(state as Dictionary?) as Void {
        // var getAllSensorsService = new GetAllSensorsService(method(:handleOnGetAllSensorsSuccess), method(:handleOnGetAllSensorsError));
        // getAllSensorsService.makeRequest();
        var isOnboarded = getOnboardedValue();
        DevLog.log("app", "start onboarded=" + isOnboarded + " city=" + getCitySettingValue());
        if (isOnboarded) {
            self.fetchOverallData(false);
        } else {
            self.showOnboarding();
        }

        // Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
    }

    //! @param force skip the cache (menu: Refresh)
    function fetchOverallData(force as Boolean) as Void {
        DevLog.log("app", "fetch overall data force=" + force);
        var getOverallService = new GetOverallService(
            method(:handleOnGetOverallSuccess),
            method(:handleOnGetOverallError),
            method(:handleOnGetOverallLoading),
            getCitySettingValue()
        );
        getOverallService.makeRequest(force);
    }

    // function onPosition(info as Position.Info) as Void {
    // var myLocation = info.position.toDegrees();
    // System.println("Latitude: " + myLocation[0]); // e.g. 38.856147
    // System.println("Longitude: " + myLocation[1]); // e.g -94.800953
    // }

    // onStop() is called when your application is exiting
    function onStop(state as Dictionary?) as Void {
        DevLog.log("app", "stop");
        // Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
    }

    function showOnboarding() {
        self.viewModel.loading = false;
        self.viewModel.showOnboarding = true;
        self.viewModel.error = "";
        self.updateUi();
    }

    // function handleOnGetAllSensorsSuccess(sensors as Array<SensorModel>) {
    //     self.viewModel.loading = false;
    //     self.viewModel.showOnboarding = false;
    //     self.viewModel.error = "";
    //     self.updateUi();
    // }

    // function handleOnGetAllSensorsError() {
    //     self.viewModel.loading = false;
    //     self.viewModel.showOnboarding = false;
    //     self.viewModel.error = "error happened...";
    //     self.updateUi();
    // }

    function handleOnGetOverallSuccess(
        overallModel as OverallModel,
        cached as Boolean,
        cachedDate as Number
    ) {
        DevLog.log("app", "overall success cached=" + cached + " cachedDate=" + cachedDate);
        self._view.hideProgressBar();
        self.viewModel.loading = false;
        self.viewModel.showOnboarding = false;
        self.viewModel.error = "";
        self.viewModel.overallModel = overallModel;
        self.viewModel.cachedDate = cachedDate;
        self.updateUi();
    }

    function handleOnGetOverallLoading() {
        DevLog.log("app", "overall loading");
        self._view.showProgressBar();
    }

    function handleOnGetOverallError(errorMessage as String) {
        DevLog.log("app", "overall error: " + errorMessage);
        self.viewModel.loading = false;
        self.viewModel.showOnboarding = false;
        self.viewModel.error = errorMessage;
        self.viewModel.overallModel = null;
        self._view.hideProgressBar();
        self.updateUi();
    }

    function updateUi() {
        DevLog.viewModel(self.viewModel);
        _view.updateView(self.viewModel);
    }
}

function getApp() as App {
    return Application.getApp() as App;
}
