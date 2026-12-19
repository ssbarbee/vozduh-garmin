import Toybox.Lang;

//! DevLog helpers for the widget's screens. Not (:glance): they use classes the glance process
//! doesn't load. Release builds compile the no-op module below.
(:debug)
module DevLogUi {
    //! The last dump logged per tag. Created on first use: a dictionary literal here would be
    //! built at startup in the glance process too.
    var lastDump as Dictionary<String, String>? = null;

    //! True when dump differs from the last one logged under key, which it then becomes. Screens
    //! redraw several times a second, and a watch keeps only ~5 KB of log (APPS/LOGS/<app>.TXT,
    //! one .BAK), so repeats would push out everything else.
    function changed(key as String, dump as String) as Boolean {
        var dumps = lastDump;
        if (dumps == null) {
            dumps = ({}) as Dictionary<String, String>;
            lastDump = dumps;
        }
        var last = dumps.get(key);
        if (last != null && last.equals(dump)) {
            return false;
        }
        dumps.put(key, dump);
        return true;
    }

    //! Log the text lines a screen is about to draw, with their colors (unless unchanged).
    function lines(tag as String, items as Array<LineModel>) as Void {
        var rows = [] as Array<String>;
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
            rows.add(
                "  " +
                    i +
                    ": '" +
                    text +
                    "'" +
                    (color != null ? " color=#" + color.format("%06X") : "")
            );
        }
        logRows(tag, "lines", items.size() + " line(s)", rows);
    }

    //! Log header and rows, or nothing when they repeat the last dump of this kind for tag.
    function logRows(
        tag as String,
        kind as String,
        header as String,
        rows as Array<String>
    ) as Void {
        var dump = header;
        for (var i = 0; i < rows.size(); i++) {
            dump += "\n" + rows[i];
        }
        if (!changed(tag + " " + kind, dump)) {
            return;
        }
        DevLog.log(tag, header);
        for (var i = 0; i < rows.size(); i++) {
            DevLog.log(tag, rows[i]);
        }
    }

    //! Log the shared ViewModel state.
    function viewModel(vm as ViewModel) as Void {
        var cachedDate = vm.cachedDate;
        DevLog.log(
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

    //! Log the text items a layout draws, one per line (unless unchanged).
    function items(tag as String, items as Array<TextItem>) as Void {
        var rows = [] as Array<String>;
        for (var i = 0; i < items.size(); i++) {
            rows.add("  " + i + ": " + items[i].toString());
        }
        logRows(tag, "items", items.size() + " item(s)", rows);
    }
}

(:release)
module DevLogUi {
    function lines(tag as String, items as Array<LineModel>) as Void {}

    function viewModel(vm as ViewModel) as Void {}

    function items(tag as String, items as Array<TextItem>) as Void {}
}
