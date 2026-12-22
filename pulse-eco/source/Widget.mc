import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.WatchUi;

//! The full widget: owns the shared ViewModel and the main view, and handles the service
//! callbacks. Created by App.getInitialView, so none of this loads in the glance process.
class Widget {
    private var _view as AppView?;
    private var viewModel as ViewModel?;

    function initialize() {}

    //! Build the main view and its delegate, and fetch (or ask to onboard).
    function start() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var viewModel = new ViewModel(true, true, "", null, null);
        self.viewModel = viewModel;
        var view = new AppView(method(:fetchOverallData));
        _view = view;
        var delegate = new SettingsDelegate(viewModel, method(:fetchOverallData));
        refreshPlaceDetails();
        if (DevLog.ON) {
            DevLog.memory("app");
        }
        if (getOnboardedValue()) {
            self.fetchOverallData(false);
        } else {
            self.showOnboarding();
        }
        return [view, delegate];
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

    function showOnboarding() as Void {
        var vm = self.viewModel;
        if (vm == null) {
            return;
        }
        vm.loading = false;
        vm.showOnboarding = true;
        vm.error = "";
        self.updateUi();
    }

    function handleOnGetOverallSuccess(
        overallModel as OverallModel,
        cached as Boolean,
        cachedDate as Number
    ) as Void {
        DevLog.log("app", "overall success cached=" + cached + " cachedDate=" + cachedDate);
        var vm = self.viewModel;
        if (vm == null) {
            return;
        }
        vm.loading = false;
        vm.showOnboarding = false;
        vm.error = "";
        vm.overallModel = overallModel;
        vm.cachedDate = cachedDate;
        vm.updateFailed = false;
        self.updateUi();
    }

    //! A fetch started: the city's last response, however old, stays on screen while the new one
    //! loads ("updating..." in the footer), or "Fetching <city>..." when there is none. No progress
    //! bar: pushing and popping one for a sub-second fetch made the screen jump on every open.
    function handleOnGetOverallLoading() as Void {
        DevLog.log("app", "overall loading");
        var vm = self.viewModel;
        if (vm == null) {
            return;
        }
        var city = getCitySettingValue();
        vm.loading = true;
        vm.showOnboarding = false;
        vm.error = "";
        vm.overallModel = loadOverallCache(city);
        vm.cachedDate = Storage.getValue(overallCacheDateKey(city)) as Number?;
        self.updateUi();
    }

    function handleOnGetOverallError(code as Number) as Void {
        var vm = self.viewModel;
        if (vm == null) {
            return;
        }
        var errorMessage = errorCodeMessage(code);
        DevLog.log("app", "overall error " + code + ": " + errorMessage);
        // Offline or a server hiccup: the last readings (their time shows how old) beat an error.
        var city = getCitySettingValue();
        var cached = loadOverallCache(city);
        var cachedDate = Storage.getValue(overallCacheDateKey(city)) as Number?;
        if (cached != null && cachedDate != null) {
            DevLog.log("app", "showing cached data from " + cachedDate + " instead");
            self.handleOnGetOverallSuccess(cached, true, cachedDate);
            if (!canShowToast()) {
                vm.updateFailed = true;
                self.updateUi();
            }
            var view = self._view;
            if (view != null) {
                view.showToastLater(errorToast(code));
            }
            return;
        }
        vm.loading = false;
        vm.showOnboarding = false;
        vm.error = errorMessage;
        vm.overallModel = null;
        self.updateUi();
    }

    function updateUi() as Void {
        var vm = self.viewModel;
        if (vm == null) {
            return;
        }
        DevLogUi.viewModel(vm);
        var view = self._view;
        if (view != null) {
            view.updateView(vm);
        }
    }
}
