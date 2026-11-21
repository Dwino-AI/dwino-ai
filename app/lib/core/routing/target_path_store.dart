import 'dart:convert';

import 'package:dwino_ai/core/routing/route_guard.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the Target_Path for 24 hours across sign-up, verification and restarts (Requirement 3.12). Device-level:
/// it exists before the user has an account.
class TargetPathStore {
  static const _key = 'routing.targetPath';
  static const ttl = Duration(hours: 24);
  final SharedPreferences _prefs;
  final DateTime Function() _now;

  TargetPathStore(this._prefs, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  String? read() {
    final raw = _prefs.getString(_key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      final at = DateTime.fromMillisecondsSinceEpoch(json['at'] as int);
      final age = _now().difference(at);
      if (age.isNegative || age > ttl) return null;
      return sanitizeTargetPath(json['path'] as String?);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String path) =>
      _prefs.setString(_key, jsonEncode({'path': path, 'at': _now().millisecondsSinceEpoch}));

  Future<void> clear() => _prefs.remove(_key);
}
