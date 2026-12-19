import Toybox.Lang;
import Toybox.System;

//! Developer logs, printed to the simulator console (the output of `monkeydo`).
//! Each line is "HH:MM:SS [tag] message"; tags: app, state, screen:main, screen:details,
//! screen:menu, screen:glance, input, progress, cache, http, storage.
//!
//! Debug builds compile this module. Release builds (`monkeyc -r`) compile the no-op module
//! below instead. Arguments are still evaluated in release builds, so keep call sites cheap and
//! put expensive formatting inside this module (see `DevLogUi`).
(:debug, :glance)
module DevLog {
    //! For call sites on frequent paths: `if (DevLog.ON) { DevLog.log(...) }` skips building the
    //! message in release builds, where it would be thrown away.
    const ON = true;

    function log(tag as String, message as String) as Void {
        var t = System.getClockTime();
        System.println(
            Lang.format("$1$:$2$:$3$ [$4$] $5$", [
                t.hour.format("%02d"),
                t.min.format("%02d"),
                t.sec.format("%02d"),
                tag,
                message,
            ])
        );
    }

    //! Log the app's memory use, e.g. to check the glance against its 32-64 KB limit.
    function memory(tag as String) as Void {
        var stats = System.getSystemStats();
        log(tag, "memory used=" + stats.usedMemory + " total=" + stats.totalMemory);
    }

    //! Log "label = value", printing null safely.
    function value(tag as String, label as String, v as Object?) as Void {
        log(tag, label + " = " + (v == null ? "null" : v.toString()));
    }
}

(:release, :glance)
module DevLog {
    const ON = false;

    function log(tag as String, message as String) as Void {}

    function memory(tag as String) as Void {}

    function value(tag as String, label as String, v as Object?) as Void {}
}
