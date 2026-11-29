// Choices that belong to this device, not the account: whether to use the on-device voice and the semantic search
// model, both optional downloads (Requirements 29.4, 30, 33.10). They live in local storage because the files they
// refer to are on this device.
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/state/device_preferences.g.dart';

const String kLocalVoiceKey = 'device.localVoice.v1';
const String kLocalVoicePromptKey = 'device.localVoicePromptDismissed.v1';
const String kSemanticSearchKey = 'device.semanticSearch.v1';
const String kNativeAppHintKey = 'device.nativeAppHintSeen.v1';
const String kSemanticFallbackWarningKey = 'device.semanticFallbackWarningSeen.v1';

const String kLegacyPackageCacheClearedKey = 'device.legacyPackageModelCacheCleared.v1';

/// Size of the semantic search model, for the opt-in text (design A9).
const int kSemanticSearchModelBytes = 388 * 1000 * 1000;

class DevicePreferences {
  /// The Student wants the on-device voice when it is installed and verified. On by default.
  final bool localVoice;

  /// The Student asked not to be shown the recommendation to download the on-device voice again.
  final bool localVoicePromptDismissed;

  /// The Student opted in to the semantic search model. Off by default (design A9).
  final bool semanticSearch;

  /// The Student has seen (and closed) the recommendation of the native app on Safari and iOS browsers, which is
  /// shown once per device (Requirement 32.14).
  final bool nativeAppHintSeen;

  /// The Student has been told, once on this device, that semantic search is unavailable in this browser (no WebGPU
  /// hardware adapter) and keyword search is used. Only a user-initiated search sets it (Requirement 2.17).
  final bool semanticFallbackWarningSeen;

  /// The old package model cache of the web build has been cleared on this device (set after the clear succeeded).
  final bool legacyPackageModelCacheCleared;

  const DevicePreferences({
    this.localVoice = true,
    this.localVoicePromptDismissed = false,
    this.semanticSearch = false,
    this.nativeAppHintSeen = false,
    this.semanticFallbackWarningSeen = false,
    this.legacyPackageModelCacheCleared = false,
  });

  DevicePreferences copyWith({
    bool? localVoice,
    bool? localVoicePromptDismissed,
    bool? semanticSearch,
    bool? nativeAppHintSeen,
    bool? semanticFallbackWarningSeen,
    bool? legacyPackageModelCacheCleared,
  }) => DevicePreferences(
    localVoice: localVoice ?? this.localVoice,
    localVoicePromptDismissed: localVoicePromptDismissed ?? this.localVoicePromptDismissed,
    semanticSearch: semanticSearch ?? this.semanticSearch,
    nativeAppHintSeen: nativeAppHintSeen ?? this.nativeAppHintSeen,
    semanticFallbackWarningSeen: semanticFallbackWarningSeen ?? this.semanticFallbackWarningSeen,
    legacyPackageModelCacheCleared: legacyPackageModelCacheCleared ?? this.legacyPackageModelCacheCleared,
  );
}

@Riverpod(keepAlive: true)
class DevicePreferencesController extends _$DevicePreferencesController {
  @override
  DevicePreferences build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return DevicePreferences(
      localVoice: prefs.getBool(kLocalVoiceKey) ?? true,
      localVoicePromptDismissed: prefs.getBool(kLocalVoicePromptKey) ?? false,
      semanticSearch: prefs.getBool(kSemanticSearchKey) ?? false,
      nativeAppHintSeen: prefs.getBool(kNativeAppHintKey) ?? false,
      semanticFallbackWarningSeen: prefs.getBool(kSemanticFallbackWarningKey) ?? false,
      legacyPackageModelCacheCleared: prefs.getBool(kLegacyPackageCacheClearedKey) ?? false,
    );
  }

  Future<void> setLocalVoice(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(kLocalVoiceKey, value);
    state = state.copyWith(localVoice: value);
  }

  Future<void> setLocalVoicePromptDismissed(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(kLocalVoicePromptKey, value);
    state = state.copyWith(localVoicePromptDismissed: value);
  }

  Future<void> setSemanticSearch(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(kSemanticSearchKey, value);
    state = state.copyWith(semanticSearch: value);
  }

  Future<void> markNativeAppHintSeen() async {
    await ref.read(sharedPreferencesProvider).setBool(kNativeAppHintKey, true);
    state = state.copyWith(nativeAppHintSeen: true);
  }

  Future<void> markLegacyPackageModelCacheCleared() async {
    await ref.read(sharedPreferencesProvider).setBool(kLegacyPackageCacheClearedKey, true);
    state = state.copyWith(legacyPackageModelCacheCleared: true);
  }

  Future<void> markSemanticFallbackWarningSeen() async {
    state = state.copyWith(semanticFallbackWarningSeen: true);
    await ref.read(sharedPreferencesProvider).setBool(kSemanticFallbackWarningKey, true);
  }
}
