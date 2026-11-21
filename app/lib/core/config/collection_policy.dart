import 'package:dwino_ai/core/config/app_config.dart';

/// What the user decided so far about telemetry. Persisted locally so it applies before any network call.
/// Usage analytics and crash reports are separate choices (Requirement 36.6).
class StoredConsent {
  /// Usage analytics (Firebase Analytics). `null` when the user has not decided yet.
  final bool? analytics;

  /// Crash reports (Firebase Crashlytics). `null` when the user has not decided yet.
  final bool? crashReports;

  /// True while the user is below the Consent_Age and no parental consent is recorded.
  final bool blockedForMinor;
  const StoredConsent({this.analytics, this.crashReports, this.blockedForMinor = false});

  StoredConsent copyWith({bool? analytics, bool? crashReports, bool? blockedForMinor}) => StoredConsent(
    analytics: analytics ?? this.analytics,
    crashReports: crashReports ?? this.crashReports,
    blockedForMinor: blockedForMinor ?? this.blockedForMinor,
  );
}

class CollectionPolicy {
  final bool analytics;
  final bool crashlytics;
  const CollectionPolicy({required this.analytics, required this.crashlytics});

  /// Pure decision, made for each channel on its own choice. The minor block disables both; an explicit refusal
  /// disables its channel; otherwise the flavor default applies, except in flavors that require a granted consent.
  static CollectionPolicy resolve(AppConfig config, StoredConsent consent) {
    if (consent.blockedForMinor) return const CollectionPolicy(analytics: false, crashlytics: false);
    bool channel(bool? choice, bool flavorDefault) {
      if (choice == false) return false;
      if (config.collectionRequiresConsent) return choice == true;
      return flavorDefault;
    }

    return CollectionPolicy(
      analytics: channel(consent.analytics, config.analyticsCollectionDefault),
      crashlytics: channel(consent.crashReports, config.crashlyticsCollectionDefault),
    );
  }
}
