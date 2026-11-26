// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/services/telemetry/error_scrubber.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/utils/app_log.dart';

/// The Analytics SDK, behind an interface so the privacy gate is tested without Firebase.
abstract interface class AnalyticsSink {
  Future<void> setCollectionEnabled(bool enabled);

  /// Denies every advertising signal (Requirement 5.7) and sets analytics storage to [analyticsGranted].
  Future<void> setConsent({required bool analyticsGranted});
  Future<void> logEvent(String name, Map<String, Object> params);
  Future<void> setUserProperty(String name, String? value);

  /// Clears the app instance id and stored data (Requirement 36.7).
  Future<void> resetData();
}

/// The crash reporting SDK.
abstract interface class CrashSink {
  Future<void> setCollectionEnabled(bool enabled);
  Future<void> recordError(ScrubbedError error, StackTrace? stack, {required bool fatal});
  Future<void> log(String line);
  Future<void> deleteUnsentReports();
}

class NoopAnalyticsSink implements AnalyticsSink {
  const NoopAnalyticsSink();
  @override
  Future<void> setCollectionEnabled(bool enabled) async {}
  @override
  Future<void> setConsent({required bool analyticsGranted}) async {}
  @override
  Future<void> logEvent(String name, Map<String, Object> params) async {}
  @override
  Future<void> setUserProperty(String name, String? value) async {}
  @override
  Future<void> resetData() async {}
}

/// The only code that sends Analytics_Events (design: Analytics and crash reporting). It sends nothing unless
/// usage analytics is allowed: the user's own consent, not blocked for a minor, the flavor policy and the
/// `analytics` kill switch all agree.
class AnalyticsService {
  final AnalyticsSink _sink;
  bool _enabled = false;
  bool _everEnabled = false;
  AnalyticsService(this._sink);

  bool get enabled => _enabled;

  /// Applies the decision. Turning collection off after it was on resets the instance identifier.
  Future<void> setEnabled(bool enabled) async {
    final wasEnabled = _enabled;
    _enabled = enabled;
    try {
      await _sink.setConsent(analyticsGranted: enabled);
      await _sink.setCollectionEnabled(enabled);
      if (enabled) _everEnabled = true;
      if (wasEnabled && !enabled && _everEnabled) await _sink.resetData();
    } catch (error, stack) {
      AppLog.error(LogCode.collectionFailed, error: error, stackTrace: stack);
    }
  }

  /// Sends [event] if collection is on and the event passes the catalogue. Never throws.
  void log(AnalyticsEvent event) {
    if (!_enabled) return;
    final problem = AnalyticsCatalog.validate(event);
    if (problem != null) {
      AppLog.warning(LogCode.analyticsEventRejected, detail: 'event ${event.name}: $problem');
      return;
    }
    unawaited(
      _sink
          .logEvent(event.name, event.params)
          .catchError((Object e, StackTrace s) => AppLog.error(LogCode.collectionFailed, error: e, stackTrace: s)),
    );
  }

  /// Sets one of the allowed user properties (Requirement 36.5).
  void setUserProperty(String name, String? value) {
    if (!_enabled || !AnalyticsCatalog.validUserProperty(name, value)) return;
    unawaited(
      _sink
          .setUserProperty(name, value)
          .catchError((Object e, StackTrace s) => AppLog.error(LogCode.collectionFailed, error: e, stackTrace: s)),
    );
  }
}

/// The only code that sends crash reports. Errors are scrubbed first; on platforms without Crashlytics (web) an
/// error becomes a coded `app_error` Analytics_Event instead.
class CrashService {
  final CrashSink? _sink;
  final AnalyticsService? _analytics;
  bool _enabled = false;
  CrashService({CrashSink? sink, AnalyticsService? analytics}) : _sink = sink, _analytics = analytics;

  /// The instance the global error hooks report to; set by bootstrap.
  static CrashService? current;

  bool get enabled => _enabled;

  Future<void> setEnabled(bool enabled) async {
    final was = _enabled;
    _enabled = enabled;
    final sink = _sink;
    if (sink == null) return;
    try {
      await sink.setCollectionEnabled(enabled);
      // A withdrawal also drops reports that were not sent yet.
      if (was && !enabled) await sink.deleteUnsentReports();
      AppLog.breadcrumbSink = enabled ? (line) => unawaited(sink.log(line)) : null;
    } catch (error, stack) {
      AppLog.error(LogCode.collectionFailed, error: error, stackTrace: stack);
    }
  }

  /// Reports [error]. [appError] adds its code; [area] names the feature for the web event; [requestId] links a
  /// failed AI request (Requirement 36.10).
  void record(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
    AppError? appError,
    String area = 'app',
    String? requestId,
  }) {
    final scrubbed = ErrorScrubber.scrub(error, appError: appError);
    final sink = _sink;
    if (sink != null) {
      if (_enabled) unawaited(sink.recordError(scrubbed, stack, fatal: fatal).catchError((Object _) {}));
    } else if (_enabled) {
      // Web: the error travels as a coded Analytics_Event, so it needs both consents (analytics checks its own).
      _analytics?.log(AppErrorEvent(code: scrubbed.code ?? 'unhandled', area: area, requestId: requestId));
    }
  }
}

/// The telemetry services of the running app. Bootstrap installs the Firebase ones; tests and platforms without
/// Firebase keep the no-op instances.
class Telemetry {
  final AnalyticsService analytics;
  final CrashService crash;
  Telemetry({required this.analytics, required this.crash});

  static Telemetry instance = Telemetry(analytics: AnalyticsService(const NoopAnalyticsSink()), crash: CrashService());
}
