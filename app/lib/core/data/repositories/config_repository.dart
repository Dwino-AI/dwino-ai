/// Access to Firebase Remote_Config values. The typed, validated sections are built on top of it (task 5).
abstract interface class ConfigRepository {
  /// Applies fetch settings (minimum fetch interval, timeout).
  Future<void> configure({required Duration minimumFetchInterval, Duration fetchTimeout = const Duration(seconds: 15)});

  /// Fetches and activates. Returns true when new values were activated.
  Future<bool> fetchAndActivate();

  /// The raw value of a parameter, or null when it is not set.
  String? getString(String key);

  /// Parameter names that changed in a real-time update (empty stream where unsupported).
  Stream<Set<String>> get updatedKeys;
}
