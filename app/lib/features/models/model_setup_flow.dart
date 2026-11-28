// The model setup as one flow: download the chosen files, then check that their models run on this device
// ("Checking compatibility"). The checks run here only, after every file is stored, never while other files still
// download or verify and never when a session opens.
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/models/model_downloader.dart' show ModelSpec;
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/models/model_setup_flow.g.dart';

/// The feature each model file is checked for.
final Map<String, Feature> kModelFileFeatures = {for (final e in kFeatureModelFiles.entries) e.value: e.key};

/// The voice features every setup checks: the files are required.
const Set<Feature> kVoiceFeatures = {Feature.vad, Feature.turnDetector};

class ModelSetupFlowState {
  /// A download or a check is running: the sheet cannot be closed.
  final bool running;

  /// The check is running.
  final bool checking;

  /// The features of the last check. Their result is read live from the capability state.
  final Set<Feature> checked;

  const ModelSetupFlowState({this.running = false, this.checking = false, this.checked = const {}});
}

@Riverpod(keepAlive: true)
class ModelSetupFlow extends _$ModelSetupFlow {
  @override
  ModelSetupFlowState build() => const ModelSetupFlowState();

  /// Downloads the required files and the optional ones in [optional], then checks the voice features and the
  /// optional features downloaded now. Returns what stopped the download, if anything (the sheet asks before a
  /// download on mobile data and says when the storage is too small).
  Future<Preflight> download({required Set<String> optional, bool confirmedMetered = false}) async {
    if (state.running) return const PreflightOk();
    ref.read(capabilityControllerProvider.notifier).watchModelDownloads();
    bool wanted(ModelSpec s) => s.required || optional.contains(s.id);
    final ids = {
      for (final s in ref.read(modelPackSpecsProvider))
        if (wanted(s)) s.id,
    };
    state = ModelSetupFlowState(running: true, checked: state.checked);
    try {
      final result = await ref
          .read(modelPackStateProvider.notifier)
          .start(confirmedMetered: confirmedMetered, where: wanted);
      if (result is! PreflightOk && result is! PreflightNothingToDo) return result;
      final files = ref.read(modelPackStateProvider);
      // A file that failed or was cancelled shows on its card with its own retry; nothing is checked yet.
      if (!ids.every((id) => files[id]?.status == FileStatus.ready)) return result;
      await _check({
        ...kVoiceFeatures,
        for (final id in ids)
          if (optional.contains(id) && kModelFileFeatures[id] != null) kModelFileFeatures[id]!,
      });
      return result;
    } finally {
      state = ModelSetupFlowState(checked: state.checked);
    }
  }

  /// Checks the voice features again (models stored in an earlier run whose pass is not stored, for example after an
  /// app update).
  Future<void> checkVoice() => _guarded(() => _check(kVoiceFeatures));

  /// Checks again the features of the last check that are not usable.
  Future<void> retryFailed() {
    final capability = ref.read(capabilityControllerProvider);
    final failed = {
      for (final f in state.checked)
        if (!capability.resolution(f).usable) f,
    };
    return _guarded(() => _check(failed.isEmpty ? state.checked : failed));
  }

  Future<void> _guarded(Future<void> Function() body) async {
    if (state.running) return;
    state = ModelSetupFlowState(running: true, checked: state.checked);
    try {
      await body();
    } finally {
      state = ModelSetupFlowState(checked: state.checked);
    }
  }

  /// One feature after the other, so two model loads never compete. A Retry drops the old result and its cache.
  Future<void> _check(Set<Feature> features) async {
    state = ModelSetupFlowState(running: true, checking: true, checked: {...state.checked, ...features});
    final capability = ref.read(capabilityControllerProvider.notifier);
    for (final feature in features) {
      await capability.retry(feature);
    }
  }
}

/// What the setup shows about the last check.
enum SetupCheckResult { none, checking, passed, failed }

/// The result of the last check of the setup, live.
@riverpod
SetupCheckResult setupCheckResult(Ref ref) {
  final flow = ref.watch(modelSetupFlowProvider);
  if (flow.checking) return SetupCheckResult.checking;
  if (flow.checked.isEmpty) return SetupCheckResult.none;
  final capability = ref.watch(capabilityControllerProvider);
  if (flow.checked.any(capability.checking.contains)) return SetupCheckResult.checking;
  return flow.checked.every((f) => capability.resolution(f).usable) ? SetupCheckResult.passed : SetupCheckResult.failed;
}

/// The checked features that are not usable, in a stable order.
@riverpod
List<Feature> setupFailedFeatures(Ref ref) {
  final flow = ref.watch(modelSetupFlowProvider);
  final capability = ref.watch(capabilityControllerProvider);
  return [
    for (final f in Feature.values)
      if (flow.checked.contains(f) && !capability.resolution(f).usable) f,
  ];
}

/// The voice models are stored, but the VAD has no check result (none stored, for example after an app update) and
/// no check is running: the screen offers the check instead of a silent "Voice off".
@riverpod
bool voiceCheckNeeded(Ref ref) {
  if (!ref.watch(modelPackReadyProvider)) return false;
  final capability = ref.watch(capabilityControllerProvider);
  const vad = Feature.vad;
  return capability.probed.contains(vad) &&
      capability.outcomes[vad] == null &&
      !capability.checking.contains(vad) &&
      capability.resolution(vad).state == FeatureState.unverified;
}
