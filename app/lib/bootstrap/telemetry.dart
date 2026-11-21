import 'package:dwino_ai/bootstrap/platform_support.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/services/telemetry/firebase_telemetry_sinks.dart';
import 'package:dwino_ai/core/services/telemetry/telemetry_services.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:flutter/foundation.dart';

export 'package:dwino_ai/core/services/telemetry/error_scrubber.dart' show ScrubbedError;

/// Creates the Firebase-backed telemetry services. Analytics on Android, iOS, macOS and web; Crashlytics on
/// Android, iOS and macOS (design). Collection stays off until [configureTelemetry] turns it on.
void installTelemetry() {
  final analytics = AnalyticsService(PlatformSupport.analytics ? FirebaseAnalyticsSink() : const NoopAnalyticsSink());
  final crash = CrashService(sink: PlatformSupport.crashlytics ? FirebaseCrashSink() : null, analytics: analytics);
  Telemetry.instance = Telemetry(analytics: analytics, crash: crash);
  CrashService.current = crash;
}

/// Applies the collection policy to each channel on its own. [analyticsFlag] is the Remote_Config kill switch for
/// Analytics. Runs after App Check, before anything else, and again whenever a consent or the flag changes.
Future<void> configureTelemetry(CollectionPolicy policy, {bool analyticsFlag = true}) async {
  final t = Telemetry.instance;
  await t.analytics.setEnabled(policy.analytics && analyticsFlag);
  await t.crash.setEnabled(policy.crashlytics);
  AppLog.info(
    LogCode.collectionConfigured,
    fields: {'analytics': t.analytics.enabled ? 1 : 0, 'crashlytics': policy.crashlytics ? 1 : 0},
  );
}

/// Routes every uncaught error to the redacting logger and to the crash service, which scrubs it.
void installErrorHooks() {
  FlutterError.onError = (details) {
    AppLog.error(LogCode.flutterError, error: details.exception, stackTrace: details.stack);
    CrashService.current?.record(details.exception, details.stack, fatal: true, area: 'flutter');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.error(LogCode.platformError, error: error, stackTrace: stack);
    CrashService.current?.record(error, stack, fatal: true, area: 'platform');
    return true;
  };
  if (kReleaseMode) {
    // Framework debugPrint output is free text; keep it out of release builds.
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
}
