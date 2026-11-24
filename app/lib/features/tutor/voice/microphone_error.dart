// Maps what the `record` package reports when the microphone cannot start to one of a few results, each with its
// own message. Nothing here probes the browser: the error itself is the only input (Requirement 2.15).
import 'package:flutter/services.dart' show PlatformException;

enum MicrophoneError {
  /// The Student or the system refused the microphone.
  permissionDenied,

  /// No input device is connected or enabled.
  noInputDevice,

  /// The error itself names a security failure (the page is not served over HTTPS, or a policy blocks it).
  insecureContext,

  /// Anything else, including every error we do not recognize.
  other,
}

/// `record` sends `no_input_device` as the code of a `PlatformException` on Android, iOS and macOS. On web every
/// failure of `getUserMedia` arrives as `PlatformException('record', '<DOMException name>: <message>')`, so the
/// DOMException name is read from the text. Never throws.
MicrophoneError mapMicrophoneError(Object error) {
  try {
    if (error is PlatformException && error.code == 'no_input_device') return MicrophoneError.noInputDevice;
    final text = error.toString().toLowerCase();
    if (text.contains('securityerror')) return MicrophoneError.insecureContext;
    if (_has(text, _permission)) return MicrophoneError.permissionDenied;
    if (_has(text, _noDevice)) return MicrophoneError.noInputDevice;
  } catch (_) {
    // Falls through to the generic result.
  }
  return MicrophoneError.other;
}

bool _has(String text, List<String> needles) => needles.any(text.contains);

const _permission = ['notallowederror', 'permissiondeniederror', 'permission denied', 'permission_denied'];
const _noDevice = [
  'notfounderror',
  'devicesnotfounderror',
  'requested device not found',
  'no_input_device',
  'no input device',
];
