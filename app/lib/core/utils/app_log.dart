import 'dart:developer' as dev;

import 'package:dwino_ai/core/utils/error_description.dart';
import 'package:logging/logging.dart';

/// The fixed set of things the app may log. There is no API that accepts free text for the event itself.
enum LogCode {
  bootstrapStart,
  bootstrapDone,
  appCheckActivated,
  appCheckSkipped,
  appCheckFailed,
  collectionConfigured,
  collectionFailed,
  flutterError,
  platformError,
  configInvalid,
  configFetchFailed,
  unhandled,
  signOutStepFailed,
  indexSyncFailed,
  indexRefillFailed,
  creditSettlementDeferred,
  creditSettlementRejected,
  creditMarkerRecovered,
  accountDeletionFailed,
  analyticsEventRejected,
  tutorActionSkipped,
  tutorReplyInvalid,
  tutorCallRejected,
  tutorTurnFailed,
  aiCallFailed,
  aiRequestSent,
  aiResponseReceived,
  aiRequestRetry,
  aiRoleFallback,
  aiRoleLastResort,
  voiceStartFailed,
  microphoneFailed,
  tutorWriteRejected,
  localTtsOpenFailed,
  speechSynthesisFailed,
  turnJudged,
  turnStateChanged,
  turnDetectorFailed,
  selfTestNotPassed,
  perfSample,
  uiStyleSaveFailed,
  spiderPreferenceSaveFailed,
  sessionProcessingIssue,
  browserFullscreenFailed,
}

/// Beta logger: event code, the full error (type, code, message, the whole cause chain) with stack traces, and numeric
/// fields. Nothing is redacted while the beta runs; restore redaction (`describeError`) before the public release.
abstract final class AppLog {
  static final Logger _logger = Logger('dwino');

  /// Receives the redacted form of each emitted line (for example Crashlytics breadcrumbs): the event code, the
  /// error type and code, and numeric fields. Never the error text, detail or stack traces.
  static void Function(String line)? breadcrumbSink;

  static void init(Level level) {
    Logger.root.level = level;
    Logger.root.onRecord.listen(_emit);
  }

  static void debug(LogCode code, {String? detail, Map<String, dynamic> fields = const {}}) =>
      _log(Level.FINE, code, detail: detail, fields: fields);

  static void info(LogCode code, {String? detail, Map<String, dynamic> fields = const {}}) =>
      _log(Level.INFO, code, detail: detail, fields: fields);

  static void warning(
    LogCode code, {
    Object? error,
    StackTrace? stackTrace,
    String? detail,
    Map<String, dynamic> fields = const {},
  }) => _log(Level.WARNING, code, error: error, stackTrace: stackTrace, detail: detail, fields: fields);

  /// Lines and breadcrumbs hold the full error, its cause chain and stack traces.
  static void error(
    LogCode code, {
    Object? error,
    StackTrace? stackTrace,
    String? detail,
    Map<String, dynamic> fields = const {},
  }) => _log(Level.SEVERE, code, error: error, stackTrace: stackTrace, detail: detail, fields: fields);

  /// Longest stack (in lines) added to a line, so one error cannot flood the Crashlytics log buffer.
  static const int _maxStackLines = 30;

  /// Formats a line the same way for every sink: the code, the error type and code, the full error text with its
  /// cause chain, the numeric fields, then the stack traces (the given one and those of the causes).
  static String format(
    LogCode code, {
    Object? error,
    StackTrace? stackTrace,
    String? detail,
    Map<String, dynamic> fields = const {},
  }) {
    final buffer = StringBuffer(code.name);
    if (detail != null) buffer.write(' detail="$detail"');
    if (error != null) {
      final d = describeError(error, includeMessage: true);
      buffer.write(' type=${d.type}');
      if (d.code != null) buffer.write(' code=${d.code}');
      buffer.write(' | ${describeErrorFull(error)}');
    }
    fields.forEach((key, value) => buffer.write(' $key=$value'));
    final stacks = <(String, StackTrace)>[
      if (stackTrace != null) ('stack', stackTrace),
      if (error != null) ...causeStacks(error),
    ];
    for (final (label, stack) in stacks) {
      buffer.write('\n$label:\n${_trim(stack)}');
    }
    return buffer.toString();
  }

  /// The form that may leave the device (Crashlytics breadcrumbs): code, error type and code, numeric fields.
  static String formatRedacted(LogCode code, {Object? error, Map<String, dynamic> fields = const {}}) {
    final buffer = StringBuffer(code.name);
    if (error != null) {
      final d = describeError(error);
      buffer.write(' type=${d.type}');
      if (d.code != null) buffer.write(' code=${d.code}');
    }
    fields.forEach((key, value) => buffer.write(' $key=$value'));
    return buffer.toString();
  }

  static String _trim(StackTrace stack) {
    final lines = stack.toString().trimRight().split('\n');
    if (lines.length <= _maxStackLines) return lines.join('\n');
    return '${lines.take(_maxStackLines).join('\n')}\n... ${lines.length - _maxStackLines} more frames';
  }

  static void _log(
    Level level,
    LogCode code, {
    Object? error,
    StackTrace? stackTrace,
    String? detail,
    Map<String, dynamic> fields = const {},
  }) {
    final line = format(code, error: error, stackTrace: stackTrace, detail: detail, fields: fields);
    if (!_logger.isLoggable(level)) {
      // Below the level of this environment: not eligible for Crashlytics, but still written to the local console, so
      // a local run of any environment shows every line.
      dev.log(line, time: DateTime.now(), level: level.value, name: _logger.name);
      return;
    }
    // The breadcrumb sink gets the redacted line; the full line stays on the device console.
    final sink = breadcrumbSink;
    if (sink != null) sink(formatRedacted(code, error: error, fields: fields));
    _logger.log(level, line, error, stackTrace);
  }

  static void _emit(LogRecord record) {
    // The message already holds the error and the stacks, so they are not passed again.
    dev.log(
      record.message,
      time: record.time,
      sequenceNumber: record.sequenceNumber,
      level: record.level.value,
      name: record.loggerName,
    );
  }
}
