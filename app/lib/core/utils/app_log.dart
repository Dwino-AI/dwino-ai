import 'dart:developer' as dev;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:logging/logging.dart';

/// The fixed set of things the app may log. There is deliberately no API that accepts free text,
/// so user content cannot reach a log by construction.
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
  tutorWriteRejected,
  localTtsOpenFailed,
  perfSample,
}

/// Redacting logger: event code, an optional exception type name, and numeric fields only.
abstract final class AppLog {
  static final Logger _logger = Logger('dwino');

  /// Receives each emitted line (for example Crashlytics breadcrumbs). Lines contain codes and numbers only.
  static void Function(String line)? breadcrumbSink;

  static void init(Level level) {
    Logger.root.level = level;
    Logger.root.onRecord.listen(_emit);
  }

  static void debug(LogCode code, {Map<String, num> fields = const {}}) => _log(Level.FINE, code, fields: fields);

  static void info(LogCode code, {Map<String, num> fields = const {}}) => _log(Level.INFO, code, fields: fields);

  static void warning(LogCode code, {Map<String, num> fields = const {}}) => _log(Level.WARNING, code, fields: fields);

  /// Only the runtime type of [error] is recorded, never its message.
  static void error(LogCode code, {Object? error, StackTrace? stackTrace, Map<String, num> fields = const {}}) =>
      _log(Level.SEVERE, code, error: error, stackTrace: stackTrace, fields: fields);

  /// Formats a line the same way for every sink.
  static String format(LogCode code, {Object? error, Map<String, num> fields = const {}}) {
    final buffer = StringBuffer(code.name);
    if (error != null) buffer.write(' type=${error.runtimeType} | $error');
    fields.forEach((key, value) => buffer.write(' $key=$value'));
    return buffer.toString();
  }

  static void _log(
    Level level,
    LogCode code, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, num> fields = const {},
  }) {
    _logger.log(level, format(code, error: error, fields: fields), null, stackTrace);
  }

  static void _emit(LogRecord record) {
    breadcrumbSink?.call(record.message);
    if (kReleaseMode) return;
    dev.log(
      record.message,
      time: record.time,
      sequenceNumber: record.sequenceNumber,
      level: record.level.value,
      name: record.loggerName,
      stackTrace: record.stackTrace,
    );
  }
}
