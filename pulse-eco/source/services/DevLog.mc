import Toybox.Lang;
import Toybox.System;

//! Developer logs, printed to the simulator console (the output of `monkeydo`).
//! Each line is "HH:MM:SS [tag] message"; tags: app, state, screen:main, screen:details,
//! screen:menu, screen:glance, input, progress, cache, http, storage.
//!
//! Debug builds compile this module. Release builds (`monkeyc -r`) compile the no-op module
//! below instead. Arguments are still evaluated in release builds, so keep call sites cheap and
//! put expensive formatting inside this module (see `lines` and `viewModel`).
(:debug, :glance)
module DevLog {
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

    //! Log the text items a layout draws, one per line.
    function items(tag as String, items as Array<TextItem>) as Void {
        log(tag, items.size() + " item(s)");
        for (var i = 0; i < items.size(); i++) {
            log(tag, "  " + i + ": " + items[i].toString());
        }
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

    //! Log the text lines a screen is about to draw, with their colors.
    function lines(tag as String, items as Array<LineModel>) as Void {
        log(tag, items.size() + " line(s)");
        for (var i = 0; i < items.size(); i++) {
            var line = items[i];
            var text = "";
            if (line.prefixText != null) {
                text += line.prefixText;
            }
            if (line.text != null) {
                text += line.text;
            }
            if (line.suffixText != null) {
                text += line.suffixText;
            }
            var color = line.textColor;
            log(
                tag,
                "  " +
                    i +
                    ": '" +
                    text +
                    "'" +
                    (color != null ? " color=#" + color.format("%06X") : "")
            );
        }
    }

    //! Log the shared ViewModel state.
    function viewModel(vm as ViewModel) as Void {
        var cachedDate = vm.cachedDate;
        log(
            "state",
            "loading=" +
                vm.loading +
                " onboarding=" +
                vm.showOnboarding +
                " error='" +
                vm.error +
                "' hasData=" +
                (vm.overallModel != null) +
                " cachedDate=" +
                (cachedDate != null ? cachedDate.toString() : "null")
        );
    }
}

(:release, :glance)
module DevLog {
    function log(tag as String, message as String) as Void {}

    function memory(tag as String) as Void {}

    function items(tag as String, items as Array<TextItem>) as Void {}

    function value(tag as String, label as String, v as Object?) as Void {}

    function lines(tag as String, items as Array<LineModel>) as Void {}

    function viewModel(vm as ViewModel) as Void {}
}
