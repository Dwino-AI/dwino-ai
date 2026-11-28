import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/state/processing_preferences.g.dart';

/// Per-user preferences that stay on the device. They are keyed by the user and are not user-scoped keys, so signing
/// out does not reset them (the intro dialog is shown once per user, Requirement 55.12).
String autoProcessKey(String uid) => 'processing.auto.$uid';
String processingIntroKey(String uid) => 'processing.intro.$uid';

/// The automatic processing switch of Settings (Requirement 55.15). On by default.
@Riverpod(keepAlive: true)
class AutoProcessSessions extends _$AutoProcessSessions {
  @override
  bool build() {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return true;
    return ref.watch(sharedPreferencesProvider).getBool(autoProcessKey(uid)) ??
        true;
  }

  Future<void> set(bool value) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    state = value;
    await ref
        .read(sharedPreferencesProvider)
        .setBool(autoProcessKey(uid), value);
  }
}
