import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local copy of the telemetry consent decision, so collection can be configured before any network call.
/// The authoritative record lives in the User_Profile; onboarding and settings keep this copy in sync.
class ConsentStorage {
  static const _analyticsKey = 'consent.analytics';
  static const _minorBlockKey = 'consent.blockedForMinor';

  final SharedPreferences _prefs;
  const ConsentStorage(this._prefs);

  static Future<ConsentStorage> open() async => ConsentStorage(await SharedPreferences.getInstance());

  StoredConsent read() => StoredConsent(
    analytics: _prefs.getBool(_analyticsKey),
    blockedForMinor: _prefs.getBool(_minorBlockKey) ?? false,
  );

  Future<void> write(StoredConsent consent) async {
    final analytics = consent.analytics;
    if (analytics == null) {
      await _prefs.remove(_analyticsKey);
    } else {
      await _prefs.setBool(_analyticsKey, analytics);
    }
    await _prefs.setBool(_minorBlockKey, consent.blockedForMinor);
  }
}
