// What the Student can do about semantic search right now (Requirements 32.14, 33.10, 33.13). Pure Dart.
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/model_feature_status.dart';

enum SemanticStatus {
  /// Keyword search only: the flag is off, no model is listed, the device cannot run it, or the Self_Test failed.
  unavailable,

  /// The device probes have not answered yet.
  checking,

  /// The model is installed and opted in, but the check ended with an error or a timeout. Not a failure.
  couldNotVerify,

  /// Safari or a browser on iOS: no semantic search (the package returns zero vectors there). The native app is
  /// recommended.
  nativeAppRecommended,

  /// Possible, but the embedding model is not on the device. The search screen offers the download.
  modelMissing,
  downloading,

  /// The model is installed but the Student has not opted in (the toggle is off).
  optedOut,

  /// Installed and opted in, waiting for the embedder Self_Test.
  verifying,
  ready,
}

class SemanticStatusInputs {
  final bool webKit;
  final bool flagOn;
  final bool modelListed;

  /// The probes' verdict. `pending` until they have run.
  final SupportVerdict support;

  /// The state of the feature. Only the Self_Test counts once the model is installed: `unavailable` and `demoted` are
  /// a failed check, `inconclusive` an error or a timeout, `available` a pass.
  final FeatureState featureState;
  final bool modelInstalled;
  final bool modelDownloading;
  final bool optedIn;

  const SemanticStatusInputs({
    required this.webKit,
    required this.flagOn,
    required this.modelListed,
    this.support = SupportVerdict.supported,
    required this.featureState,
    required this.modelInstalled,
    required this.modelDownloading,
    required this.optedIn,
  });
}

/// Order: WebKit, flag or listing, support, install, opt-in, check.
SemanticStatus decideSemanticStatus(SemanticStatusInputs i) {
  if (i.webKit) return SemanticStatus.nativeAppRecommended;
  if (!i.flagOn || !i.modelListed) return SemanticStatus.unavailable;
  if (i.support is SupportPending) return SemanticStatus.checking;
  if (i.support is SupportUnsupported) return SemanticStatus.unavailable;
  // A feature demoted at runtime failed while in use: it stays unavailable whatever the install and opt-in say.
  if (i.featureState == FeatureState.demoted) return SemanticStatus.unavailable;
  if (!i.modelInstalled) return i.modelDownloading ? SemanticStatus.downloading : SemanticStatus.modelMissing;
  if (!i.optedIn) return SemanticStatus.optedOut;
  return switch (i.featureState) {
    FeatureState.available => SemanticStatus.ready,
    FeatureState.unavailable || FeatureState.demoted => SemanticStatus.unavailable,
    FeatureState.inconclusive => SemanticStatus.couldNotVerify,
    FeatureState.unverified => SemanticStatus.verifying,
  };
}
