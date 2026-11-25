import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/services.dart' show PlatformException;

/// An error reduced to what may leave the device: type, code and, for safe sources only, the message.
class ErrorDescription {
  final String type;
  final String? code;
  final String? message;
  const ErrorDescription(this.type, {this.code, this.message});
}

/// Package or task errors whose messages describe the failing operation, matched by type name.
const _safeTypeNames = {'TaskException'};

/// Whether [error] comes from a source whose message never holds user content.
bool isSafeErrorSource(Object error) =>
    error is FirebaseException ||
    error is PlatformException ||
    error is StateError ||
    error is ArgumentError ||
    _safeTypeNames.contains(error.runtimeType.toString());

/// Classifies [error]. The message is returned only when [includeMessage] is true and the error is from a safe
/// source. Unknown types and content-carrying errors (model output, safety, parse errors) give type and code only.
ErrorDescription describeError(Object error, {bool includeMessage = false}) {
  final type = error.runtimeType.toString();
  String? code;
  String? message;
  if (error is FirebaseException) {
    code = error.code;
    message = error.message;
  } else if (error is PlatformException) {
    code = error.code;
    message = error.message;
  } else if (error is AppError) {
    code = error.code;
  } else if (error is StateError) {
    message = error.message;
  } else if (error is ArgumentError) {
    message = error.message?.toString();
  } else if (_safeTypeNames.contains(type)) {
    message = error.toString();
  }
  return ErrorDescription(type, code: code, message: includeMessage && isSafeErrorSource(error) ? message : null);
}
