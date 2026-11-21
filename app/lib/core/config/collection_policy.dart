import 'package:dwino_ai/core/config/app_config.dart';

/// What the user decided so far about telemetry. Persisted locally so it applies before any network call.
class StoredConsent {
  /// `null` when the user has not decided yet.
  final bool? analytics;

  /// True while the user is below the Consent_Age and no parental consent is recorded.
  final bool blockedForMinor;

  const StoredConsent({this.analytics, this.blockedForMinor = false});
}

class CollectionPolicy {
  final bool analytics;
  final bool crashlytics;

  const CollectionPolicy({required this.analytics, required this.crashlytics});

  /// Pure decision. An explicit refusal or the minor block always wins; otherwise the flavor default applies,
  /// except in flavors that require a granted consent.
  static CollectionPolicy resolve(AppConfig config, StoredConsent consent) {
    if (consent.blockedForMinor || consent.analytics == false) {
      return const CollectionPolicy(analytics: false, crashlytics: false);
    }
    if (config.collectionRequiresConsent) {
      final granted = consent.analytics == true;
      return CollectionPolicy(analytics: granted, crashlytics: granted);
    }
    return CollectionPolicy(
      analytics: config.analyticsCollectionDefault,
      crashlytics: config.crashlyticsCollectionDefault,
    );
  }
}
