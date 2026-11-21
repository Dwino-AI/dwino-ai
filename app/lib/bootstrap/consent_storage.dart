import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local copy of the telemetry consent decisions, so collection can be configured before any network call.
/// The authoritative records live in the User_Profile; onboarding and settings keep this copy in sync.
class ConsentStorage {
  static const _analyticsKey = 'consent.analytics';
  static const _crashReportsKey = 'consent.crashReports';
  static const _minorBlockKey = 'consent.blockedForMinor';
  final SharedPreferences _prefs;
  const ConsentStorage(this._prefs);

  static Future<ConsentStorage> open() async => ConsentStorage(await SharedPreferences.getInstance());

  StoredConsent read() {
    final analytics = _prefs.getBool(_analyticsKey);
    return StoredConsent(
      analytics: analytics,
      // Before the choices were split, one answer covered both channels; keep honouring it until the user decides.
      crashReports: _prefs.containsKey(_crashReportsKey) ? _prefs.getBool(_crashReportsKey) : analytics,
      blockedForMinor: _prefs.getBool(_minorBlockKey) ?? false,
    );
  }

  Future<void> write(StoredConsent consent) async {
    Future<void> put(String key, bool? value) => value == null ? _prefs.remove(key) : _prefs.setBool(key, value);
    await put(_analyticsKey, consent.analytics);
    await put(_crashReportsKey, consent.crashReports);
    await _prefs.setBool(_minorBlockKey, consent.blockedForMinor);
  }
}
