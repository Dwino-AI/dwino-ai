import 'package:dwino_ai/core/env.dart';
import 'package:logging/logging.dart' show Level;

/// Per-environment constants (the environment comes from [Env.currentEnv]). Contains no secrets: everything here is safe to ship in the client.
class AppConfig {
  final AppEnv env;

  /// Firestore database identifier of the flavor's Firebase project.
  final String firestoreDatabaseId;
  final Level logLevel;

  /// Analytics collection default when no consent decision is stored.
  final bool analyticsCollectionDefault;

  /// Crashlytics collection default when no consent decision is stored.
  final bool crashlyticsCollectionDefault;

  /// When true, collection starts only after the user granted analytics consent.
  final bool collectionRequiresConsent;
  final Duration remoteConfigMinFetchInterval;

  /// Report translation keys that resolved through the base-locale fallback.
  final bool reportMissingTranslations;
  final String backendRegion;

  const AppConfig({
    required this.env,
    required this.firestoreDatabaseId,
    required this.logLevel,
    required this.analyticsCollectionDefault,
    required this.crashlyticsCollectionDefault,
    required this.collectionRequiresConsent,
    required this.remoteConfigMinFetchInterval,
    required this.reportMissingTranslations,
    required this.backendRegion,
  });

  /// Analytics off, Crashlytics on in debug builds only, no minimum fetch interval.
  const AppConfig.dev()
    : env = AppEnv.dev,
      firestoreDatabaseId = _databaseId,
      logLevel = Level.ALL,
      analyticsCollectionDefault = false,
      crashlyticsCollectionDefault = _isDebug,
      collectionRequiresConsent = false,
      remoteConfigMinFetchInterval = Duration.zero,
      reportMissingTranslations = true,
      backendRegion = _backendRegion;

  const AppConfig.staging()
    : env = AppEnv.staging,
      firestoreDatabaseId = _databaseId,
      logLevel = Level.INFO,
      analyticsCollectionDefault = true,
      crashlyticsCollectionDefault = true,
      collectionRequiresConsent = false,
      remoteConfigMinFetchInterval = const Duration(minutes: 15),
      reportMissingTranslations = true,
      backendRegion = _backendRegion;

  /// Collection starts only after consent is stored.
  const AppConfig.production()
    : env = AppEnv.production,
      firestoreDatabaseId = _databaseId,
      logLevel = Level.WARNING,
      analyticsCollectionDefault = false,
      crashlyticsCollectionDefault = false,
      collectionRequiresConsent = true,
      remoteConfigMinFetchInterval = const Duration(hours: 3),
      reportMissingTranslations = false,
      backendRegion = _backendRegion;

  /// The config of the environment this build was generated for.
  factory AppConfig.current() => switch (Env.currentEnv) {
    AppEnv.dev => const AppConfig.dev(),
    AppEnv.staging => const AppConfig.staging(),
    AppEnv.production => const AppConfig.production(),
  };

  bool get isDev => env == AppEnv.dev;

  /// Every production build, debug or release, uses the real App Check providers. Dev and staging use the
  /// debug provider.
  bool get useAppCheckDebugProvider => env != AppEnv.production;
}

const _databaseId = 'default';
const _backendRegion = 'us-central1';
const _isDebug = !bool.fromEnvironment('dart.vm.product');
