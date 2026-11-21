import 'package:dwino_ai/core/utils/app_error.dart';

/// An error reduced to its type name and an optional [AppError] code, so no message text can reach Crashlytics
/// (Requirement 36.9).
class ScrubbedError implements Exception {
  final String type;
  final String? code;
  const ScrubbedError(this.type, {this.code});
  @override
  String toString() => code == null ? type : '$type($code)';
}

abstract final class ErrorScrubber {
  /// Keeps the runtime type and, for an [AppError], its code. The message, `toString` and any custom fields of the
  /// original error are dropped. The stack trace is kept by the caller as it is (frames hold code locations only).
  static ScrubbedError scrub(Object error, {AppError? appError}) {
    final code = appError?.code ?? (error is AppError ? error.code : null);
    return ScrubbedError(error.runtimeType.toString(), code: code);
  }
}
