import Toybox.Lang;

//! One message on the main screen (onboarding, errors, no readings), word-wrapped by
//! layoutMessages; textColor defaults to white. A header (the city above an error) is set in
//! the smaller font, like hints.
class LineModel {
    public var text as String?;
    public var textColor as Number?;
    public var isHeader as Boolean;

    public function initialize(
        params as { :text as String?, :textColor as Number?, :header as Boolean }
    ) {
        self.text = params.get(:text);
        self.textColor = params.get(:textColor);
        self.isHeader = params.get(:header) == true;
    }
}
