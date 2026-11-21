import 'dart:async';

import 'package:dwino_ai/core/data/repositories/config_repository.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// [ConfigRepository] on Firebase Remote_Config. It holds no defaults of its own: the app parses its bundled
/// `config_default.json` itself, so an unset parameter reads as an empty string.
class FirebaseConfigRepository implements ConfigRepository {
  final FirebaseRemoteConfig _remoteConfig;
  FirebaseConfigRepository([FirebaseRemoteConfig? remoteConfig]) : _remoteConfig = remoteConfig ?? FirebaseRemoteConfig.instance;

  @override
  Future<void> configure({required Duration minimumFetchInterval, Duration fetchTimeout = const Duration(seconds: 15)}) =>
      _remoteConfig.setConfigSettings(
        RemoteConfigSettings(fetchTimeout: fetchTimeout, minimumFetchInterval: minimumFetchInterval),
      );

  @override
  Future<bool> fetchAndActivate() => _remoteConfig.fetchAndActivate();

  @override
  String? getString(String key) {
    final value = _remoteConfig.getString(key);
    return value.isEmpty ? null : value;
  }

  @override
  Stream<Set<String>> get updatedKeys {
    // Real-time updates are not available on every platform; there the stream stays empty.
    if (kIsWeb) return const Stream.empty();
    return _remoteConfig.onConfigUpdated.asyncMap((update) async {
      await _remoteConfig.activate();
      return update.updatedKeys;
    });
  }
}
