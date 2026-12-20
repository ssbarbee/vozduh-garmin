import Toybox.Lang;

//! What the error screen says, under the city's name, for an HTTP status or a Connect IQ comms
//! code (Communications.*, negative). 200 means a response that wasn't the expected JSON object.
//! Plain words, no exclamation marks; the code only where it helps a bug report.
function errorCodeMessage(code as Number) as String {
    // BLE_CONNECTION_UNAVAILABLE: the watch has no link to the phone (or Wi-Fi) right now.
    if (code == -104) {
        return "No phone connection";
    }
    // BLE_HOST_TIMEOUT, BLE_SERVER_TIMEOUT, NETWORK_REQUEST_TIMED_OUT
    if (code == -2 || code == -3 || code == -300) {
        return "Connection timed out";
    }
    // INVALID_HTTP_BODY/HEADER_FIELDS_IN_NETWORK_RESPONSE, UNSUPPORTED_CONTENT_TYPE_IN_RESPONSE
    if (code == 200 || code == -400 || code == -401 || code == -1002) {
        return "pulse.eco sent bad data";
    }
    // NETWORK_RESPONSE_TOO_LARGE, NETWORK_RESPONSE_OUT_OF_MEMORY
    if (code == -402 || code == -403) {
        return "Not enough memory";
    }
    if (code == 404) {
        return "City not found on pulse.eco";
    }
    if (code == 429) {
        return "pulse.eco is busy, try later";
    }
    if (code >= 500 && code < 600) {
        return "pulse.eco is down (" + code + ")";
    }
    if (code >= 300 && code < 500) {
        return "pulse.eco error (" + code + ")";
    }
    if (code < 0) {
        return "Connection failed (" + code + ")";
    }
    return "Something went wrong (" + code + ")";
}

//! The toast over the last readings when an update fails: short, since toasts cut off at about
//! 17 characters; the footer's amber "old" time already says the readings are not new.
function errorToast(code as Number) as String {
    return code == -104 ? "Offline" : "Update failed";
}
