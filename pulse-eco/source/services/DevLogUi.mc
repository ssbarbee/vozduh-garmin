import Toybox.Lang;

//! DevLog helpers for the widget's screens. Not (:glance): they use classes the glance process
//! doesn't load. Release builds compile the no-op module below.
(:debug)
module DevLogUi {
    //! Log the text lines a screen is about to draw, with their colors.
    function lines(tag as String, items as Array<LineModel>) as Void {
        DevLog.log(tag, items.size() + " line(s)");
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
            DevLog.log(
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

    //! Log the text items a layout draws, one per line.
    function items(tag as String, items as Array<TextItem>) as Void {
        DevLog.log(tag, items.size() + " item(s)");
        for (var i = 0; i < items.size(); i++) {
            DevLog.log(tag, "  " + i + ": " + items[i].toString());
        }
    }
}

(:release)
module DevLogUi {
    function lines(tag as String, items as Array<LineModel>) as Void {}

    function viewModel(vm as ViewModel) as Void {}

    function items(tag as String, items as Array<TextItem>) as Void {}
}
