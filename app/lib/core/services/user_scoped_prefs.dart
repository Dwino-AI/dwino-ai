import 'package:shared_preferences/shared_preferences.dart';

/// Keys that belong to the signed-in user start with this prefix, so sign-out can remove them all at once.
const String kUserScopedPrefix = 'user.';

String userScopedKey(String name) => '$kUserScopedPrefix$name';

/// Removes every user-scoped key. Device-level keys (for example the Remote_Config cache) stay.
Future<void> clearUserScopedPreferences(SharedPreferences prefs) async {
  for (final key in prefs.getKeys().where((k) => k.startsWith(kUserScopedPrefix)).toList()) {
    await prefs.remove(key);
  }
}
