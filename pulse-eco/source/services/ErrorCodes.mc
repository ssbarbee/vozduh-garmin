import Toybox.Lang;

//! The user-facing message for an HTTP status or Connect IQ comms code, or null for an unknown
//! code (the caller falls back to "Something went wrong (<code>)"). A function, not a global
//! dictionary: globals are created at startup in the glance process too.
function errorCodeMessage(code as Number) as String? {
    var messages =
        ({
            -104 => "Connect WiFi or Bluetooth!",
            301 => "Server: Resource Moved Permanently",
            400 => "Server: Bad Request",
            401 => "Server: Unauthorized Access",
            403 => "Server: Access Forbidden",
            404 => "Server: Resource Not Found",
            500 => "Server: Internal Server Error",
            501 => "Server: Not Implemented",
            502 => "Server: Bad Gateway",
        }) as Dictionary<Number, String>;
    return messages.get(code);
}
