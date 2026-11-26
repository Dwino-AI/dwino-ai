import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:dwino_ai/core/ai/cloud_client.dart' show ModelCallException;
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart' show HybridException;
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

/// The error as text for logs, with nothing dropped: runtime type and `toString`. Wrapper types ([AppError],
/// `HybridException`, `ModelCallException`) include their detail and original cause in `toString`.
String describeErrorFull(Object error) => '${error.runtimeType}: $error';

/// Stack traces of the wrapped causes in [error], outermost first, labelled for logs.
List<(String, StackTrace)> causeStacks(Object error) {
  final out = <(String, StackTrace)>[];
  Object? inner = error;
  var depth = 0;
  while (inner != null && depth++ < 8) {
    final stack = _causeStackOf(inner);
    final next = _causeOf(inner);
    if (stack != null) out.add(('cause stack (${(next ?? inner).runtimeType})', stack));
    inner = next;
  }
  return out;
}

Object? _causeOf(Object error) => switch (error) {
  AppError(:final cause) => cause,
  HybridException(:final cause) => cause,
  ModelCallException(:final error) => error,
  _ => null,
};

StackTrace? _causeStackOf(Object error) => switch (error) {
  AppError(:final causeStack) => causeStack,
  HybridException(:final causeStack) => causeStack,
  _ => null,
};
