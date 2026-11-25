import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/utils/error_description.dart';

/// An error reduced to its type name, a code and, for safe sources only, a message, so no user content can reach
/// Crashlytics (Requirement 36.9).
class ScrubbedError implements Exception {
  final String type;
  final String? code;
  final String? message;
  const ScrubbedError(this.type, {this.code, this.message});
  @override
  String toString() {
    final base = code == null ? type : '$type($code)';
    return message == null ? base : '$base: $message';
  }
}

abstract final class ErrorScrubber {
  /// Keeps type, code and the message of safe sources (see `describeError`). Content-carrying messages and custom
  /// fields are dropped. The stack trace is kept by the caller as it is (frames hold code locations only).
  static ScrubbedError scrub(Object error, {AppError? appError}) {
    final d = describeError(error, includeMessage: true);
    return ScrubbedError(d.type, code: appError?.code ?? d.code, message: d.message);
  }
}
