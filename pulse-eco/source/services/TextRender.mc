import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Lang;

function renderText(
    params as
        {
            :dc as Dc,
            :prefixText as String?,
            :text as String?,
            :suffixText as String?,
            :prefixTextColor as Number?,
            :textColor as Number?,
            :suffixTextColor as Number?,
            :font as FontType?,
            :x as Number?,
            :y as Number?,
        }
) as Void {
    var dc = params.get(:dc) as Dc;
    var xParam = params.get(:x);
    var x = xParam != null ? xParam : dc.getWidth() / 2;
    var yParam = params.get(:y);
    var y = yParam != null ? yParam : dc.getHeight() / 2;
    var fontParam = params.get(:font);
    var font = fontParam != null ? fontParam : Graphics.FONT_TINY;

    var prefixTextParam = params.get(:prefixText);
    var prefixText = prefixTextParam != null ? prefixTextParam : "";
    var textParam = params.get(:text);
    var text = textParam != null ? textParam : "";
    var suffixTextParam = params.get(:suffixText);
    var suffixText = suffixTextParam != null ? suffixTextParam : "";

    var prefixTextColorParam = params.get(:prefixTextColor);
    var prefixTextColor =
        prefixTextColorParam != null ? prefixTextColorParam : Graphics.COLOR_WHITE;
    var textColorParam = params.get(:textColor);
    var textColor = textColorParam != null ? textColorParam : Graphics.COLOR_WHITE;
    var suffixTextColorParam = params.get(:suffixTextColor);
    var suffixTextColor =
        suffixTextColorParam != null ? suffixTextColorParam : Graphics.COLOR_WHITE;

    var prefixTextWidth = dc.getTextWidthInPixels(prefixText, font);
    var textWidth = dc.getTextWidthInPixels(text, font);

    if (prefixText.length() > 0 and text.length() > 0 and suffixText.length() > 0) {
        dc.setColor(prefixTextColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - prefixTextWidth, y, font, prefixText, Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(suffixTextColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + textWidth, y, font, suffixText, Graphics.TEXT_JUSTIFY_LEFT);
    }

    if (prefixText.length() > 0 and text.length() > 0 and suffixText.length() == 0) {
        dc.setColor(prefixTextColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - prefixTextWidth, y, font, prefixText, Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_LEFT);
    }

    if (prefixText.length() == 0 and text.length() > 0 and suffixText.length() == 0) {
        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_CENTER);
    }

    if (prefixText.length() == 0 and text.length() > 0 and suffixText.length() > 0) {
        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - textWidth, y, font, text, Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(suffixTextColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, suffixText, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
