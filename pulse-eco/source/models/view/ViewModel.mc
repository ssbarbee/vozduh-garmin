import Toybox.Lang;

class ViewModel {
    public var loading as Boolean;
    public var showOnboarding as Boolean;
    public var error as String;
    public var overallModel as OverallModel?;
    public var cachedDate as Number?;
    //! The last fetch failed and nothing else says so: this watch has no toasts. The dashboard's
    //! footer does.
    public var updateFailed as Boolean = false;

    public function initialize(
        loading as Boolean,
        showOnboarding as Boolean,
        error as String,
        overallModel as OverallModel?,
        cachedDate as Number?
    ) {
        self.loading = loading;
        self.showOnboarding = showOnboarding;
        self.error = error;
        self.overallModel = overallModel;
        self.cachedDate = cachedDate;
    }
}
