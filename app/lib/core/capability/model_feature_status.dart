// The one status of a feature that needs a downloaded model (semantic search, Local_TTS, the on-device language
// model). Pure Dart. The order of the checks is fixed: support, then install, then the check of the model.

enum ModelFeatureStage {
  checking,
  notSupported,
  needsDownload,
  downloading,
  verifyingFile,
  verifyingModel,
  ready,
  failed,
  couldNotVerify,
}

/// Reason codes (analytics-safe; mapped to translated text by the UI).
abstract final class ModelFeatureReason {
  static const webkit = 'webkit';
  static const noHardwareWebGpu = 'no_hardware_webgpu';
  static const noPromptApi = 'no_prompt_api';
  static const deviceNotEligible = 'device_not_eligible';
  static const flagOff = 'flag_off';
  static const notListed = 'not_listed';
  static const noEngine = 'no_engine';
  static const openFailed = 'open_failed';
  static const delegateUnavailable = 'delegate_unavailable';
  static const timeout = 'timeout';
  static const qualityFailed = 'quality_failed';
  static const error = 'error';
}

/// Whether the device can run the feature.
sealed class SupportVerdict {
  const SupportVerdict();
  static const SupportVerdict pending = SupportPending();
  static const SupportVerdict supported = SupportSupported();
  const factory SupportVerdict.unsupported(String reason) = SupportUnsupported;
  const factory SupportVerdict.inconclusive(String reason) = SupportInconclusive;
}

final class SupportPending extends SupportVerdict {
  const SupportPending();
}

final class SupportSupported extends SupportVerdict {
  const SupportSupported();
}

final class SupportUnsupported extends SupportVerdict {
  final String reason;
  const SupportUnsupported(this.reason);
}

final class SupportInconclusive extends SupportVerdict {
  final String reason;
  const SupportInconclusive(this.reason);
}

/// Whether the model files are on the device.
sealed class InstallVerdict {
  const InstallVerdict();
  static const InstallVerdict unknown = InstallUnknown();
  static const InstallVerdict missing = InstallMissing();
  static const InstallVerdict installed = InstallInstalled();
  const factory InstallVerdict.downloading(double? fraction) = InstallDownloading;
  const factory InstallVerdict.verifying(double? fraction) = InstallVerifying;
  const factory InstallVerdict.downloadFailed(String code) = InstallDownloadFailed;
}

final class InstallUnknown extends InstallVerdict {
  const InstallUnknown();
}

final class InstallMissing extends InstallVerdict {
  const InstallMissing();
}

final class InstallInstalled extends InstallVerdict {
  const InstallInstalled();
}

final class InstallDownloading extends InstallVerdict {
  final double? fraction;
  const InstallDownloading(this.fraction);
}

final class InstallVerifying extends InstallVerdict {
  final double? fraction;
  const InstallVerifying(this.fraction);
}

final class InstallDownloadFailed extends InstallVerdict {
  final String code;
  const InstallDownloadFailed(this.code);
}

/// The result of the Self_Test with the model installed.
sealed class CheckVerdict {
  const CheckVerdict();
  static const CheckVerdict none = CheckNone();
  static const CheckVerdict running = CheckRunning();
  static const CheckVerdict passed = CheckPassed();
  static const CheckVerdict timedOut = CheckTimedOut();
  const factory CheckVerdict.failed(String code) = CheckFailed;
  const factory CheckVerdict.error(String code) = CheckError;
}

final class CheckNone extends CheckVerdict {
  const CheckNone();
}

final class CheckRunning extends CheckVerdict {
  const CheckRunning();
}

final class CheckPassed extends CheckVerdict {
  const CheckPassed();
}

final class CheckTimedOut extends CheckVerdict {
  const CheckTimedOut();
}

final class CheckFailed extends CheckVerdict {
  final String code;
  const CheckFailed(this.code);
}

final class CheckError extends CheckVerdict {
  final String code;
  const CheckError(this.code);
}

class ModelFeatureStatus {
  final ModelFeatureStage stage;

  /// The reason code of `notSupported`, `failed` and `couldNotVerify`; the download fraction is in [progress].
  final String? reason;
  final double? progress;
  const ModelFeatureStatus(this.stage, {this.reason, this.progress});

  @override
  bool operator ==(Object other) =>
      other is ModelFeatureStatus && other.stage == stage && other.reason == reason && other.progress == progress;

  @override
  int get hashCode => Object.hash(stage, reason, progress);

  @override
  String toString() => 'ModelFeatureStatus($stage, $reason, $progress)';
}

/// Order: support, install, check. An error or a timeout never gives `notSupported` or `failed`, and a missing model
/// never gives `failed` or `couldNotVerify`. A failed download keeps the feature at `needsDownload` (the download
/// card shows the error and the retry).
ModelFeatureStatus decideModelFeatureStatus(SupportVerdict support, InstallVerdict install, CheckVerdict check) {
  if (support is SupportPending) return const ModelFeatureStatus(ModelFeatureStage.checking);
  if (support is SupportUnsupported) {
    return ModelFeatureStatus(ModelFeatureStage.notSupported, reason: support.reason);
  }
  switch (install) {
    case InstallDownloading(:final fraction):
      return ModelFeatureStatus(ModelFeatureStage.downloading, progress: fraction);
    case InstallVerifying(:final fraction):
      return ModelFeatureStatus(ModelFeatureStage.verifyingFile, progress: fraction);
    case InstallDownloadFailed(:final code):
      return ModelFeatureStatus(ModelFeatureStage.needsDownload, reason: code);
    case InstallUnknown() || InstallMissing():
      return const ModelFeatureStatus(ModelFeatureStage.needsDownload);
    case InstallInstalled():
      break;
  }
  return switch (check) {
    CheckNone() || CheckRunning() => const ModelFeatureStatus(ModelFeatureStage.verifyingModel),
    CheckPassed() => const ModelFeatureStatus(ModelFeatureStage.ready),
    CheckFailed(:final code) => ModelFeatureStatus(ModelFeatureStage.failed, reason: code),
    CheckError(:final code) => ModelFeatureStatus(ModelFeatureStage.couldNotVerify, reason: code),
    CheckTimedOut() => const ModelFeatureStatus(ModelFeatureStage.couldNotVerify, reason: ModelFeatureReason.timeout),
  };
}
