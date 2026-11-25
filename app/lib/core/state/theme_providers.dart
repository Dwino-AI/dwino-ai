import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/state/theme_providers.g.dart';

/// Light, dark, or following the system (Requirement 37.2).
enum ThemePreference { system, light, dark }

/// The Material theme mode of a preference.
ThemeMode themeModeOf(ThemePreference p) => switch (p) {
  ThemePreference.light => ThemeMode.light,
  ThemePreference.dark => ThemeMode.dark,
  ThemePreference.system => ThemeMode.system,
};

/// The theme of this device. A per-device preference: it is never written to Firestore, and the key is not
/// user-scoped, so it survives sign-out and applies from the first frame, before sign-in.
@Riverpod(keepAlive: true)
class ThemeChoice extends _$ThemeChoice {
  static const String key = 'themePreference';

  @override
  ThemePreference build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(key);
    return ThemePreference.values.where((p) => p.name == stored).firstOrNull ?? ThemePreference.system;
  }

  Future<void> set(ThemePreference choice) async {
    if (choice == state) return;
    state = choice;
    await ref.read(sharedPreferencesProvider).setString(key, choice.name);
  }
}
