import 'dart:async';

import 'package:dwino_ai/core/data/repositories/config_repository.dart';

/// In-memory Remote_Config: [remote] holds what the server would return, and a fetch copies it to [active].
class FakeConfigRepository implements ConfigRepository {
  final Map<String, String> remote = {};
  final Map<String, String> active = {};
  final StreamController<Set<String>> updates = StreamController.broadcast();
  Object? fetchError;
  int fetchCalls = 0;
  Duration? configuredMinInterval;

  @override
  Future<void> configure({
    required Duration minimumFetchInterval,
    Duration fetchTimeout = const Duration(seconds: 15),
  }) async => configuredMinInterval = minimumFetchInterval;

  @override
  Future<bool> fetchAndActivate() async {
    fetchCalls++;
    final error = fetchError;
    if (error != null) throw error;
    final changed = remote.toString() != active.toString();
    active
      ..clear()
      ..addAll(remote);
    return changed;
  }

  @override
  String? getString(String key) => active[key];

  @override
  Stream<Set<String>> get updatedKeys => updates.stream;
}
