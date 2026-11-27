import 'package:dwino_ai/core/design/tokens.dart' show UiStyle;
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/state/style_providers.g.dart';

/// The look of this device: standard or spooky. Like the theme it is a per-device preference, never written to
/// Firestore, and its key is not user-scoped, so it applies from the first frame and survives sign-out.
@Riverpod(keepAlive: true)
class UiStyleChoice extends _$UiStyleChoice {
  static const String key = 'uiStyle';

  @override
  UiStyle build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(key);
    return UiStyle.values.where((s) => s.name == stored).firstOrNull ?? UiStyle.standard;
  }

  Future<void> set(UiStyle choice) async {
    if (choice == state) return;
    state = choice;
    await ref.read(sharedPreferencesProvider).setString(key, choice.name);
  }
}
