import 'package:dwino_ai/bootstrap/platform_support.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// An error reduced to its type name, so no message text can reach Crashlytics.
class ScrubbedError implements Exception {
  final String type;
  const ScrubbedError(this.type);

  @override
  String toString() => type;
}

bool _crashlyticsEnabled = false;

/// Applies the collection policy to Analytics and Crashlytics. Runs after App Check, before anything else.
Future<void> configureTelemetry(CollectionPolicy policy) async {
  if (PlatformSupport.analytics) {
    try {
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(policy.analytics);
    } catch (error, stack) {
      AppLog.error(LogCode.collectionFailed, error: error, stackTrace: stack);
    }
  }
  if (PlatformSupport.crashlytics) {
    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(policy.crashlytics);
      _crashlyticsEnabled = policy.crashlytics;
      AppLog.breadcrumbSink = policy.crashlytics ? FirebaseCrashlytics.instance.log : null;
    } catch (error, stack) {
      AppLog.error(LogCode.collectionFailed, error: error, stackTrace: stack);
    }
  }
  AppLog.info(
    LogCode.collectionConfigured,
    fields: {'analytics': policy.analytics ? 1 : 0, 'crashlytics': policy.crashlytics ? 1 : 0},
  );
}

/// Routes every uncaught error to the redacting logger and, when enabled, to Crashlytics without its message.
void installErrorHooks() {
  FlutterError.onError = (details) {
    AppLog.error(LogCode.flutterError, error: details.exception, stackTrace: details.stack);
    _report(details.exception, details.stack, fatal: true);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.error(LogCode.platformError, error: error, stackTrace: stack);
    _report(error, stack, fatal: true);
    return true;
  };
  if (kReleaseMode) {
    // Framework debugPrint output is free text; keep it out of release builds.
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
}

void _report(Object error, StackTrace? stack, {required bool fatal}) {
  if (!_crashlyticsEnabled) return;
  FirebaseCrashlytics.instance.recordError(ScrubbedError(error.runtimeType.toString()), stack, fatal: fatal);
}
