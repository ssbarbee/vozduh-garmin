import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Communications;
import Toybox.System;
import Toybox.Activity;

//! (:glance) because the glance process starts this class too. It runs initialize, onStart,
//! getGlanceView and onStop there, and loads no other code, so the full UI is built only in
//! getInitialView.
(:glance)
class App extends Application.AppBase {
    private var _view as AppView?;
    // Created in getInitialView: a field initializer would run in the glance process too.
    private var viewModel as ViewModel?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        DevLog.log(
            "app",
            "start onboarded=" + getOnboardedValue() + " city=" + getCitySettingValue()
        );
    }

    //! The full widget (not called for the glance)
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var viewModel = new ViewModel(true, true, "", null, null);
        self.viewModel = viewModel;
        var view = new AppView(method(:fetchOverallData));
        _view = view;
        var delegate = new SettingsDelegate(viewModel);
        if (getOnboardedValue()) {
            self.fetchOverallData(false);
        } else {
            self.showOnboarding();
        }
        return [view, delegate];
    }

    function getGlanceView() as
        [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null
    {
        DevLog.log("app", "glance view");
        return [new PulseGlanceView()];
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

    function onStop(state as Dictionary?) as Void {
        DevLog.log("app", "stop");
    }

    function showOnboarding() {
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
    ) {
        DevLog.log("app", "overall success cached=" + cached + " cachedDate=" + cachedDate);
        var vm = self.viewModel;
        if (vm == null) {
            return;
        }
        var view = self._view;
        if (view != null) {
            view.hideProgressBar();
        }
        vm.loading = false;
        vm.showOnboarding = false;
        vm.error = "";
        vm.overallModel = overallModel;
        vm.cachedDate = cachedDate;
        self.updateUi();
    }

    function handleOnGetOverallLoading() {
        DevLog.log("app", "overall loading");
        var view = self._view;
        if (view != null) {
            view.showProgressBar();
        }
    }

    function handleOnGetOverallError(errorMessage as String) {
        var vm = self.viewModel;
        if (vm == null) {
            return;
        }
        DevLog.log("app", "overall error: " + errorMessage);
        vm.loading = false;
        vm.showOnboarding = false;
        vm.error = errorMessage;
        vm.overallModel = null;
        var view = self._view;
        if (view != null) {
            view.hideProgressBar();
        }
        self.updateUi();
    }

    function updateUi() {
        var vm = self.viewModel;
        if (vm == null) {
            return;
        }
        DevLog.viewModel(vm);
        var view = self._view;
        if (view != null) {
            view.updateView(vm);
        }
    }
}

function getApp() as App {
    return Application.getApp() as App;
}
