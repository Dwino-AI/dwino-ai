// Choices that belong to this device, not the account: whether to use the on-device voice and the semantic search
// model, both optional downloads (Requirements 29.4, 30, 33.10). They live in local storage because the files they
// refer to are on this device.
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/state/device_preferences.g.dart';

const String kLocalVoiceKey = 'device.localVoice.v1';
const String kSemanticSearchKey = 'device.semanticSearch.v1';

/// Size of the semantic search model, for the opt-in text (design A9).
const int kSemanticSearchModelBytes = 388 * 1000 * 1000;

class DevicePreferences {
  /// The Student wants the on-device voice when it is installed and verified. On by default.
  final bool localVoice;

  /// The Student opted in to the semantic search model. Off by default (design A9).
  final bool semanticSearch;
  const DevicePreferences({this.localVoice = true, this.semanticSearch = false});
}

@Riverpod(keepAlive: true)
class DevicePreferencesController extends _$DevicePreferencesController {
  @override
  DevicePreferences build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return DevicePreferences(
      localVoice: prefs.getBool(kLocalVoiceKey) ?? true,
      semanticSearch: prefs.getBool(kSemanticSearchKey) ?? false,
    );
  }

  Future<void> setLocalVoice(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(kLocalVoiceKey, value);
    state = DevicePreferences(localVoice: value, semanticSearch: state.semanticSearch);
  }

  Future<void> setSemanticSearch(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(kSemanticSearchKey, value);
    state = DevicePreferences(localVoice: state.localVoice, semanticSearch: value);
  }
}
