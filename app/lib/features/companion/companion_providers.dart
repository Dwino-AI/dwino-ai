// State behind the Companion screens: stored results, the remembered translation language and whether a run may
// start (Requirement 42).
import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/companion/companion_controller.dart';
import 'package:dwino_ai/features/companion/companion_logic.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/companion/companion_providers.g.dart';

/// Stored results of [tool] in [workspaceId], newest first. Read from the Firestore cache when offline.
@riverpod
Future<List<CompanionResult>> companionResults(Ref ref, String workspaceId, CompanionTool tool) async {
  final page = await ref.watch(companionControllerProvider).results(workspaceId);
  return [
    for (final r in page.items)
      if (r.tool == tool) r,
  ];
}

/// The target language of Translate, remembered per user (Requirement 42.6).
@riverpod
class TranslateTarget extends _$TranslateTarget {
  static String _key(String? uid) => 'companion.translateLanguage.${uid ?? ''}';

  @override
  CompanionLanguage build() {
    final uid = ref.watch(currentUidProvider);
    return CompanionLanguage.fromCode(ref.watch(sharedPreferencesProvider).getString(_key(uid)));
  }

  Future<void> set(CompanionLanguage language) async {
    state = language;
    await ref.read(sharedPreferencesProvider).setString(_key(ref.read(currentUidProvider)), language.name);
  }
}

/// What decides whether a run can start without a connection and which route an image takes.
class CompanionRunGate {
  final bool online;
  final bool deviceReady;
  final bool prefersDevice;
  final bool deviceReadsImages;
  const CompanionRunGate({
    required this.online,
    required this.deviceReady,
    required this.prefersDevice,
    required this.deviceReadsImages,
  });

  bool canStart({required bool imageInput}) => canStartRun(
    online: online,
    deviceReady: deviceReady,
    prefersDevice: prefersDevice,
    imageInput: imageInput,
    deviceReadsImages: deviceReadsImages,
  );

  ImageRoute get imageRouteOf => deviceReadsImages ? ImageRoute.onDevice : ImageRoute.cloud;
}

@riverpod
CompanionRunGate companionRunGate(Ref ref) {
  final status = ref.watch(hybridStatusProvider).value ?? ref.watch(hybridBridgeProvider).status;
  final preference = ref.watch(inferencePreferenceProvider);
  final hybridOn = ref.watch(flagEnabledProvider(Flag.hybridInference));
  return CompanionRunGate(
    online: ref.watch(onlineProvider).value ?? true,
    deviceReady: status is HybridReady,
    prefersDevice: hybridOn && preference == InferencePreference.onDeviceWithCloudFallback,
    deviceReadsImages: ref.watch(hybridBridgeProvider).capabilities.supportsImage,
  );
}

/// The summary text of a past session, or null when it has none yet.
@riverpod
Future<SessionSummary?> pastSummary(Ref ref, String sessionId) => ref.watch(summaryRepositoryProvider).get(sessionId);
