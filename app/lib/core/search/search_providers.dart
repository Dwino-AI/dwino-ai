import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_state.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/model_feature_status.dart';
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
  final version = ref.read(embeddingVersionProvider);
  if (version == null) return null;
  // The first semantic search runs the probe and the embedder Self_Test, whatever started it (Requirement 2.11).
  await ref.read(capabilityControllerProvider.notifier).ensure(Feature.retrieval);
  if (!ref.read(featureUsableProvider(Feature.retrieval))) return null;
  final embedder = await ref.read(textEmbedderHolderProvider).get();
  return (embedder: embedder, version: version);
};

@Riverpod(keepAlive: true)
Future<RetrievalService?> retrievalService(Ref ref) async {
  final index = await ref.watch(retrievalIndexProvider.future);
  if (index == null) return null;
  return RetrievalService(
    index: index,
    semantic: ref.read(semanticSourceProvider),
    onKeywordFallback: (origin) => _onKeywordFallback(ref, origin),
  );
}

/// Whether the web browser has no WebGPU hardware adapter, as the retrieval probe found it. `inconclusive` is not
/// "no adapter": the embedder is tried then.
bool _webGpuUnavailable(CapabilityState capability) {
  final probes = capability.probes;
  return probes != null && probes.platform.isWeb && probes.result(Probe.webGpu) is ProbeUnavailable;
}

/// A search that would be semantic on a supported device ran as keyword search. When the reason is a missing WebGPU
/// adapter, a user-initiated search warns once per device. An agent search never warns and never sets the flag
/// (Requirement 2.17).
Future<void> _onKeywordFallback(Ref ref, SearchOrigin origin) async {
  // A search is semantic only where the feature flag is on and a model is listed.
  if (!ref.read(flagEnabledProvider(Flag.semanticSearch)) || ref.read(embeddingVersionProvider) == null) return;
  // The first semantic search runs the probe whatever started it, so the answer is known here.
  await ref.read(capabilityControllerProvider.notifier).ensure(Feature.retrieval);
  final capability = ref.read(capabilityControllerProvider);
  if (!_webGpuUnavailable(capability)) return;
  if (origin != SearchOrigin.user) return;
  // Safari and iOS browsers get the native app recommendation instead.
  if (capability.probes!.platform.webKit) return;
  if (ref.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen) return;
  await ref.read(devicePreferencesControllerProvider.notifier).markSemanticFallbackWarningSeen();
  ref.read(semanticFallbackWarningProvider.notifier).show();
}

/// Whether the keyword-search warning is on screen. Shown by `SemanticFallbackBanner` above every screen, so it is
/// not tied to a search UI.
@Riverpod(keepAlive: true)
class SemanticFallbackWarning extends _$SemanticFallbackWarning {
  @override
  bool build() => false;

  void show() => state = true;

  void dismiss() => state = false;
}

/// Runs the retrieval probes without a warning, so a screen that offers semantic search knows whether it is
/// possible (Requirement 33.13) and whether this is Safari or an iOS browser. Watched by `semanticSearchStatus`.
@Riverpod(keepAlive: true)
Future<void> semanticSearchProbe(Ref ref) async {
  // Providers must not change other providers while they build, so wait one microtask.
  await Future<void>.value();
  await ref.read(capabilityControllerProvider.notifier).ensure(Feature.retrieval);
}

/// What the Student can do about semantic search now: offered, downloading, opted out, ready or not possible.
@riverpod
SemanticStatus semanticSearchStatus(Ref ref) {
  // Asking for the status runs the retrieval probes once, silently (no warning).
  ref.watch(semanticSearchProbeProvider);
  final capability = ref.watch(capabilityControllerProvider);
  final resolution = capability.resolution(Feature.retrieval);
  // Until the probes have answered, nothing is offered: the download must not be offered where it cannot be used.
  // A probe that failed (the feature is unavailable without a Self_Test outcome) is "not supported".
  final probed = capability.probed.contains(Feature.retrieval);
  final SupportVerdict support = !probed
      ? SupportVerdict.pending
      : resolution.state == FeatureState.unavailable && capability.outcomes[Feature.retrieval] == null
      ? const SupportVerdict.unsupported(ModelFeatureReason.noHardwareWebGpu)
      : SupportVerdict.supported;
  final fileState = ref.watch(modelPackStateProvider.select((s) => s[kEmbeddingModelFileId]?.status));
  return decideSemanticStatus(
    SemanticStatusInputs(
      webKit: capability.probes?.platform.webKit ?? false,
      flagOn: ref.watch(flagEnabledProvider(Flag.semanticSearch)),
      modelListed: ref.watch(embeddingVersionProvider) != null,
      support: support,
      featureState: resolution.state,
      modelInstalled: fileState == FileStatus.ready,
      modelDownloading: fileState == FileStatus.downloading || fileState == FileStatus.verifying,
      optedIn: ref.watch(devicePreferencesControllerProvider.select((p) => p.semanticSearch)),
    ),
  );
}
