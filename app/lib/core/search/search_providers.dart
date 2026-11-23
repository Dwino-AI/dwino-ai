import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/search/embedder_providers.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';
import 'package:dwino_ai/core/search/retrieval_index.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/search/search_providers.g.dart';

/// The Retrieval_Index of the signed-in user, or null while signed out. Opened on first use (after the first frame,
/// only when a feature needs it, Requirement 40.7) and closed when the user changes. Sign-out and account deletion
/// destroy it (`destroy()`).
@Riverpod(keepAlive: true)
Future<RetrievalIndex?> retrievalIndex(Ref ref) async {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return null;
  final index = await SqliteRetrievalIndex.open(uid);
  ref.onDispose(index.close);
  return index;
}

/// The embedder to use right now, or null: semantic search needs the Student's opt-in, a verified embedder
/// (capability probe and Self_Test) and the installed model.
@Riverpod(keepAlive: true)
SemanticSource semanticSource(Ref ref) => () async {
  if (!ref.read(devicePreferencesControllerProvider).semanticSearch) return null;
  if (!ref.read(featureUsableProvider(Feature.retrieval))) return null;
  final version = ref.read(embeddingVersionProvider);
  if (version == null) return null;
  final embedder = await ref.read(textEmbedderHolderProvider).get();
  return (embedder: embedder, version: version);
};

@Riverpod(keepAlive: true)
Future<RetrievalService?> retrievalService(Ref ref) async {
  final index = await ref.watch(retrievalIndexProvider.future);
  if (index == null) return null;
  return RetrievalService(index: index, semantic: ref.read(semanticSourceProvider));
}

/// What the Student can do about semantic search now: offered, downloading, opted out, ready or not possible.
@riverpod
SemanticStatus semanticSearchStatus(Ref ref) {
  final capability = ref.watch(capabilityControllerProvider);
  final fileState = ref.watch(modelPackStateProvider.select((s) => s[kEmbeddingModelFileId]?.status));
  return decideSemanticStatus(
    SemanticStatusInputs(
      webKit: capability.probes?.platform.webKit ?? false,
      flagOn: ref.watch(flagEnabledProvider(Flag.semanticSearch)),
      modelListed: ref.watch(embeddingVersionProvider) != null,
      featureState: capability.resolution(Feature.retrieval).state,
      modelInstalled: fileState == FileStatus.ready,
      modelDownloading: fileState == FileStatus.downloading || fileState == FileStatus.verifying,
      optedIn: ref.watch(devicePreferencesControllerProvider.select((p) => p.semanticSearch)),
    ),
  );
}
