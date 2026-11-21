import 'package:logging/logging.dart' show Level;

enum Flavor { dev, staging, production }

/// Which App Check provider family a flavor uses. Debug tokens exist only in dev.
enum AppCheckMode { debug, attested }

/// Flavor-level constants. Contains no secrets: everything here is safe to ship in the client.
class AppConfig {
  final Flavor flavor;

  /// Firestore database identifier of the flavor's Firebase project.
  final String firestoreDatabaseId;
  final Level logLevel;
  final AppCheckMode appCheckMode;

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
    required this.flavor,
    required this.firestoreDatabaseId,
    required this.logLevel,
    required this.appCheckMode,
    required this.analyticsCollectionDefault,
    required this.crashlyticsCollectionDefault,
    required this.collectionRequiresConsent,
    required this.remoteConfigMinFetchInterval,
    required this.reportMissingTranslations,
    required this.backendRegion,
  });

  /// Analytics off, Crashlytics on in debug builds only, no minimum fetch interval.
  const AppConfig.dev()
    : flavor = Flavor.dev,
      firestoreDatabaseId = _databaseId,
      logLevel = Level.ALL,
      appCheckMode = AppCheckMode.debug,
      analyticsCollectionDefault = false,
      crashlyticsCollectionDefault = _isDebug,
      collectionRequiresConsent = false,
      remoteConfigMinFetchInterval = Duration.zero,
      reportMissingTranslations = true,
      backendRegion = _backendRegion;

  const AppConfig.staging()
    : flavor = Flavor.staging,
      firestoreDatabaseId = _databaseId,
      logLevel = Level.INFO,
      appCheckMode = AppCheckMode.attested,
      analyticsCollectionDefault = true,
      crashlyticsCollectionDefault = true,
      collectionRequiresConsent = false,
      remoteConfigMinFetchInterval = const Duration(minutes: 15),
      reportMissingTranslations = true,
      backendRegion = _backendRegion;

  /// Collection starts only after consent is stored.
  const AppConfig.production()
    : flavor = Flavor.production,
      firestoreDatabaseId = _databaseId,
      logLevel = Level.WARNING,
      appCheckMode = AppCheckMode.attested,
      analyticsCollectionDefault = false,
      crashlyticsCollectionDefault = false,
      collectionRequiresConsent = true,
      remoteConfigMinFetchInterval = const Duration(hours: 3),
      reportMissingTranslations = false,
      backendRegion = _backendRegion;

  bool get isDev => flavor == Flavor.dev;
}

const _databaseId = 'default';
const _backendRegion = 'us-central1';
const _isDebug = !bool.fromEnvironment('dart.vm.product');
