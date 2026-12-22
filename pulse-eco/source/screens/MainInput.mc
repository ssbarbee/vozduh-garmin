import Toybox.Lang;
import Toybox.System;

//! What Start or a tap does on the main screen. Pure, so tests can check every state.
enum {
    MAIN_ACTION_NONE,
    MAIN_ACTION_MENU,
    MAIN_ACTION_DETAILS,
    MAIN_ACTION_RETRY,
}

//! Loading: the details pages if last readings are on screen, else nothing. First run: the settings
//! menu. An error or no readings: fetch again, skipping the cache. Readings: the details pages.
function mainSelectAction(viewModel as ViewModel) as Number {
    if (viewModel.loading) {
        return detailsIdsFor(viewModel).size() > 0 ? MAIN_ACTION_DETAILS : MAIN_ACTION_NONE;
    }
    if (viewModel.showOnboarding) {
        return MAIN_ACTION_MENU;
    }
    if (viewModel.error.length() == 0 && detailsIdsFor(viewModel).size() > 0) {
        return MAIN_ACTION_DETAILS;
    }
    return MAIN_ACTION_RETRY;
}

//! What the select button is called on the watch's case: GPS on the 1-bit Instincts and the Descent
//! G1, Enter on the Instinct Crossover AMOLED, Start on the others (monkey.jungle's annotations).
(:color, :nohands)
function startButtonName() as String {
    return "Start";
}

(:mono, :hands)
function startButtonName() as String {
    return "Start";
}

(:mono, :nohands)
function startButtonName() as String {
    return "GPS";
}

(:color, :hands)
function startButtonName() as String {
    return "Enter";
}

//! "Tap to <what>" on touch screens, "Press Start to <what>" otherwise.
function startHint(isTouch as Boolean, what as String) as String {
    return (isTouch ? "Tap" : "Press " + startButtonName()) + " to " + what;
}

function isTouchScreen() as Boolean {
    return System.getDeviceSettings().isTouchScreen;
}
