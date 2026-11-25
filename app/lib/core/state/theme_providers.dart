import 'dart:async';

import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/state/theme_providers.g.dart';

/// The Material theme mode of a preference.
ThemeMode themeModeOf(ThemePreference p) => switch (p) {
  ThemePreference.light => ThemeMode.light,
  ThemePreference.dark => ThemeMode.dark,
  ThemePreference.system || ThemePreference.unknown => ThemeMode.system,
};

/// Light, dark or system (Requirement 37.2). The User_Profile holds the choice. A copy on the device applies it
/// from the first frame, before the profile loads, and on the screens before sign-in.
@Riverpod(keepAlive: true)
class ThemeChoice extends _$ThemeChoice {
  /// Device-level, so it survives sign-out.
  static const String key = 'themePreference';

  @override
  ThemePreference build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final stored = ref.watch(currentProfileProvider.select((p) => p.value?.valueOrNull?.themePreference));
    if (stored != null && stored != ThemePreference.unknown) {
      if (prefs.getString(key) != stored.name) unawaited(prefs.setString(key, stored.name));
      return stored;
    }
    final local = prefs.getString(key);
    return ThemePreference.values.where((p) => p.name == local && p != ThemePreference.unknown).firstOrNull ??
        ThemePreference.system;
  }

  Future<void> set(ThemePreference choice) async {
    if (choice == ThemePreference.unknown || choice == state) return;
    state = choice;
    await ref.read(sharedPreferencesProvider).setString(key, choice.name);
    final uid = ref.read(currentUidProvider);
    // Before onboarding there is no profile yet; the device copy is used until then.
    if (uid == null || ref.read(currentProfileProvider).value?.valueOrNull == null) return;
    // Not awaited: offline, a Firestore write completes only when the server acknowledges it.
    unawaited(
      ref.read(profileRepositoryProvider).update(uid, themePreference: choice).catchError((Object e, StackTrace s) {
        AppLog.error(LogCode.themeSaveFailed, error: e, stackTrace: s);
      }),
    );
  }
}
