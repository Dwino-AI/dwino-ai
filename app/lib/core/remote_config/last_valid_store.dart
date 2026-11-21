import 'package:dwino_ai/core/remote_config/remote_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the raw JSON of each section's last valid fetched value, so a later malformed fetch falls back to it.
abstract interface class LastValidStore {
  String? read(ConfigSection section);
  Future<void> write(ConfigSection section, String raw);
}

class PreferencesLastValidStore implements LastValidStore {
  final SharedPreferences _prefs;
  const PreferencesLastValidStore(this._prefs);

  String _key(ConfigSection s) => 'rc.lastValid.${s.parameter}';

  @override
  String? read(ConfigSection section) => _prefs.getString(_key(section));

  @override
  Future<void> write(ConfigSection section, String raw) => _prefs.setString(_key(section), raw);
}

class MemoryLastValidStore implements LastValidStore {
  final Map<ConfigSection, String> values = {};

  @override
  String? read(ConfigSection section) => values[section];

  @override
  Future<void> write(ConfigSection section, String raw) async => values[section] = raw;
}
