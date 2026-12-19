import Toybox.Lang;

//! One message on the main screen (onboarding, errors, no readings), word-wrapped by
//! layoutMessages; textColor defaults to white.
class LineModel {
    public var text as String?;
    public var textColor as Number?;

    public function initialize(params as { :text as String?, :textColor as Number? }) {
        self.text = params.get(:text);
        self.textColor = params.get(:textColor);
    }
}
