import 'dart:async';

import 'package:dwino_ai/core/data/models/enums.dart' show UiStyle;
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/user_scoped_prefs.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part '../../generated/core/state/style_providers.g.dart';

/// The look a signed-in user picked before their profile exists (during onboarding). It is written to the profile
/// when onboarding completes. Kept in a user-scoped preference so it survives a restart in the middle of onboarding
/// and is removed on sign-out.
@Riverpod(keepAlive: true)
class PendingUiStyle extends _$PendingUiStyle {
  static String keyFor(String uid) => userScopedKey('uiStyle.pending.$uid');

  @override
  UiStyle build() {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return UiStyle.standard;
    return UiStyle.tryParse(_read(ref.read(sharedPreferencesProvider), keyFor(uid))) ?? UiStyle.standard;
  }

  void set(UiStyle style) {
    state = style;
    final uid = ref.read(currentUidProvider);
    if (uid != null) unawaited(ref.read(sharedPreferencesProvider).setString(keyFor(uid), style.wire));
  }

  /// Forgets the choice once it is part of the profile.
  void clear() {
    final uid = ref.read(currentUidProvider);
    if (uid != null) unawaited(ref.read(sharedPreferencesProvider).remove(keyFor(uid)));
    state = UiStyle.standard;
  }
}

/// Counts the failures to save the look. The app shell shows a toast each time it grows.
@Riverpod(keepAlive: true)
class UiStyleSaveFailures extends _$UiStyleSaveFailures {
  @override
  int build() => 0;

  void report() => state = state + 1;
}

String? _read(SharedPreferences prefs, String key) {
  try {
    return prefs.getString(key);
  } catch (_) {
    // An unreadable store is treated as no stored value.
    return null;
  }
}

/// The look of the app.
///
/// While nobody is signed in, or the account is not known yet (loading, sign-in, email verification), it is the
/// device copy (key `uiStyle`, not user-scoped, so it applies from the first frame). While a user is signed in the
/// profile is the source of truth and the device copy only follows it: a profile without a valid `uiStyle`, or no
/// profile yet (onboarding), means the Standard style. Brightness is separate and never leaves the device.
@Riverpod(keepAlive: true)
class UiStyleChoice extends _$UiStyleChoice {
  static const String key = 'uiStyle';

  /// The choice of the user in this run, kept while its write is pending or failed, so the look the user selected
  /// stays applied even when the profile snapshot still (or again) holds the old value.
  (String uid, UiStyle style)? _pin;

  @override
  UiStyle build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final local = UiStyle.tryParse(_read(prefs, key)) ?? UiStyle.standard;
    final uid = ref.watch(currentUidProvider);
    if (uid == null) {
      _pin = null;
      return local;
    }
    final pin = _pin;
    if (pin != null && pin.$1 == uid) return pin.$2;
    final profile = ref.watch(currentProfileProvider);
    // The account is not known yet: keep the device copy for now.
    if (!profile.hasValue) return local;
    final stored = profile.value?.valueOrNull;
    final account = stored != null ? (stored.uiStyle ?? UiStyle.standard) : ref.watch(pendingUiStyleProvider);
    if (local != account) unawaited(prefs.setString(key, account.wire).then((_) {}, onError: (_) {}));
    return account;
  }

  /// Applies [choice] at once and saves it: always to the device copy, and to the profile when there is one (without
  /// waiting for the server: an offline write is queued and not a failure). Failures are logged and reported.
  void set(UiStyle choice) {
    if (choice == state) return;
    state = choice;
    final prefs = ref.read(sharedPreferencesProvider);
    unawaited(
      prefs.setString(key, choice.wire).then((ok) {
        if (!ok) _failed(StateError('The device preferences did not accept the look.'), StackTrace.current);
      }, onError: _failed),
    );
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final profile = ref.read(currentProfileProvider);
    if (!profile.hasValue) return;
    if (profile.value?.valueOrNull == null) {
      // No profile yet: onboarding writes the look together with the profile.
      ref.read(pendingUiStyleProvider.notifier).set(choice);
      return;
    }
    _pin = (uid, choice);
    final pinned = _pin;
    unawaited(
      ref
          .read(profileRepositoryProvider)
          .updateUiStyle(uid, choice)
          .then(
            (_) {
              if (_pin == pinned) _pin = null;
            },
            onError: (Object e, StackTrace s) {
              _failed(e, s);
            },
          ),
    );
  }

  void _failed(Object error, StackTrace stack) {
    AppLog.error(LogCode.uiStyleSaveFailed, error: error, stackTrace: stack);
    ref.read(uiStyleSaveFailuresProvider.notifier).report();
  }
}
