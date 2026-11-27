import 'dart:async';

import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/state/spider_providers.g.dart';

/// Whether the spider companion of the spooky look is on. A per-device preference: the key is not user-scoped, the
/// value is never written to the profile, and it is on when nothing usable is stored.
@Riverpod(keepAlive: true)
class SpiderPreference extends _$SpiderPreference {
  static const String key = 'spiderCompanion';

  @override
  bool build() {
    try {
      return ref.watch(sharedPreferencesProvider).getBool(key) ?? true;
    } catch (_) {
      // An unreadable store, or a value that is not a boolean, means the default.
      return true;
    }
  }

  /// Applies [value] at once. A failed save is logged and the value stays applied for this run.
  void set(bool value) {
    if (value == state) return;
    state = value;
    unawaited(
      ref.read(sharedPreferencesProvider).setBool(key, value).then((ok) {
        if (!ok) _failed(StateError('The device preferences did not accept the spider choice.'), StackTrace.current);
      }, onError: (Object e, StackTrace s) => _failed(e, s)),
    );
  }

  void _failed(Object error, StackTrace stack) =>
      AppLog.error(LogCode.spiderPreferenceSaveFailed, error: error, stackTrace: stack);
}
