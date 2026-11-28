// State behind the Companion screens: stored results, the remembered translation language and whether a run may
// start (Requirement 42).
import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/companion/companion_controller.dart';
import 'package:dwino_ai/core/sessions/session_list_logic.dart';
import 'package:dwino_ai/features/companion/companion_logic.dart';
import 'package:dwino_ai/features/companion/study_context.dart';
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

  /// The variant shown before a run. Display only.
  ModelVariant get expectedVariant => expectedVariantOf(prefersDevice: prefersDevice, deviceReady: deviceReady);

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

/// How many pages of sessions are read to find the processed ones. Sessions come newest first, so the search stops as
/// soon as it has [kStudyContextSessions].
const int _kContextMaxPages = 4;

/// The recent study context of [workspaceId]: the summaries of the 3 most recently updated processed sessions
/// (Requirement 42.14). Read from the Firestore cache first, so it works offline. Empty when there is none.
@riverpod
Future<StudyContext> recentStudyContext(Ref ref, String workspaceId) async {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return StudyContext.none;
  final sessions = ref.watch(sessionRepositoryProvider);
  final summaries = ref.watch(summaryRepositoryProvider);
  final processed = <SessionItem>[];
  PageCursor? cursor;
  for (var page = 0; page < _kContextMaxPages && processed.length < kStudyContextSessions; page++) {
    final result = await sessions.list(workspaceId, uid, after: cursor);
    for (final v in result.items) {
      final item = SessionItem.from(v);
      if (item != null && item.hasSummary && !item.needsUpdate) processed.add(item);
    }
    cursor = result.next;
    if (cursor == null) break;
  }
  final entries = <StudyContextEntry>[];
  for (final item in processed.take(kStudyContextSessions)) {
    final summary = await summaries.get(item.id);
    if (summary == null) continue;
    entries.add(
      StudyContextEntry(
        title: item.title,
        updatedAt: item.updatedAt,
        summary: summary.text,
        highlights: summary.highlights,
      ),
    );
  }
  return StudyContext.from(entries);
}
