import 'dart:math';

import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part '../../generated/core/services/device_id.g.dart';

const String kDeviceIdKey = 'device.id.v1';

/// A random identifier of this installation, kept on the device. It names the holder of a session writer lease and
/// carries no personal data (Requirement 19.1).
String readOrCreateDeviceId(SharedPreferences prefs, {Random? random}) {
  final existing = prefs.getString(kDeviceIdKey);
  if (existing != null && RegExp(r'^[a-f0-9]{32}$').hasMatch(existing)) return existing;
  final r = random ?? Random.secure();
  final id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  prefs.setString(kDeviceIdKey, id);
  return id;
}

@Riverpod(keepAlive: true)
String deviceId(Ref ref) => readOrCreateDeviceId(ref.watch(sharedPreferencesProvider));
