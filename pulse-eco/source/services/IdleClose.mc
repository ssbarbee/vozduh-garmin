import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

//! The app closes itself after this long without input: opened from the glance list, a forgotten
//! widget otherwise stays up until the next look at the watch (seen on a fr955).
const IDLE_CLOSE_MS = 90 * 1000;

//! The deepest the screens stack: main, settings menu, country list, city list.
const MAX_OPEN_VIEWS = 4;

var idleClose as IdleClose? = null;

//! The user did something, or a screen came up: start the 90 seconds over. Every input handler
//! and view onShow calls it. Scrolling inside a system menu can't: the watch doesn't report it,
//! so there the time runs from opening the menu or the last pick.
function userActive() as Void {
    var idle = idleClose;
    if (idle == null) {
        idle = new IdleClose();
        idleClose = idle;
    }
    idle.restart();
}

//! The countdown behind userActive. A one-shot timer, so an open app does no extra work.
class IdleClose {
    private var _timer as Timer.Timer;
    //! Views closed so far; above 0 the app is on its way out.
    private var _closed as Number = 0;

    function initialize() {
        _timer = new Timer.Timer();
    }

    function restart() as Void {
        if (_closed > 0) {
            return;
        }
        _timer.stop();
        _timer.start(method(:close), IDLE_CLOSE_MS, false);
    }

    //! Leave the way Back does: close the top view, then the next, until the main one goes and the
    //! app ends. Not System.exit() right away: after it the simulator hangs on the next launch.
    function close() as Void {
        if (_closed == 0) {
            DevLog.log("app", "idle for " + IDLE_CLOSE_MS / 1000 + " s -> close");
            // Closing the settings menu saves its pick; closing the app over it must too.
            savePickedCity();
        }
        if (_closed == MAX_OPEN_VIEWS) {
            System.exit();
        }
        _closed++;
        _timer.start(method(:close), 100, false);
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}
