import 'package:dwino_ai/core/services/telemetry/error_scrubber.dart';
import 'package:dwino_ai/core/services/telemetry/telemetry_services.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

class FirebaseAnalyticsSink implements AnalyticsSink {
  final FirebaseAnalytics _a;
  FirebaseAnalyticsSink([FirebaseAnalytics? analytics]) : _a = analytics ?? FirebaseAnalytics.instance;
  @override
  Future<void> setCollectionEnabled(bool enabled) => _a.setAnalyticsCollectionEnabled(enabled);
  @override
  Future<void> setConsent({required bool analyticsGranted}) => _a.setConsent(
    analyticsStorageConsentGranted: analyticsGranted,
    adStorageConsentGranted: false,
    adUserDataConsentGranted: false,
    adPersonalizationSignalsConsentGranted: false,
  );
  @override
  Future<void> logEvent(String name, Map<String, Object> params) => name == 'screen_view'
      ? _a.logScreenView(screenName: params['screen'] as String?, screenClass: params['screen'] as String?)
      : _a.logEvent(name: name, parameters: params);
  @override
  Future<void> setUserProperty(String name, String? value) => _a.setUserProperty(name: name, value: value);
  @override
  Future<void> resetData() => _a.resetAnalyticsData();
}

class FirebaseCrashSink implements CrashSink {
  final FirebaseCrashlytics _c;
  FirebaseCrashSink([FirebaseCrashlytics? crashlytics]) : _c = crashlytics ?? FirebaseCrashlytics.instance;
  @override
  Future<void> setCollectionEnabled(bool enabled) => _c.setCrashlyticsCollectionEnabled(enabled);
  @override
  Future<void> recordError(ScrubbedError error, StackTrace? stack, {required bool fatal}) =>
      // No reason text and no custom keys: they could carry content.
      _c.recordError(error, stack, fatal: fatal, printDetails: false);
  @override
  Future<void> log(String line) => _c.log(line);
  @override
  Future<void> deleteUnsentReports() => _c.deleteUnsentReports();
}
