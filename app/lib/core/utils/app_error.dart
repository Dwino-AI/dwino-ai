import 'package:dwino_ai/generated/i18n/translations.g.dart';

enum AuthErrorCategory {
  invalidCredentials,
  networkUnavailable,
  accountExistsWithOtherProvider,
  cancelled,
  tooManyAttempts,
  accountDisabled,
  other,
}

/// Every failure the UI can show. [detail] says why it happened, and [cause] and [causeStack] hold the original
/// exception, so a log line can show the whole chain. While the beta runs, debuggability wins over privacy: these
/// fields are logged as they are.
sealed class AppError {
  /// A short developer-facing explanation of why this error was produced.
  final String? detail;

  /// The original exception this error was derived from, if any.
  final Object? cause;
  final StackTrace? causeStack;
  const AppError({this.detail, this.cause, this.causeStack});

  /// Stable, analytics-safe identifier.
  String get code;

  /// Localized, content-free message.
  String message(Translations t);

  /// Names the error with its detail and the full original cause (never the localized message).
  @override
  String toString() {
    final extras = [if (detail != null) 'detail: $detail', if (cause != null) 'cause: ${cause.runtimeType}: $cause'];
    return '$runtimeType(code: $code${extras.isEmpty ? '' : ', ${extras.join(', ')}'})';
  }
}

final class AuthError extends AppError {
  final AuthErrorCategory category;
  const AuthError(this.category, {super.detail, super.cause, super.causeStack});

  @override
  String get code => 'auth_${category.name}';

  @override
  String message(Translations t) => switch (category) {
    AuthErrorCategory.invalidCredentials => t.errors.auth.invalidCredentials,
    AuthErrorCategory.networkUnavailable => t.errors.networkUnavailable,
    AuthErrorCategory.accountExistsWithOtherProvider => t.errors.auth.accountExistsWithOtherProvider,
    AuthErrorCategory.cancelled => t.errors.auth.cancelled,
    AuthErrorCategory.tooManyAttempts => t.errors.auth.tooManyAttempts,
    AuthErrorCategory.accountDisabled => t.errors.auth.accountDisabled,
    AuthErrorCategory.other => t.errors.auth.other,
  };
}

final class NetworkUnavailable extends AppError {
  const NetworkUnavailable({super.detail, super.cause, super.causeStack});
  @override
  String get code => 'network_unavailable';
  @override
  String message(Translations t) => t.errors.networkUnavailable;
}

final class RateLimited extends AppError {
  final Duration? retryAfter;
  const RateLimited({this.retryAfter, super.detail, super.cause, super.causeStack});
  @override
  String get code => 'rate_limited';
  @override
  String message(Translations t) => t.errors.rateLimited;
}

final class Timeout extends AppError {
  const Timeout({super.detail, super.cause, super.causeStack});
  @override
  String get code => 'timeout';
  @override
  String message(Translations t) => t.errors.timeout;
}

final class ServerError extends AppError {
  const ServerError({super.detail, super.cause, super.causeStack});
  @override
  String get code => 'server_error';
  @override
  String message(Translations t) => t.errors.serverError;
}

final class InsufficientCredits extends AppError {
  final int requiredMicro;
  final int availableMicro;
  const InsufficientCredits({
    required this.requiredMicro,
    required this.availableMicro,
    super.detail,
    super.cause,
    super.causeStack,
  });
  @override
  String get code => 'insufficient_credits';
  @override
  String message(Translations t) => t.errors.insufficientCredits;
}

final class DailyCapReached extends AppError {
  final DateTime resetAt;
  const DailyCapReached({required this.resetAt, super.detail, super.cause, super.causeStack});
  @override
  String get code => 'daily_cap';
  @override
  String message(Translations t) => t.errors.dailyCapReached;
}

final class LimitExceeded extends AppError {
  final String limit;
  final DateTime resetAt;
  const LimitExceeded({required this.limit, required this.resetAt, super.detail, super.cause, super.causeStack});
  @override
  String get code => 'limit_exceeded';
  @override
  String message(Translations t) => t.errors.limitExceeded;
}

final class FlagDisabled extends AppError {
  final String flag;
  const FlagDisabled(this.flag, {super.detail, super.cause, super.causeStack});
  @override
  String get code => 'flag_disabled';
  @override
  String message(Translations t) => t.errors.featureUnavailable;
}

final class PayloadTooLarge extends AppError {
  const PayloadTooLarge({super.detail, super.cause, super.causeStack});
  @override
  String get code => 'payload_too_large';
  @override
  String message(Translations t) => t.errors.payloadTooLarge;
}

final class UnsupportedPlatformFeature extends AppError {
  final String name;
  const UnsupportedPlatformFeature(this.name, {super.detail, super.cause, super.causeStack});
  @override
  String get code => 'unsupported_feature';
  @override
  String message(Translations t) => t.errors.unsupportedFeature;
}

final class ModelUnavailable extends AppError {
  const ModelUnavailable({super.detail, super.cause, super.causeStack});
  @override
  String get code => 'model_unavailable';
  @override
  String message(Translations t) => t.errors.modelUnavailable;
}

final class UpdateRequired extends AppError {
  const UpdateRequired({super.detail, super.cause, super.causeStack});
  @override
  String get code => 'update_required';
  @override
  String message(Translations t) => t.errors.updateRequired;
}

final class ValidationError extends AppError {
  const ValidationError({super.detail, super.cause, super.causeStack});
  @override
  String get code => 'validation';
  @override
  String message(Translations t) => t.errors.validation;
}

/// The caller stopped the request (Stop, an interruption, a cancelled job). Nothing is charged and nothing is shown.
final class Cancelled extends AppError {
  const Cancelled({super.detail, super.cause, super.causeStack});

  @override
  String get code => 'cancelled';

  @override
  String message(Translations t) => t.errors.cancelled;
}

final class Unknown extends AppError {
  const Unknown({super.detail, super.cause, super.causeStack});
  @override
  String get code => 'unknown';
  @override
  String message(Translations t) => t.errors.unknown;
}
