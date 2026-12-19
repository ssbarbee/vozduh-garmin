import Toybox.Lang;
import Toybox.Test;

// Tests run debug builds, so DevLogUi is the logging module here.
(:test)
function devLog_repeatedScreenDumpsAreSkipped(logger as Test.Logger) as Boolean {
    Test.assert(DevLogUi.changed("test:screen items", "2 item(s)\n  a\n  b"));
    Test.assert(!DevLogUi.changed("test:screen items", "2 item(s)\n  a\n  b"));
    // Another kind under the same tag keeps its own last dump.
    Test.assert(DevLogUi.changed("test:screen lines", "1 line(s)\n  x"));
    Test.assert(!DevLogUi.changed("test:screen items", "2 item(s)\n  a\n  b"));
    Test.assert(DevLogUi.changed("test:screen items", "2 item(s)\n  a\n  c"));
    return true;
}
